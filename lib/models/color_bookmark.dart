/// An immutable user bookmark referencing a palette swatch by [colorId].
class ColorBookmark {
  /// Creates an immutable [ColorBookmark] for the swatch with [colorId].
  const ColorBookmark({
    required this.colorId,
    this.title = '',
    this.note = '',
    this.url = '',
  });

  final int colorId;
  final String title;
  final String note;
  final String url;
}
