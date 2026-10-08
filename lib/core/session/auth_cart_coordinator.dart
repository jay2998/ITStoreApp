import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../api/api_endpoints.dart';
import '../session/session_expiry_ui.dart';
import '../services/storage_service.dart';
import '../utils/jwt_expiry.dart';
import '../../models/cart_model.dart';
import '../../models/product_model.dart';
import '../../models/user_model.dart';
import '../../providers/cart_provider.dart';
import '../../providers/product_provider.dart';

/// Result of a guest-cart merge attempt.
class GuestMergeResult {
  final int addedCount;
  final int unavailableCount;
  final bool allSucceeded;

  const GuestMergeResult({
    required this.addedCount,
    required this.unavailableCount,
    required this.allSucceeded,
  });

  bool get hasUnavailable => unavailableCount > 0;
}

/// How a merge step failed.
enum _MergeFailure { transient, permanent, none }

/// Merges the pre-login guest cart into the signed-in user's account.
///
/// The server never merges carts (probe T4), so the app does it
/// client-side: after a successful login/registration/Google exchange,
/// the coordinator reads the old guest cart (via [ApiClient] with
/// `skipAuth` + `guestUuid`), re-adds each item to the account cart,
/// and persists progress so a retry never adds an item twice.
///
/// Crash safety: the pending record is saved BEFORE the guest UUID is
/// rotated, with `remaining == null` ("not read yet"). Only after it
/// is saved does the UUID rotate. Reading the old guest cart then fills
/// `remaining` and saves it. If the read fails, the record is kept
/// with `remaining == null` and Retry re-reads it.
///
/// Cancellation: before the read and before every add, the coordinator
/// checks that the signed-in user id still equals the record's userId
/// and that a token is present and not expired. If not, it stops and
/// keeps the record. Logging out during a merge therefore never adds
/// anything to the new guest bag.
///
/// Re-entrancy: [mergeForUser] is guarded by [_isRunning] so a second
/// login while a merge is in flight is a no-op. The merge never blocks
/// navigation: callers fire it without awaiting, and the fire-and-forget
/// future catches every error internally.
class AuthCartCoordinator {
  final ApiClient _api;
  final CartProvider _cart;
  final ProductProvider _products;

  bool _isRunning = false;

  /// Tracks whether the failure snackbar has already been shown for
  /// the current record during this app start, so it is shown at most
  /// once per record per app start.
  String? _failureShownForUuid;

  AuthCartCoordinator({
    ApiClient? api,
    required CartProvider cart,
    required ProductProvider products,
  })  : _api = api ?? ApiClient(),
        // ignore: prefer_initializing_formals
        _cart = cart,
        // ignore: prefer_initializing_formals
        _products = products;

  bool get isRunning => _isRunning;

  /// Merges the guest cart that belonged to [oldGuestUuid] into the
  /// account of the user with [userId]. Returns the merge result, or
  /// `null` when the merge was skipped (already running, empty guest
  /// cart, or no old guest UUID).
  Future<GuestMergeResult?> mergeForUser({
    required dynamic userId,
    required String oldGuestUuid,
  }) async {
    if (_isRunning) return null;
    if (oldGuestUuid.isEmpty) return null;

    _isRunning = true;
    try {
      // (a) Crash-safe order: save the record FIRST (remaining == null
      // meaning "not read yet"), and only after it is saved rotate the
      // guest UUID so the next guest starts empty.
      await StorageService.savePendingGuestMerge(
        PendingGuestMerge(
          userId: userId,
          oldGuestUuid: oldGuestUuid,
          remaining: null,
        ),
      );
      StorageService.rotateGuestCartToken();

      // (b) Cancellation check before the read.
      if (!_mayContinue(userId)) return null;

      // (c) Read the old guest cart without auth, using the old UUID.
      final read = await _readGuestCart(oldGuestUuid);
      if (read.error == _MergeFailure.transient) {
        // Keep the record with remaining == null; Retry re-reads it.
        _showPartialFailure(userId);
        return null;
      }
      if (read.error == _MergeFailure.permanent) {
        // The read itself is gone: drop the record quietly.
        await StorageService.clearPendingGuestMerge();
        return null;
      }

      final guestCart = read.cart;
      if (guestCart.items.isEmpty) {
        // Empty guest cart: delete the record, finish quietly.
        await StorageService.clearPendingGuestMerge();
        return null;
      }

      // (d) Fill remaining and persist it.
      final remaining = <String, int>{};
      for (final item in guestCart.items) {
        final pid = item.productId?.toString();
        if (pid == null || pid.isEmpty) continue;
        remaining[pid] = (remaining[pid] ?? 0) + item.quantity;
      }
      if (remaining.isEmpty) {
        await StorageService.clearPendingGuestMerge();
        return null;
      }
      await _saveRemaining(userId, oldGuestUuid, remaining);

      // (e) Add each remaining item to the account cart.
      final result = await _processRemaining(userId);

      // (f) When remaining is empty, delete the record, refetch once,
      // and show the success message.
      if (result.allSucceeded) {
        await StorageService.clearPendingGuestMerge();
        await _cart.fetchCart();
        _showSuccess(result);
      } else {
        await _cart.fetchCart();
        _showPartialFailure(userId);
      }
      return result;
    } catch (_) {
      // The fire-and-forget merge must never throw. Keep the record
      // so a retry can finish it.
      _showPartialFailure(userId);
      return null;
    } finally {
      _isRunning = false;
    }
  }

