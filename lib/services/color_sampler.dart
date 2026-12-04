/// Interface for sampling an RGB color from the center of the camera feed.
abstract interface class ColorSampler {
  /// Samples the center pixel and returns raw 8-bit RGB channel values.
  Future<({int red, int green, int blue})> sampleCenter();
}
