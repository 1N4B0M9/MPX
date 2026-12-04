import 'color_sampler.dart';

/// Deterministic [ColorSampler] returning a fixed RGB sample for demo scans.
class DemoColorSampler implements ColorSampler {
  /// Creates a [DemoColorSampler].
  const DemoColorSampler();

  @override
  Future<({int red, int green, int blue})> sampleCenter() =>
      Future.value((red: 248, green: 9, blue: 7));
}
