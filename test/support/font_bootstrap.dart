import 'dart:io';
// ignore: unnecessary_import
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Registers the bundled Inter, Plus Jakarta Sans, Space Grotesk, JetBrains
/// Mono and Playfair Display faces under the exact family names `google_fonts`
/// emits (`<Family>_<weight>`, e.g. `Inter_600`).
///
/// `google_fonts` would otherwise resolve these through its own asset
/// manifest lookup, which silently falls back to the test placeholder font
/// and renders every glyph as a box.
class FontBootstrap {
  static bool _loaded = false;

  /// Maps a `google_fonts` family name to the asset file backing it.
  /// Family identifiers come from the generated parts, e.g. `Inter` and
  /// `PlayfairDisplay` (the latter has no space in the generated code).
  static const Map<String, String> _assets = <String, String>{
    'Inter_regular': 'assets/fonts/Inter-Regular.ttf',
    'Inter_500': 'assets/fonts/Inter-Medium.ttf',
    'Inter_600': 'assets/fonts/Inter-SemiBold.ttf',
    'Inter_700': 'assets/fonts/Inter-Bold.ttf',
    'Inter_800': 'assets/fonts/Inter-ExtraBold.ttf',
    'Inter_900': 'assets/fonts/Inter-Black.ttf',
    'PlayfairDisplay_regular': 'assets/fonts/PlayfairDisplay-Regular.ttf',
    'PlayfairDisplay_500': 'assets/fonts/PlayfairDisplay-Medium.ttf',
    'PlayfairDisplay_600': 'assets/fonts/PlayfairDisplay-SemiBold.ttf',
    'PlayfairDisplay_700': 'assets/fonts/PlayfairDisplay-Bold.ttf',
    'PlayfairDisplay_800': 'assets/fonts/PlayfairDisplay-ExtraBold.ttf',
    'PlayfairDisplay_900': 'assets/fonts/PlayfairDisplay-Black.ttf',
    'PlusJakartaSans_regular': 'assets/fonts/PlusJakartaSans-Regular.ttf',
    'PlusJakartaSans_500': 'assets/fonts/PlusJakartaSans-Medium.ttf',
    'PlusJakartaSans_600': 'assets/fonts/PlusJakartaSans-SemiBold.ttf',
    'PlusJakartaSans_700': 'assets/fonts/PlusJakartaSans-Bold.ttf',
    'PlusJakartaSans_800': 'assets/fonts/PlusJakartaSans-ExtraBold.ttf',
    'SpaceGrotesk_300': 'assets/fonts/SpaceGrotesk-Light.ttf',
    'SpaceGrotesk_light': 'assets/fonts/SpaceGrotesk-Light.ttf',
    'SpaceGrotesk_regular': 'assets/fonts/SpaceGrotesk-Regular.ttf',
    'SpaceGrotesk_500': 'assets/fonts/SpaceGrotesk-Medium.ttf',
    'SpaceGrotesk_600': 'assets/fonts/SpaceGrotesk-SemiBold.ttf',
    'SpaceGrotesk_700': 'assets/fonts/SpaceGrotesk-Bold.ttf',
    'JetBrainsMono_regular': 'assets/fonts/JetBrainsMono-Regular.ttf',
    'JetBrainsMono_500': 'assets/fonts/JetBrainsMono-Medium.ttf',
    'JetBrainsMono_600': 'assets/fonts/JetBrainsMono-SemiBold.ttf',
    'JetBrainsMono_700': 'assets/fonts/JetBrainsMono-Bold.ttf',
    'JetBrainsMono_800': 'assets/fonts/JetBrainsMono-ExtraBold.ttf',
    // Plain family names, used as the fontFamilyFallback by google_fonts.
    'Inter': 'assets/fonts/Inter-Regular.ttf',
    'PlayfairDisplay': 'assets/fonts/PlayfairDisplay-Regular.ttf',
    'PlusJakartaSans': 'assets/fonts/PlusJakartaSans-Regular.ttf',
    'SpaceGrotesk': 'assets/fonts/SpaceGrotesk-Regular.ttf',
    'JetBrainsMono': 'assets/fonts/JetBrainsMono-Regular.ttf',
    'Roboto': 'assets/fonts/Inter-Regular.ttf',
  };

  static Future<void> load() async {
    if (_loaded) return;
    _loaded = true;

    final bundle = rootBundle;
    final missing = <String>[];

    for (final entry in _assets.entries) {
      try {
        final data = await bundle.load(entry.value);
        final loader = FontLoader(entry.key)
          ..addFont(
            Future<ByteData>.value(
              ByteData.sublistView(
                Uint8List.fromList(
                  data.buffer.asUint8List(
                    data.offsetInBytes,
                    data.lengthInBytes,
                  ),
                ),
              ),
            ),
          );
        await loader.load();
      } catch (_) {
        missing.add(entry.value);
      }
    }

    // Material icons ship with the SDK, not in the asset bundle. Without
    // this every Icon paints as a hollow box.
    try {
      final iconData = _loadSdkIconFont();
      final iconLoader = FontLoader('MaterialIcons')
        ..addFont(Future<ByteData>.value(iconData));
      await iconLoader.load();
    } catch (_) {
      missing.add('MaterialIcons (SDK)');
    }

    if (missing.isNotEmpty) {
      throw StateError('Missing bundled font assets: ${missing.join(', ')}');
    }
  }

  /// Reads the Material Icons font that ships inside the Flutter SDK.
  ///
  /// The read is synchronous on purpose: this runs inside the fake-async test
  /// zone, where a real async file read would never complete.
  static ByteData _loadSdkIconFont() {
    final fileName = 'materialicons-regular.otf';
    final candidates = <String>[];

    // Walk up from the running executable to locate <flutter>/bin/cache.
    var dir = File(Platform.resolvedExecutable).parent;
    for (var i = 0; i < 8; i++) {
      candidates.add(
        '${dir.path}${Platform.pathSeparator}bin${Platform.pathSeparator}cache'
        '${Platform.pathSeparator}artifacts${Platform.pathSeparator}material_fonts'
        '${Platform.pathSeparator}$fileName',
      );
      dir = dir.parent;
    }

    for (final path in candidates) {
      final file = File(path);
      if (file.existsSync()) {
        return ByteData.sublistView(file.readAsBytesSync());
      }
    }
    throw StateError(
      '$fileName not found (searched ${candidates.length} paths)',
    );
  }
}
