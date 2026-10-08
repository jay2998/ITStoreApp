import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../api/api_endpoints.dart';
import '../session/session_expiry_ui.dart';
import '../services/storage_service.dart';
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

/// Merges the pre-login guest cart into the signed-in user's account.
///
/// The server never merges carts (probe T4), so the app does it client-side:
/// after a successful login/registration/Google exchange, the coordinator
/// reads the old guest cart (via [ApiClient] with `skipAuth` + `guestUuid`),
/// re-adds each item to the account cart, and persists progress so a retry
/// never adds an item twice.
///
/// Re-entrancy: [mergeForUser] is guarded by [_isRunning] so a second
/// login while a merge is in flight is a no-op. The merge never blocks
/// navigation: callers fire it without awaiting.
class AuthCartCoordinator {
  final ApiClient _api;
  final CartProvider _cart;
  final ProductProvider _products;

  bool _isRunning = false;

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
      // (a) Rotate to a fresh guest UUID immediately so the next guest
      // starts empty and never sees the previous user's items.
      StorageService.rotateGuestCartToken();

      // (b) Fetch the old guest cart without auth, using the old UUID.
      final guestCart = await _fetchGuestCart(oldGuestUuid);
      if (guestCart.items.isEmpty) {
        // Empty guest cart: finish quietly, no record, no message.
        return null;
      }

      // (c) Save a pending-merge record tagged with the new user's id.
      final remaining = <String, int>{};
      for (final item in guestCart.items) {
        final pid = item.productId?.toString();
        if (pid == null || pid.isEmpty) continue;
        remaining[pid] = (remaining[pid] ?? 0) + item.quantity;
      }
      if (remaining.isEmpty) return null;

      await StorageService.savePendingGuestMerge(
        PendingGuestMerge(
          userId: userId,
          oldGuestUuid: oldGuestUuid,
          remaining: remaining,
        ),
      );

      // (d) Add each remaining item to the account cart.
      final result = await _processRemaining(userId);

      // (e) When remaining is empty, delete the record, refetch, and
      // show the success message.
      if (result.allSucceeded) {
        await StorageService.clearPendingGuestMerge();
        await _cart.fetchCart();
        _showSuccess(result);
      } else {
        // (f) Some adds failed: keep the record and show a retry message.
        _showPartialFailure();
      }
      return result;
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
    if (record.remaining.isEmpty) {
      await StorageService.clearPendingGuestMerge();
      return null;
    }

    _isRunning = true;
    try {
      final result = await _processRemaining(signedInUserId);
      if (result.allSucceeded) {
        await StorageService.clearPendingGuestMerge();
        await _cart.fetchCart();
        _showSuccess(result);
      } else {
        _showPartialFailure();
      }
      return result;
    } finally {
      _isRunning = false;
    }
  }

  /// Processes the pending merge at app start for the signed-in user.
  Future<GuestMergeResult?> processPendingAtStartup(
      dynamic signedInUserId) async {
    return retryForSignedInUser(signedInUserId);
  }

  Future<CartModel> _fetchGuestCart(String guestUuid) async {
    try {
      final response = await _api.get(
        ApiEndpoints.cart,
        options: Options(
          extra: {'skipAuth': true, 'guestUuid': guestUuid},
        ),
      );
      return CartModel.fromJson(response.data);
    } catch (_) {
      return CartModel(items: []);
    }
  }

  Future<GuestMergeResult> _processRemaining(dynamic userId) async {
    var addedCount = 0;
    var unavailableCount = 0;
    var allSucceeded = true;

    // Snapshot the remaining items so we can iterate safely while
    // mutating the persisted record.
    final record = StorageService.getPendingGuestMerge();
    if (record == null) {
      return GuestMergeResult(
        addedCount: 0,
        unavailableCount: 0,
        allSucceeded: true,
      );
    }

    final entries = record.remaining.entries.toList();
    for (final entry in entries) {
      final productId = entry.key;
      final quantity = entry.value;

      // Look up the product to check stock and availability.
      final product = await _findProduct(productId);
      if (product == null || product.isSoldOut) {
        // Drop items whose product is gone or out of stock.
        unavailableCount++;
        _removeFromRemaining(productId);
        continue;
      }

      // Cap at stock if the product model exposes it.
      final cappedQty = quantity.clamp(1, product.stockQuantity).toInt();

      final ok = await _cart.addToCart(product.id, quantity: cappedQty);
      if (ok) {
        // After EACH success remove that item from remaining and
        // persist, so a retry never adds an item twice.
        addedCount += cappedQty;
        _removeFromRemaining(productId);
      } else {
        allSucceeded = false;
      }
    }

    return GuestMergeResult(
      addedCount: addedCount,
      unavailableCount: unavailableCount,
      allSucceeded: allSucceeded,
    );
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

  void _removeFromRemaining(String productId) {
    final record = StorageService.getPendingGuestMerge();
    if (record == null) return;
    record.remaining.remove(productId);
    if (record.remaining.isEmpty) {
      StorageService.clearPendingGuestMerge();
    } else {
      StorageService.savePendingGuestMerge(record);
    }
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

  void _showPartialFailure() {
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
