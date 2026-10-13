/// Server-side cart behaviour probe (tests T1-T6).
///
/// Answers the open cart-merge questions for the R5-5 task using Dio only -
/// no app code changes. Uses a throwaway guest cart UUID and a test account
/// (never production customers). Tokens and passwords are never printed.
///
/// Run:
///   $env:ITSTORE_TEST_EMAIL    = 'qa+probe@example.test'
///   $env:ITSTORE_TEST_PASSWORD = '...'
///   dart run tool/cart_probe.dart
///
/// Optional: ITSTORE_BASE_URL (required — exits if unset),
///           ITSTORE_PRODUCT_ID (defaults to the first catalog product).
///
/// T1/T4/T6a/T6c need no credentials; T6b needs only ITSTORE_TEST_EMAIL;
/// T2/T3/T5/T7/T8 need a valid test login. The account cart is restored to
/// its pre-probe state on exit.
library;

import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:uuid/uuid.dart';

class Result {
  Result(this.id, this.check, this.observed, this.verdict);

  final String id;
  final String check;
  final String observed;
  final String verdict;
}

class Call {
  Call(this.status, this.body, this.error);

  final int? status;
  final Object? body;
  final String? error;

  String get label {
    final s = status?.toString() ?? 'ERR';
    return error != null ? '$s ($error)' : s;
  }
}

class CartItem {
  CartItem(this.id, this.productId, this.quantity);

  final Object? id;
  final String productId;
  final int quantity;
}

class CartView {
  CartView(this.items);

  final List<CartItem> items;

  factory CartView.parse(Object? raw) {
    final data = asJson(raw);
    List<Object?>? list;
    if (data is List) {
      list = data;
    } else if (data is Map) {
      final inner = data['items'] ?? data['data'];
      if (inner is List) list = inner;
    }
    final items = <CartItem>[];
    for (final e in list ?? const <Object?>[]) {
      if (e is! Map) continue;
      final rawId = e['id'];
      final productId = (e['product_id'] ?? e['productId'] ?? rawId).toString();
      final qty = int.tryParse('${e['quantity'] ?? 1}') ?? 1;
      items.add(CartItem(rawId, productId, qty));
    }
    return CartView(items);
  }

  int qtyOf(String productId) => items
      .where((i) => i.productId == productId)
      .fold(0, (sum, i) => sum + i.quantity);

  Map<String, int> summary() {
    final map = <String, int>{};
    for (final item in items) {
      map[item.productId] = (map[item.productId] ?? 0) + item.quantity;
    }
    return map;
  }

  bool hasSameContentAs(CartView other) {
    final a = summary();
    final b = other.summary();
    if (a.length != b.length) return false;
    for (final entry in a.entries) {
      if (b[entry.key] != entry.value) return false;
    }
    return true;
  }
}

Object? asJson(Object? raw) {
  if (raw is String) {
    try {
      return jsonDecode(raw);
    } catch (_) {
      return raw;
    }
  }
  return raw;
}

String maskEmail(String email) {
  final at = email.indexOf('@');
  if (at < 1) return '***';
  return '${email[0]}***${email.substring(at)}';
}

String mask(String text) => text
    .replaceAllMapped(
      RegExp(r'[A-Za-z0-9_-]{8,}\.[A-Za-z0-9_-]{8,}\.[A-Za-z0-9_-]{8,}'),
      (_) => '<token>',
    )
    .replaceAllMapped(
      RegExp(r'[\w.+-]+@[\w.-]+\.\w+'),
      (m) => maskEmail(m.group(0)!),
    );

String safeBody(Object? body) {
  final data = asJson(body);
  if (data is Map) {
    const allowed = {'success', 'message', 'error', 'code', 'status', 'valid'};
    final parts = <String>[];
    data.forEach((key, value) {
      if (allowed.contains(key)) parts.add('$key=$value');
    });
    if (parts.isEmpty) parts.add('keys=${data.keys.take(6).join(",")}');
    return mask(parts.join(' '));
  }
  final text = data?.toString() ?? '';
  return mask(text.length > 200 ? '${text.substring(0, 200)}...' : text);
}

