/// An immutable RGB color entry belonging to a palette.
class PaletteColor {
  /// Creates an immutable [PaletteColor] with the given [id] and RGB channels.
  const PaletteColor({
    required this.id,
    required this.red,
    required this.green,
    required this.blue,
  });

  final int id;
  final int red;
  final int green;
  final int blue;
}
