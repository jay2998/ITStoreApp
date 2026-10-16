import 'dart:io';

import 'package:e_commerce_app/core/api/api_client.dart';
import 'package:e_commerce_app/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_fixtures.dart';
import 'font_bootstrap.dart';
import 'local_image_server.dart';
import 'screenshot_harness.dart';

/// Wraps [ZeeScentsApp] in a fixed phone-sized viewport and a root
/// RepaintBoundary so captures are a clean logical frame.
class ScreenshotApp {
  static const Key captureKey = Key('screenshot-capture-boundary');

  /// Applies a Pixel-7-like logical viewport for the duration of one capture.
  ///
  /// The surface size is set on the test view *and* the tree is constrained to
  /// the same box: the live binding reports a fixed root surface, so the
  /// explicit constraint is what actually gives a phone-shaped frame.
  static void applyPhoneViewport(WidgetTester tester, {double ratio = 3.0}) {
    tester.view
      ..devicePixelRatio = ratio
      ..physicalSize = Size(
        kPhoneSize.width * ratio,
        kPhoneSize.height * ratio,
      );
    addTearDown(() {
      tester.view
        ..resetPhysicalSize()
        ..resetDevicePixelRatio();
    });
  }

  static Widget wrap({required Widget child}) {
    // The boundary wraps the phone box tightly, so `toImage` yields exactly
    // kPhoneSize regardless of the (fixed) test surface behind it.
    return Align(
      alignment: Alignment.topLeft,
      child: SizedBox(
        width: kPhoneSize.width,
        height: kPhoneSize.height,
        child: RepaintBoundary(
          key: captureKey,
          child: MediaQuery(
            data: const MediaQueryData(size: kPhoneSize, devicePixelRatio: 3.0),
            child: child,
          ),
        ),
      ),
    );
  }

  static Widget get app => wrap(child: const ItStoreApp());

  /// Tears the widget tree down and drains every pending timer and ticker.
  ///
  /// Two long-lived timers must expire first or the runner asserts:
  /// the splash screen arms a ~1.8s minimum-delay `Future.delayed`, and
  /// `flutter_cache_manager` schedules a periodic cache-cleanup sweep.
  static Future<void> disposeTree(WidgetTester tester) async {
    for (var i = 0; i < 130; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pumpWidget(const SizedBox.shrink());
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    // Unmounting stops the carousel, but the network image cache it primed
    // can still have one-shot timers in flight. Advance the fake clock far
    // enough for them to land; this costs no wall-clock time.
    await tester.pump(const Duration(seconds: 60));
  }

  /// Gives `CachedNetworkImage` real time to download, cache and decode.
  ///
  /// The cache manager performs genuine HTTP and file IO, which only
  /// progresses on a real (non-fake) clock, so this must use the live
  /// binding and real delays.
  static Future<void> warmUpImages(
    WidgetTester tester, {
    int rounds = 8,
    Duration wait = const Duration(milliseconds: 150),
  }) async {
    for (var i = 0; i < rounds; i++) {
      await tester.pump(wait);
    }
  }
}

/// Boots the fixture environment: loopback image server, JSON API stub,
/// `path_provider` mock and the bundled typefaces.
Future<void> installFixtures({Map<String, dynamic>? routeOverrides}) async {
  // Every face used by AppTextStyles ships in assets/fonts/, so never hit the
  // network for type. An unhandled fetch here would stall test shutdown.
  GoogleFonts.config.allowRuntimeFetching = false;

  final server = await LocalImageServer.start();
  AppFixtures.configureImages(server.origin);

  // `flutter_test` installs an `HttpOverrides` that fails every request with
  // a 400. Clearing it lets `CachedNetworkImage` actually reach the loopback
  // image server above.
  HttpOverrides.global = null;

  _mockPathProvider();
  installApiAdapter(<String, dynamic>{
    ...AppFixtures.routes(),
    ...?routeOverrides,
  });
  await FontBootstrap.load();

  addTearDown(() async {
    await server.stop();
  });
}

/// Points `path_provider` at a temp directory so `flutter_cache_manager`
/// (used by `CachedNetworkImage`) can open its on-disk cache.
void _mockPathProvider() {
  final dir = Directory.systemTemp.createTempSync('itstore_shots');
  const channel = MethodChannel('plugins.flutter.io/path_provider');

  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(channel, (MethodCall call) async {
        switch (call.method) {
          case 'getApplicationSupportDirectory':
          case 'getApplicationDocumentsDirectory':
          case 'getTemporaryDirectory':
          case 'getLibraryDirectory':
          case 'getApplicationCacheDirectory':
            return dir.path;
          default:
            return null;
        }
      });

  addTearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    if (dir.existsSync()) {
      try {
        dir.deleteSync(recursive: true);
      } catch (_) {
        // A locked cache file is harmless; the OS temp dir reclaims it.
      }
    }
  });
}

/// Releases the transport overrides so the test isolate can shut down.
/// The shared [ApiClient] singleton is deliberately left open: it is reused
/// by every test in the file and closing it makes later boots fail.
void resetFixtures() {
  HttpOverrides.global = null;
}