String escape(String cell) => cell.replaceAll('|', r'\|');

Future<Call> run(Future<Response> Function() request) async {
  try {
    final response = await request();
    return Call(response.statusCode, response.data, null);
  } on DioException catch (e) {
    return Call(e.response?.statusCode, e.response?.data, e.type.name);
  }
}

Map<String, String> guest(String uuid) => {'X-Guest-Cart': uuid};

Map<String, String> bearer(String token) => {'Authorization': 'Bearer $token'};

/// Decodes a JWT payload without verification. Returns claim names/values
/// for local inspection only - callers must never print personal values.
Map<String, Object?>? decodeJwtPayload(String token) {
  final parts = token.split('.');
  if (parts.length != 3) return null;
  var payload = parts[1];
  final remainder = payload.length % 4;
  if (remainder != 0) payload += '=' * (4 - remainder);
  payload = payload.replaceAll('-', '+').replaceAll('_', '/');
  try {
    final decoded = jsonDecode(utf8.decode(base64.decode(payload)));
    return decoded is Map<String, dynamic> ? decoded : null;
  } catch (_) {
    return null;
  }
}

dynamic pickProductId(Object? raw, {Set<String> exclude = const {}}) {
  final data = asJson(raw);
  List<Object?>? list;
  if (data is List) {
    list = data;
  } else if (data is Map) {
    final inner = data['products'] ?? data['data'];
    if (inner is List) list = inner;
  }
  for (final e in list ?? const <Object?>[]) {
    if (e is Map && e['id'] != null) {
      final id = e['id'].toString();
      if (!exclude.contains(id)) return e['id'];
    }
  }
  return null;
}