  /// Retries a pending merge for the currently signed-in user.
  /// Only processes the record if its userId matches the signed-in
  /// user; otherwise the record is deleted (never move one person's
  /// items into someone else's account).
  Future<GuestMergeResult?> retryForSignedInUser(dynamic signedInUserId) async {
    final record = StorageService.getPendingGuestMerge();
    if (record == null) return null;

    // Retry rules: only the matching user's record is processed.
    if (record.userId != signedInUserId) {
      await StorageService.clearPendingGuestMerge();
      return null;
    }

    // Not read yet: (re)read the old guest cart, then process.
    if (!record.isRead) {
      return _retryUnreadRecord(record, signedInUserId);
    }
    if (record.remaining!.isEmpty) {
      await StorageService.clearPendingGuestMerge();
      return null;
    }

    _isRunning = true;
    try {
      if (!_mayContinue(signedInUserId)) return null;
      final result = await _processRemaining(signedInUserId);
      if (result.allSucceeded) {
        await StorageService.clearPendingGuestMerge();
        await _cart.fetchCart();
        _showSuccess(result);
      } else {
        await _cart.fetchCart();
        _showPartialFailure(signedInUserId);
      }
      return result;
    } catch (_) {
      _showPartialFailure(signedInUserId);
      return null;
    } finally {
      _isRunning = false;
    }
  }

  /// Processes the pending merge at app start for the signed-in user.
  Future<GuestMergeResult?> processPendingAtStartup(
      dynamic signedInUserId) async {
    return retryForSignedInUser(signedInUserId);
  }

  Future<GuestMergeResult?> _retryUnreadRecord(
      PendingGuestMerge record, dynamic signedInUserId) async {
    _isRunning = true;
    try {
      if (!_mayContinue(signedInUserId)) return null;

      final read = await _readGuestCart(record.oldGuestUuid);
      if (read.error == _MergeFailure.transient) {
        _showPartialFailure(signedInUserId);
        return null;
      }
      if (read.error == _MergeFailure.permanent) {
        await StorageService.clearPendingGuestMerge();
        return null;
      }
      final guestCart = read.cart;
      if (guestCart.items.isEmpty) {
        await StorageService.clearPendingGuestMerge();
        return null;
      }
      final remaining = <String, int>{};
      for (final item in guestCart.items) {
        final pid = item.productId?.toString();
        if (pid == null || pid.isEmpty) continue;
        remaining[pid] = (remaining[pid] ?? 0) + item.quantity;
      }
      if (remaining.isEmpty) {
        await StorageService.clearPendingGuestMerge();
        return null;
      }
      await _saveRemaining(
        signedInUserId,
        record.oldGuestUuid,
        remaining,
      );

      final result = await _processRemaining(signedInUserId);
      if (result.allSucceeded) {
        await StorageService.clearPendingGuestMerge();
        await _cart.fetchCart();
        _showSuccess(result);
      } else {
        await _cart.fetchCart();
        _showPartialFailure(signedInUserId);
      }
      return result;
    } catch (_) {
      _showPartialFailure(signedInUserId);
      return null;
    } finally {
      _isRunning = false;
    }
  }

