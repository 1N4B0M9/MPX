import '../models/palette_color.dart';

/// Fixed 256-color RGB palette using 8 red, 8 green, and 4 blue levels.
class ColorPalette {
  const ColorPalette._();

  static const int _redLevels = 8;
  static const int _greenLevels = 8;
  static const int _blueLevels = 4;

  /// Unmodifiable list of the 256 palette colors ordered by ID (0..255).
  static final List<PaletteColor> colors = List.unmodifiable(_generateColors());

  static List<int> _channelValues(int levels) => List<int>.generate(
    levels,
    (index) => (index * 255 / (levels - 1)).round(),
  );

  static List<PaletteColor> _generateColors() {
    final reds = _channelValues(_redLevels);
    final greens = _channelValues(_greenLevels);
    final blues = _channelValues(_blueLevels);

    final palette = <PaletteColor>[];
    for (var redIndex = 0; redIndex < _redLevels; redIndex++) {
      for (var greenIndex = 0; greenIndex < _greenLevels; greenIndex++) {
        for (var blueIndex = 0; blueIndex < _blueLevels; blueIndex++) {
          palette.add(
            PaletteColor(
              id: redIndex * 32 + greenIndex * 4 + blueIndex,
              red: reds[redIndex],
              green: greens[greenIndex],
              blue: blues[blueIndex],
            ),
          );
        }
      }
    }
    return palette;
  }
}
