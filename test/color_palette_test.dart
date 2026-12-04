import 'package:flutter_test/flutter_test.dart';
import 'package:mpx/models/palette_color.dart';
import 'package:mpx/services/color_palette.dart';

void main() {
  group('ColorPalette', () {
    test('contains exactly 256 distinct RGB combinations', () {
      expect(ColorPalette.colors, hasLength(256));

      final distinctRgb = ColorPalette.colors
          .map((swatch) => (swatch.red, swatch.green, swatch.blue))
          .toSet();
      expect(distinctRgb, hasLength(256));
    });

    test('assigns each swatch an ID matching its list index', () {
      for (var i = 0; i < ColorPalette.colors.length; i++) {
        expect(ColorPalette.colors[i].id, equals(i));
      }
    });

    test('matches expected anchor colors at IDs 0, 3, and 255', () {
      final anchor0 = ColorPalette.colors[0];
      expect(
        (anchor0.id, anchor0.red, anchor0.green, anchor0.blue),
        (0, 0, 0, 0),
      );

      final anchor3 = ColorPalette.colors[3];
      expect(
        (anchor3.id, anchor3.red, anchor3.green, anchor3.blue),
        (3, 0, 0, 255),
      );

      final anchor255 = ColorPalette.colors[255];
      expect(
        (anchor255.id, anchor255.red, anchor255.green, anchor255.blue),
        (255, 255, 255, 255),
      );
    });

    test('is unmodifiable and throws UnsupportedError on add', () {
      expect(
        () => ColorPalette.colors.add(
          const PaletteColor(id: 256, red: 0, green: 0, blue: 0),
        ),
        throwsUnsupportedError,
      );
    });
  });
}
