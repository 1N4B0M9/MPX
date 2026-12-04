import 'package:flutter_test/flutter_test.dart';
import 'package:mpx/services/color_matcher.dart';
import 'package:mpx/services/color_palette.dart';

void main() {
  group('ColorMatcher', () {
    const matcher = ColorMatcher();

    test('returns the exact same swatch for all 256 palette colors', () {
      for (final swatch in ColorPalette.colors) {
        final matched = matcher.nearest(swatch.red, swatch.green, swatch.blue);
        expect(matched, same(swatch));
      }
    });

    test('matches (248, 9, 7) to pure red (255, 0, 0) at ID 224', () {
      final matched = matcher.nearest(248, 9, 7);
      expect(matched.id, 224);
      expect((matched.red, matched.green, matched.blue), (255, 0, 0));
    });

    test('breaks equidistant ties toward the lower ID', () {
      final matched = matcher.nearest(18, 0, 0);
      expect(matched.id, 0);
      expect((matched.red, matched.green, matched.blue), (0, 0, 0));
    });
  });
}
