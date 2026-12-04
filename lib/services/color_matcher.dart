import '../models/palette_color.dart';
import 'color_palette.dart';

/// Matches arbitrary 8-bit RGB colors to their nearest [ColorPalette] swatch.
class ColorMatcher {
  /// Creates a [ColorMatcher].
  const ColorMatcher();

  /// Returns the [ColorPalette.colors] swatch closest to ([red], [green], [blue])
  /// using squared Euclidean RGB distance, breaking ties toward lower IDs.
  PaletteColor nearest(int red, int green, int blue) {
    final colors = ColorPalette.colors;
    var bestMatch = colors.first;
    var bestDistance = _squaredDistance(bestMatch, red, green, blue);

    for (var i = 1; i < colors.length; i++) {
      final swatch = colors[i];
      final distance = _squaredDistance(swatch, red, green, blue);
      if (distance < bestDistance) {
        bestDistance = distance;
        bestMatch = swatch;
      }
    }
    return bestMatch;
  }

  static int _squaredDistance(
    PaletteColor swatch,
    int red,
    int green,
    int blue,
  ) {
    final dr = red - swatch.red;
    final dg = green - swatch.green;
    final db = blue - swatch.blue;
    return dr * dr + dg * dg + db * db;
  }
}
