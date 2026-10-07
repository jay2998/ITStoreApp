import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:dio/dio.dart';
import 'package:e_commerce_app/core/api/api_client.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'app_test_harness.dart';

/// Pixel dimensions of the captured frames (a 1x logical phone screen).
const Size kPhoneSize = Size(390, 844);

/// Device pixel ratio used when rasterising frames (3x => 1170x2532 PNGs).
const double kPixelRatio = 3.0;

/// Output folder for the captured PNG frames.
const String kOutputDir = 'screenshots';

/// Swaps the shared [ApiClient]'s transport for deterministic fixtures.
void installApiAdapter(Map<String, dynamic> routes) {
  ApiClient().dio.httpClientAdapter = FixtureApiAdapter(routes);
}

/// Serves deterministic JSON for every API path the app calls, so screens
/// render with realistic data and no network access.
class FixtureApiAdapter implements HttpClientAdapter {
  FixtureApiAdapter(this._routes);

  final Map<String, dynamic> _routes;
  final List<String> requestedPaths = <String>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final path = options.path;
    requestedPaths.add('${options.method} $path');

    dynamic body =
        _resolve(path) ??
        <String, dynamic>{'success': true, 'data': <dynamic>[]};
    // A route may serve a Future or a Future-returning closure so a capture
    // can freeze a screen while the response is still in flight.
    if (body is Function) body = body();
    if (body is Future) body = await body;
    return ResponseBody.fromString(
      jsonEncode(body),
      200,
      headers: <String, List<String>>{
        Headers.contentTypeHeader: <String>[Headers.jsonContentType],
      },
    );
  }

  dynamic _resolve(String path) {
    if (_routes.containsKey(path)) return _routes[path];
    // Strip query strings and ids so a family of routes can share one fixture.
    final withoutQuery = path.split('?').first;
    for (final entry in _routes.entries) {
      final key = entry.key;
      if (!key.contains(':')) continue;
      // Build the pattern from the raw key: RegExp.escape leaves ':' alone
      // (it is not a metacharacter), so segments are swapped first and the
      // literal parts are escaped afterwards.
      final pattern = '^'
          '${key.split('/').map((seg) => seg.startsWith(':') ? '[^/]+' : RegExp.escape(seg)).join('/')}'
          '\$';
      if (RegExp(pattern).hasMatch(withoutQuery)) return entry.value;
    }
    return null;
  }

  @override
  void close({bool force = false}) {}
}

/// Owns the output directory and the PNG encoder used for each capture.
class ScreenshotWriter {
  ScreenshotWriter(this.testName) {
    _ensureDirectory();
  }

  final String testName;
  final List<String> written = <String>[];

  static void _ensureDirectory() {
    final dir = Directory(kOutputDir);
    if (!dir.existsSync()) dir.createSync(recursive: true);
  }

  Future<void> capture(WidgetTester tester, String name) async {
    // Resolve any in-flight image work before freezing the frame.
    await ScreenshotApp.warmUpImages(tester);

    await _grab(tester, name);
  }

  /// Grabs the current frame without draining timers.
  ///
  /// Used for the splash, whose bootstrap navigates away after 1800ms: warming
  /// images would advance past that and capture the next screen instead.
  Future<void> captureImmediately(WidgetTester tester, String name) async {
    await _grab(tester, name);
  }

  /// Grabs a magnified crop of [region] (global logical coordinates) so
  /// hairlines and path joins can be inspected at full size.
  Future<void> captureZoom(
    WidgetTester tester,
    String name, {
    required Rect region,
    double zoom = 6.0,
  }) async {
    await ScreenshotApp.warmUpImages(tester);

    final boundary = _findBoundary(tester);
    final boundaryRect = tester.getRect(
      find.byKey(const Key('screenshot-capture-boundary')),
    );
    // `OffsetLayer.toImage` works in the layer's own coordinate space, so the
    // global rect has to be shifted onto the boundary first, then clipped: the
    // raised circle deliberately paints outside the bar it belongs to.
    final local = region
        .shift(-boundaryRect.topLeft)
        .intersect(Offset.zero & boundaryRect.size);

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));

    final bytes = await tester.runAsync(() async {
      final ui.Image image = await (boundary.debugLayer! as OffsetLayer).toImage(
        local,
        pixelRatio: zoom,
      );
      final ByteData? data = await image.toByteData(
        format: ui.ImageByteFormat.png,
      );
      image.dispose();
      if (data == null) throw StateError('Failed to encode PNG for $name');
      return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    });

    if (bytes == null) throw StateError('Zoom capture produced no bytes');
    final file = File('$kOutputDir/${_prefix()}_$name.png');
    file.writeAsBytesSync(bytes);
    written.add(file.path);
  }

  Future<void> _grab(WidgetTester tester, String name) async {
    final boundary = _findBoundary(tester);

    // Let fonts, images and animations settle before the frame is grabbed.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));

    // `toImage`/`toByteData` are real async engine calls and must run outside
    // the fake-async zone.
    final bytes = await tester.runAsync(() async {
      final ui.Image image = await boundary.toImage(pixelRatio: kPixelRatio);
      final ByteData? data = await image.toByteData(
        format: ui.ImageByteFormat.png,
      );
      image.dispose();
      if (data == null) throw StateError('Failed to encode PNG for $name');
      return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    });

    if (bytes == null) throw StateError('Capture produced no bytes for $name');

    final file = File('$kOutputDir/${_prefix()}_$name.png');
    file.writeAsBytesSync(bytes);
    written.add(file.path);
  }

  String _prefix() => testName;

  RenderRepaintBoundary _findBoundary(WidgetTester tester) {
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(const Key('screenshot-capture-boundary')),
    );
    if (boundary.size.isEmpty) {
      throw StateError('Capture boundary has no size (${boundary.size})');
    }
    return boundary;
  }
}