  /// Reads the old guest cart. Classifies failures as transient
  /// (network/timeout/5xx -> keep and retry) or permanent (4xx ->
  /// drop). Never throws.
  Future<({CartModel cart, _MergeFailure error})> _readGuestCart(
      String guestUuid) async {
    try {
      final response = await _api.get(
        ApiEndpoints.cart,
        options: Options(
          extra: {'skipAuth': true, 'guestUuid': guestUuid},
        ),
      );
      final status = response.statusCode ?? 200;
      if (status >= 500) {
        return (cart: CartModel(items: []), error: _MergeFailure.transient);
      }
      if (status >= 400) {
        return (cart: CartModel(items: []), error: _MergeFailure.permanent);
      }
      return (cart: CartModel.fromJson(response.data), error: _MergeFailure.none);
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      if (status != null && status >= 400 && status < 500) {
        return (cart: CartModel(items: []), error: _MergeFailure.permanent);
      }
      // Network error, timeout, or 5xx: transient.
      return (cart: CartModel(items: []), error: _MergeFailure.transient);
    } catch (_) {
      return (cart: CartModel(items: []), error: _MergeFailure.transient);
    }
  }

  /// Cancellation guard: the signed-in user must still match the
  /// record's userId, and a token must be present and not expired.
  bool _mayContinue(dynamic userId) {
    final record = StorageService.getPendingGuestMerge();
    if (record == null || record.userId != userId) return false;
    final token = StorageService.getToken();
    if (token == null || token.isEmpty) return false;
    if (JwtExpiry.isExpired(token) == true) return false;
    return true;
  }

  Future<GuestMergeResult> _processRemaining(dynamic userId) async {
    var addedCount = 0;
    var unavailableCount = 0;
    var allSucceeded = true;

    final record = StorageService.getPendingGuestMerge();
    if (record == null || !record.isRead) {
      return GuestMergeResult(
        addedCount: 0,
        unavailableCount: 0,
        allSucceeded: true,
      );
    }

    // Snapshot the remaining items so we can iterate safely while
    // mutating the persisted record.
    final entries = record.remaining!.entries.toList();
    for (final entry in entries) {
      // Cancellation check before every add.
      if (!_mayContinue(userId)) {
        allSucceeded = false;
        break;
      }

      final productId = entry.key;
      final guestQty = entry.value;

      // Look up the product to check stock and availability.
      final product = await _findProduct(productId);
      if (product == null || product.isSoldOut) {
        // Product gone or out of stock: permanent, drop and count.
        unavailableCount++;
        await _removeFromRemaining(productId);
        continue;
      }

      // Stock cap uses the SUM: allowed = stockQuantity - quantity
      // already in the account; add min(guestQty, allowed).
      final inAccount = _quantityInAccount(productId);
      final allowed = product.stockQuantity - inAccount;
      if (allowed <= 0) {
        unavailableCount++;
        await _removeFromRemaining(productId);
        continue;
      }
      final addQty = guestQty < allowed ? guestQty : allowed;

      final outcome = await _addWithFailureClass(
        product.id,
        addQty,
        productId,
      );
      if (outcome == _MergeFailure.none) {
        // Success: remove from remaining and persist.
        addedCount += addQty;
        await _removeFromRemaining(productId);
      } else if (outcome == _MergeFailure.permanent) {
        // 4xx (out of stock, product removed, validation): drop,
        // count as unavailable, never retry.
        unavailableCount++;
        allSucceeded = false;
        await _removeFromRemaining(productId);
      } else {
        // Transient (network/timeout/5xx): keep and count attempts.
        allSucceeded = false;
        final attempts =
            (record.itemAttempts[productId] ?? 0) + 1;
        if (attempts >= 3) {
          // After 3 transient failures drop the item.
          unavailableCount++;
          await _removeFromRemaining(productId);
        } else {
          await _bumpAttempt(productId, attempts);
        }
      }
    }

    return GuestMergeResult(
      addedCount: addedCount,
      unavailableCount: unavailableCount,
      allSucceeded: allSucceeded,
    );
  }

  /// Adds one item and classifies the outcome. Never throws.
  Future<_MergeFailure> _addWithFailureClass(
    dynamic productId,
    int quantity,
    String recordKey,
  ) async {
    try {
      final ok = await _cart.addToCart(
        productId,
        quantity: quantity,
        skipRefetch: true,
      );
      if (ok) return _MergeFailure.none;
      // addToCart returned false without a DioException: treat as
      // transient (the server answered but the add did not succeed).
      return _MergeFailure.transient;
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      if (status != null && status >= 400 && status < 500) {
        return _MergeFailure.permanent;
      }
      return _MergeFailure.transient;
    } catch (_) {
      return _MergeFailure.transient;
    }
  }