Future<void> main(List<String> args) async {
  final baseUrl = Platform.environment['ITSTORE_BASE_URL'];

  if (baseUrl == null || baseUrl.isEmpty) {
    stdout.writeln(
      'ITSTORE_BASE_URL is not set. '
      'Set it to a staging or debug URL before running this probe. '
      '(Production host is not accepted by default.)',
    );
    exit(1);
  }

  final isProduction = baseUrl.contains('api.itstore.alrehmaneyehospital.com');
  final allowProduction =
      Platform.environment['ITSTORE_ALLOW_PRODUCTION'] == '1';

  final email = Platform.environment['ITSTORE_TEST_EMAIL'] ?? '';
  final password = Platform.environment['ITSTORE_TEST_PASSWORD'] ?? '';
  final hasCreds = email.isNotEmpty && password.isNotEmpty;

  final dio = Dio(
    BaseOptions(
      baseUrl: baseUrl,
      connectTimeout: const Duration(seconds: 20),
      receiveTimeout: const Duration(seconds: 20),
      headers: const {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      },
      validateStatus: (_) => true,
    ),
  );

  stdout.writeln('base:    $baseUrl');
  stdout.writeln(
    'account: ${hasCreds ? maskEmail(email) : '(none - T2/T3/T5 skipped)'}',
  );
  if (isProduction && !allowProduction) {
    stdout.writeln(
      '⚠ Production host detected — write steps '
      '(login, add-to-cart) are blocked. '
      'Set ITSTORE_ALLOW_PRODUCTION=1 to override.',
    );
    stdout.writeln('');
  }
  final canWrite = !isProduction || allowProduction;

  final guestA = const Uuid().v4();
  final results = <Result>[];
  String? token;
  var baseline = CartView(const <CartItem>[]);

  if (hasCreds && canWrite) {
    final login = await run(
      () => dio.post('/auth/login', data: {'email': email, 'password': password}),
    );
    final loginBody = asJson(login.body);
    token = loginBody is Map ? loginBody['token']?.toString() : null;
    if (token == null || token.isEmpty) {
      token = null;
      stdout.writeln('login failed (${login.label}) - T2/T3/T5 skipped');
      stdout.writeln('');
    } else {
      final baseCall = await run(
        () => dio.get('/cart', options: Options(headers: bearer(token!))),
      );
      baseline = CartView.parse(baseCall.body);
      stdout.writeln(
        'account cart baseline: ${baseCall.label}, '
        '${baseline.items.length} item line(s)',
      );
      stdout.writeln('');
    }
  }

  final excluded = baseline.items.map((i) => i.productId).toSet();
  final override = Platform.environment['ITSTORE_PRODUCT_ID'];
  dynamic probeProduct;
  if (override != null && override.isNotEmpty) {
    probeProduct = int.tryParse(override) ?? override;
  } else {
    final catalog = await run(() => dio.get('/products'));
    probeProduct = pickProductId(catalog.body, exclude: excluded);
  }
  final pid = probeProduct?.toString();
  if (probeProduct == null) {
    stderr.writeln('WARN: no catalog product available - '
        'T1/T4/T5 cannot run');
    stderr.writeln('');
    for (final id in ['T1', 'T4', 'T5']) {
      results.add(Result(id, '-', '-', 'SKIPPED (no catalog product)'));
    }
  } else {
    stdout.writeln('probe product: $pid');
    stdout.writeln('');
  }

  // T1 - guest cart add, no auth.
  var t1Qty = 0;
  if (probeProduct != null && canWrite) {
    final t1Add = await run(
      () => dio.post(
        '/cart/items',
        data: {'product_id': probeProduct, 'quantity': 2},
        options: Options(headers: guest(guestA)),
      ),
    );
    final t1Get = await run(
      () => dio.get('/cart', options: Options(headers: guest(guestA))),
    );
    final guestBeforeLogin = CartView.parse(t1Get.body);
    t1Qty = guestBeforeLogin.qtyOf(pid!);
    results.add(
      Result(
        'T1',
        'guest UUID A add qty 2 (X-Guest-Cart only), then GET /cart',
        'POST ${t1Add.label}, GET ${t1Get.label}, guest qty($pid)=$t1Qty',
        t1Add.status == 200 || t1Add.status == 201
            ? (t1Qty == 2 ? 'PASS' : 'FAIL (stored qty != 2)')
            : 'FAIL (add rejected)',
      ),
    );
  }

  dynamic secondProduct;
  var t4Qty = 0;

  final canMergeTests = token != null && probeProduct != null && canWrite;
  if (!canMergeTests) {
    final reason = token == null ? 'no valid login' : 'no catalog product';
    for (final id in ['T2', 'T3', 'T5']) {
      if (results.any((r) => r.id == id)) continue;
      results.add(Result(id, '-', '-', 'SKIPPED ($reason)'));
    }
  } else {
    final pidKey = pid!;
    // T2 - auth + guest header together (what the app sends).
    final t2 = await run(
      () => dio.get(
        '/cart',
        options: Options(headers: {...bearer(token!), ...guest(guestA)}),
      ),
    );
    final cartAfterT2 = CartView.parse(t2.body);
    final mergedQty = cartAfterT2.qtyOf(pidKey);
    final baselineIdsKept = baseline.items.every(
      (b) => cartAfterT2.items.any((i) => i.id.toString() == b.id.toString()),
    );
    results.add(
      Result(
        'T2',
        'GET /cart with Authorization + X-Guest-Cart A',
        'status ${t2.label}, qty($pidKey)=$mergedQty (guest had $t1Qty), '
            'baseline lines kept: $baselineIdsKept',
        mergedQty >= t1Qty && t1Qty > 0
            ? (baselineIdsKept
                ? 'MERGED (guest visible, baseline kept)'
                : 'MERGED (but baseline lines lost)')
            : 'NOT MERGED (guest items invisible to account)',
      ),
    );

    // T3 - auth only, no guest header.
    final t3 = await run(
      () => dio.get('/cart', options: Options(headers: bearer(token!))),
    );
    final cartAuthOnly = CartView.parse(t3.body);
    final same = cartAuthOnly.hasSameContentAs(cartAfterT2);
    results.add(
      Result(
        'T3',
        'GET /cart with Authorization only',
        'status ${t3.label}, items ${cartAuthOnly.summary()}',
        same
            ? 'SAME AS T2 (auth alone sees the merged cart)'
            : 'DIFFERS FROM T2 (guest header changes the answer)',
      ),
    );

    // T5 - add the same product twice, qty 1 each (app sends both headers).
    secondProduct = pickProductId(
      (await run(() => dio.get('/products'))).body,
      exclude: {...excluded, pidKey},
    );
    final addPid = secondProduct ?? probeProduct;
    final addPidKey = addPid.toString();
    final startQty = secondProduct != null ? 0 : cartAfterT2.qtyOf(pidKey);

    final add1 = await run(
      () => dio.post(
        '/cart/items',
        data: {'product_id': addPid, 'quantity': 1},
        options: Options(headers: {...bearer(token!), ...guest(guestA)}),
      ),
    );
    final get1 = await run(
      () => dio.get(
        '/cart',
        options: Options(headers: {...bearer(token!), ...guest(guestA)}),
      ),
    );
    final q1 = CartView.parse(get1.body).qtyOf(addPidKey);
    final add2 = await run(
      () => dio.post(
        '/cart/items',
        data: {'product_id': addPid, 'quantity': 1},
        options: Options(headers: {...bearer(token!), ...guest(guestA)}),
      ),
    );
    final get2 = await run(
      () => dio.get(
        '/cart',
        options: Options(headers: {...bearer(token!), ...guest(guestA)}),
      ),
    );
    final q2 = CartView.parse(get2.body).qtyOf(addPidKey);

    String verdict;
    if (secondProduct != null) {
      verdict = q1 == 1 && q2 == 2
          ? 'ADDITIVE (1 + 1 = 2)'
          : q1 == 1 && q2 == 1
              ? 'REPLACE (second add kept qty at 1)'
              : 'UNEXPECTED (q1=$q1, q2=$q2)';
    } else {
      verdict = q2 == startQty + 2
          ? 'ADDITIVE (existing qty += 1 each add)'
          : q2 == startQty + 1
              ? 'SECOND ADD IGNORED (qty + 1 total)'
              : q2 == 1
                  ? 'REPLACE (qty reset to request qty)'
                  : 'UNEXPECTED (start=$startQty, q1=$q1, q2=$q2)';
    }
    results.add(
      Result(
        'T5',
        'add qty 1 twice (auth + guest header), GET after each',
        'POST ${add1.label}/${add2.label}, GET ${get1.label}/${get2.label}, '
            'qty($addPidKey): start=$startQty, after 1st=$q1, after 2nd=$q2',
        verdict,
      ),
    );
  }

  // T6a - invalid bearer token (no credentials needed).
  final t6a = await run(
    () => dio.get('/cart', options: Options(headers: bearer('invalid.token.value'))),
  );
  results.add(
    Result(
      'T6a',
      'GET /cart with an invalid bearer token',
      'status ${t6a.label}, body: ${safeBody(t6a.body)}',
      t6a.status == 401
          ? 'REJECTED 401'
          : t6a.status == 200
              ? 'ACCEPTED 200 (bad token treated as guest?)'
              : 'OTHER ${t6a.status}',
    ),
  );

  // T6b - login with a deliberately wrong password (email only).
  if (email.isNotEmpty && canWrite) {
    final t6b = await run(
      () => dio.post(
        '/auth/login',
        data: {'email': email, 'password': 'probe-wrong-password-2026'},
      ),
    );
    results.add(
      Result(
        'T6b',
        'POST /auth/login with a wrong password',
        'status ${t6b.label}, body: ${safeBody(t6b.body)}',
        t6b.status == 400 || t6b.status == 401 || t6b.status == 403
            ? 'REJECTED ${t6b.status}'
            : t6b.status == 200
                ? 'ACCEPTED 200 (must not happen)'
                : 'OTHER ${t6b.status}',
      ),
    );
  } else {
    results.add(Result('T6b', '-', '-', 'SKIPPED (no ITSTORE_TEST_EMAIL)'));
  }

  // T6c - invalid bearer + guest header (the combination the app really
  // sends on every request).
  if (probeProduct != null && canWrite) {
    final guestB = const Uuid().v4();
    await run(
      () => dio.post(
        '/cart/items',
        data: {'product_id': probeProduct, 'quantity': 1},
        options: Options(headers: guest(guestB)),
      ),
    );
    final t6c = await run(
      () => dio.get(
        '/cart',
        options: Options(headers: {...bearer('invalid.token.value'), ...guest(guestB)}),
      ),
    );
    final t6cQty = CartView.parse(t6c.body).qtyOf(pid!);
    results.add(
      Result(
        'T6c',
        'GET /cart with an invalid bearer token + X-Guest-Cart',
        'status ${t6c.label}, guest qty($pid)=$t6cQty, body: ${safeBody(t6c.body)}',
        t6c.status == 401
            ? 'REJECTED 401'
            : t6c.status == 200 && t6cQty >= 1
                ? 'ACCEPTED 200 (bad token silently ignored, guest cart served)'
                : 'OTHER ${t6c.status}',
      ),
    );
  } else {
    results.add(Result('T6c', '-', '-', 'SKIPPED (no catalog product)'));
  }

  // T7 - authenticated order endpoints: status codes for a valid token vs
  // an invalid one (does the API return 401 for a bad token?).
  if (token != null) {
    final listValid = await run(
      () => dio.get('/orders', options: Options(headers: bearer(token!))),
    );
    final listJson = asJson(listValid.body);
    Object? orderId;
    final source = listJson is Map
        ? (listJson['orders'] ?? listJson['data'] ?? listJson['items'])
        : listJson;
    if (source is List && source.isNotEmpty && source.first is Map) {
      orderId = (source.first as Map)['id'];
    }
    final detailPath = orderId != null ? '/orders/$orderId' : '/orders/1';
    final detailValid = await run(
      () => dio.get(detailPath, options: Options(headers: bearer(token!))),
    );
    const bad = 'invalid.token.value';
    final listBad = await run(
      () => dio.get('/orders', options: Options(headers: bearer(bad))),
    );
    final detailBad = await run(
      () => dio.get(detailPath, options: Options(headers: bearer(bad))),
    );
    final listCode = listBad.status;
    final detailCode = detailBad.status;
    final all401 = listCode == 401 && detailCode == 401;
    results.add(
      Result(
        'T7',
        'GET /orders (list + detail) with valid vs invalid bearer token',
        'list: valid=${listValid.label}, invalid=${listCode ?? "ERR"}'
            '${listBad.error != null ? ' (${listBad.error})' : ''}; '
            'detail ($detailPath): valid=${detailValid.label}, '
            'invalid=${detailCode ?? "ERR"}'
            '${detailBad.error != null ? ' (${detailBad.error})' : ''}',
        all401
            ? 'INVALID TOKEN -> 401 ON BOTH (401 hook can be used)'
            : 'INVALID TOKEN -> ${listCode ?? "ERR"}/${detailCode ?? "ERR"} '
                '(not 401 on both - 401 hook incomplete)',
      ),
    );
  } else {
    results.add(Result('T7', '-', '-', 'SKIPPED (no valid login)'));
  }

  // T8 - JWT payload: claim NAMES only, exp/iat presence, lifetime.
  // The token and any personal claim values are never printed.
  if (token != null) {
    final claims = decodeJwtPayload(token);
    if (claims == null) {
      results.add(
        Result(
          'T8',
          'JWT payload decode (base64url, no verification)',
          'payload not decodable',
          'NO PAYLOAD - CANNOT ASSESS EXP',
        ),
      );
    } else {
      final names = (claims.keys.toList()..sort()).join(', ');
      final hasExp = claims['exp'] is num;
      final hasIat = claims['iat'] is num;
      var lifetime = 'n/a';
      if (hasExp && hasIat) {
        final hours =
            ((claims['exp'] as num) - (claims['iat'] as num)) / 3600.0;
        lifetime = '${hours.toStringAsFixed(1)} h';
      }
      results.add(
        Result(
          'T8',
          'JWT claims (names only, no values)',
          'claims: $names; exp present: $hasExp; iat present: $hasIat; '
              'lifetime: $lifetime',
          hasExp
              ? 'EXP PRESENT (client-side expiry usable)'
              : 'NO EXP CLAIM - NEEDS DECISION',
        ),
      );
    }
  } else {
    results.add(Result('T8', '-', '-', 'SKIPPED (no valid login)'));
  }

  // T4 - guest header only, after the authenticated calls.
  if (probeProduct != null) {
    final t4Get = await run(
      () => dio.get('/cart', options: Options(headers: guest(guestA))),
    );
    final guestAfter = CartView.parse(t4Get.body);
    t4Qty = guestAfter.qtyOf(pid!);
    results.add(
      Result(
        'T4',
        'GET /cart with X-Guest-Cart A only (after T2/T3)',
        'status ${t4Get.label}, guest qty($pid)=$t4Qty (was $t1Qty)',
        token == null
            ? (t4Qty == t1Qty
                ? 'PASS (guest cart intact)'
                : 'FAIL (guest cart lost)')
            : t4Qty >= t1Qty
                ? 'GUEST CART SURVIVES (still shows items)'
                : 'GUEST CART CONSUMED/CLEARED by merge',
      ),
    );
  }
  // Restore the account cart to its pre-probe state.
  if (token != null) {
    final now = CartView.parse(
      (await run(
        () => dio.get('/cart', options: Options(headers: bearer(token!))),
      ))
          .body,
    );
    var restored = 0;
    var deleted = 0;
    final probeIds = <String>{?pid};
    if (secondProduct != null) probeIds.add(secondProduct.toString());
    for (final item in now.items) {
      CartItem? match;
      for (final b in baseline.items) {
        if (b.id.toString() == item.id.toString()) {
          match = b;
          break;
        }
      }
      final baselineItem = match;
      if (baselineItem != null) {
        if (item.quantity != baselineItem.quantity) {
          final patch = await run(
            () => dio.patch(
              '/cart/items/${item.id}',
              data: {'quantity': baselineItem.quantity},
              options: Options(headers: bearer(token!)),
            ),
          );
          if ((patch.status ?? 0) < 400) restored++;
        }
      } else if (probeIds.contains(item.productId)) {
        final del = await run(
          () => dio.delete(
            '/cart/items/${item.id}',
            options: Options(headers: bearer(token!)),
          ),
        );
        if ((del.status ?? 0) < 400) deleted++;
      }
    }
    stdout.writeln(
      'cleanup: $restored line(s) restored, $deleted probe line(s) deleted',
    );
  }
  stdout.writeln(
    pid != null
        ? 'guest cart A uses a throwaway UUID (qty($pid)=$t4Qty after the '
            'probe); no customer data was touched'
        : 'guest cart A uses a throwaway UUID; no customer data was touched',
  );
  stdout.writeln('');

  const order = ['T1', 'T2', 'T3', 'T4', 'T5', 'T6a', 'T6b', 'T6c', 'T7', 'T8'];
  results.sort((a, b) => order.indexOf(a.id).compareTo(order.indexOf(b.id)));

  stdout.writeln('| Test | Check | Observed | Verdict |');
  stdout.writeln('|---|---|---|---|');
  for (final r in results) {
    stdout.writeln(
      '| ${r.id} | ${escape(r.check)} | ${escape(r.observed)} | ${escape(r.verdict)} |',
    );
  }
  stdout.writeln('');
  final fail = results.where((r) => r.verdict.startsWith('FAIL')).length;
  final skipped = results.where((r) => r.verdict.startsWith('SKIPPED')).length;
  stdout.writeln(
    'done: ${results.length} checks, $fail fail, $skipped skipped '
    '- decision input for R5-5',
  );
}
