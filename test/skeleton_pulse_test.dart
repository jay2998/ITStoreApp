import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:e_commerce_app/theme/app_colors.dart';
import 'package:e_commerce_app/widgets/common/skeleton_box.dart';
import 'package:e_commerce_app/widgets/product/product_card_skeleton.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

const Key _frameKey = Key('skeleton-pulse-frame');

Rect _rect(WidgetTester tester, Finder f) {
  final box = tester.renderObject<RenderBox>(f);
  return box.localToGlobal(Offset.zero) & box.size;
}

/// Raw RGBA of [_frameKey] exactly as painted right now.
Future<Uint8List> _capture(WidgetTester tester) async {
  Uint8List? bytes;
  await tester.runAsync(() async {
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(_frameKey),
    );
    final image = await boundary.toImage(pixelRatio: 1);
    final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    bytes = data!.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    image.dispose();
  });
  return bytes!;
}

/// One logical pixel of [_frameKey], in boundary coordinates.
Future<Color> _sample(WidgetTester tester, Offset point) async {
  Uint8List? bytes;
  var width = 0;
  await tester.runAsync(() async {
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(_frameKey),
    );
    final image = await boundary.toImage(pixelRatio: 1);
    width = image.width;
    final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    bytes = data!.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    image.dispose();
  });
  final index = ((point.dy.floor() * width) + point.dx.floor()) * 4;
  return Color.fromARGB(
    255,
    bytes![index],
    bytes![index + 1],
    bytes![index + 2],
  );
}

List<int> _rgb(Color c) => [
  (c.r * 255).round(),
  (c.g * 255).round(),
  (c.b * 255).round(),
];

Matcher _near(Color expected, [int tolerance = 4]) {
  final target = _rgb(expected);
  return predicate<List<int>>(
    (actual) =>
        actual.length == target.length &&
        [for (var i = 0; i < target.length; i++) i]
            .every((i) => (actual[i] - target[i]).abs() <= tolerance),
    'rgb within $tolerance of $target',
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('skeleton pulse sweeps border over a surfaceMuted tile', (
    tester,
  ) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(360, 640);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Scaffold(
          backgroundColor: AppColors.surface,
          body: Center(
            child: RepaintBoundary(
              key: _frameKey,
              child: const SkeletonBox(width: 220, height: 90),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    final tile = _rect(tester, find.byType(SkeletonBox));
    final boundary = _rect(tester, find.byKey(_frameKey));
    final centre = tile.center - boundary.topLeft;

    final lowBytes = await _capture(tester);
    final low = await _sample(tester, centre);

    // One full sweep of the 1400ms controller: the other end of the pulse.
    await tester.pump(const Duration(milliseconds: 1400));

    final highBytes = await _capture(tester);
    final high = await _sample(tester, centre);

    expect(
      highBytes,
      isNot(equals(lowBytes)),
      reason:
          'the two pulse states '
          'must differ on screen ($low -> $high)',
    );
    expect(
      _rgb(low),
      _near(AppColors.surfaceMuted),
      reason:
          'resting tile is '
          'surfaceMuted',
    );
    expect(
      _rgb(high),
      _near(AppColors.border),
      reason:
          'peak of the pulse is '
          'the border colour',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('card skeleton pulses its tiles and keeps the card white', (
    tester,
  ) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(360, 640);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Scaffold(
          backgroundColor: AppColors.surface,
          body: Center(
            child: RepaintBoundary(
              key: _frameKey,
              child: const SizedBox(
                width: 200,
                height: 360,
                child: ProductCardSkeleton(),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    final card = _rect(tester, find.byType(ProductCardSkeleton));
    final boundary = _rect(tester, find.byKey(_frameKey));
    // Middle of the 3:4 image block at the top of the card.
    final tilePoint =
        Offset(card.center.dx, card.top + card.width * 4 / 3 / 2) -
        boundary.topLeft;
    // Just below the image, in the card's white body padding.
    final bodyPoint =
        Offset(card.right - 6, card.top + card.width * 4 / 3 + 8) -
        boundary.topLeft;

    final lowTile = await _sample(tester, tilePoint);
    final lowBody = await _sample(tester, bodyPoint);

    await tester.pump(const Duration(milliseconds: 1400));

    final highTile = await _sample(tester, tilePoint);
    final highBody = await _sample(tester, bodyPoint);

    expect(highTile, isNot(equals(lowTile)), reason: 'the image tile pulses');
    expect(_rgb(lowTile), _near(AppColors.surfaceMuted));
    expect(_rgb(highTile), _near(AppColors.border));

    expect(
      lowBody,
      equals(const Color(0xFFFFFFFF)),
      reason: 'card body starts white',
    );
    expect(
      highBody,
      equals(const Color(0xFFFFFFFF)),
      reason: 'the pulse must not wash out the card itself',
    );
    expect(tester.takeException(), isNull);
  });
}