  int _quantityInAccount(String productId) {
    var total = 0;
    for (final item in _cart.items) {
      if (item.productId?.toString() == productId) {
        total += item.quantity;
      }
    }
    return total;
  }

  Future<ProductModel?> _findProduct(String productId) async {
    // Search the loaded catalog first, then fetch on demand.
    final existing = _products.allProducts.firstWhere(
          (p) => p.id?.toString() == productId,
          orElse: () => ProductModel(
            id: productId,
            title: '',
            slug: productId,
            price: 0.0,
          ),
        );
    if (existing.id?.toString() == productId && existing.title.isNotEmpty) {
      return existing;
    }

    try {
      final response = await _api.get(
        ApiEndpoints.productBySlug(productId),
        options: Options(extra: {'skipAuth': true}),
      );
      final data = response.data;
      if (data is Map<String, dynamic>) {
        return ProductModel.fromJson(data);
      }
    } catch (_) {}
    return null;
  }

  Future<void> _saveRemaining(
    dynamic userId,
    String oldGuestUuid,
    Map<String, int> remaining,
  ) async {
    final record = StorageService.getPendingGuestMerge();
    await StorageService.savePendingGuestMerge(
      PendingGuestMerge(
        userId: userId,
        oldGuestUuid: oldGuestUuid,
        remaining: remaining,
        itemAttempts: record?.itemAttempts ?? const {},
      ),
    );
  }

  Future<void> _removeFromRemaining(String productId) async {
    final record = StorageService.getPendingGuestMerge();
    if (record == null || !record.isRead) return;
    final remaining = Map<String, int>.from(record.remaining!);
    remaining.remove(productId);
    if (remaining.isEmpty) {
      await StorageService.clearPendingGuestMerge();
    } else {
      await StorageService.savePendingGuestMerge(
        PendingGuestMerge(
          userId: record.userId,
          oldGuestUuid: record.oldGuestUuid,
          remaining: remaining,
          itemAttempts: record.itemAttempts,
        ),
      );
    }
  }

  Future<void> _bumpAttempt(String productId, int attempts) async {
    final record = StorageService.getPendingGuestMerge();
    if (record == null || !record.isRead) return;
    final itemAttempts = Map<String, int>.from(record.itemAttempts);
    itemAttempts[productId] = attempts;
    await StorageService.savePendingGuestMerge(
      PendingGuestMerge(
        userId: record.userId,
        oldGuestUuid: record.oldGuestUuid,
        remaining: record.remaining,
        itemAttempts: itemAttempts,
      ),
    );
  }

  void _showSuccess(GuestMergeResult result) {
    final messenger = rootScaffoldMessengerKey.currentState;
    if (messenger == null) return;
    final buffer = StringBuffer('We added ${result.addedCount} item');
    if (result.addedCount != 1) buffer.write('s');
    buffer.write(' from your bag to your account.');
    if (result.hasUnavailable) {
      buffer.write(' ${result.unavailableCount} item');
      if (result.unavailableCount != 1) buffer.write('s');
      buffer.write(' are no longer available.');
    }
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        content: Text(buffer.toString()),
        duration: const Duration(seconds: 6),
      ),
    );
  }

  /// Shows the retry snackbar at most once per record per app start.
  void _showPartialFailure(dynamic userId) {
    final record = StorageService.getPendingGuestMerge();
    if (record == null) return;
    // One failure message per record per app start.
    if (_failureShownForUuid == record.oldGuestUuid) return;
    _failureShownForUuid = record.oldGuestUuid;

    final messenger = rootScaffoldMessengerKey.currentState;
    if (messenger == null) return;
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        content: const Text(
          'Some items could not be added. They are saved so you can try again.',
        ),
        duration: const Duration(seconds: 6),
        action: SnackBarAction(
          label: 'Retry',
          onPressed: _retryFromSnackbar,
        ),
      ),
    );
  }

  void _retryFromSnackbar() {
    final userJson = StorageService.getUserJson();
    if (userJson == null) return;
    try {
      final decoded = UserModel.fromJsonString(userJson);
      retryForSignedInUser(decoded.id);
    } catch (_) {}
  }
}
