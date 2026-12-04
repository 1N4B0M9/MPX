import 'dart:typed_data';

import 'package:image/image.dart' as img;

const int _patchSize = 15;

/// Decodes [bytes] and returns the averaged 8-bit RGB channels of a centered
/// 15 × 15 pixel patch (shrunk to stay in bounds for smaller images).
///
/// Throws a [FormatException] if [bytes] cannot be decoded into a non-empty
/// image.
({int red, int green, int blue}) sampleCenterRgb(Uint8List bytes) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null || decoded.width == 0 || decoded.height == 0) {
    throw const FormatException('Unable to decode image bytes.');
  }

  final image =
      decoded.format == img.Format.uint8 &&
          decoded.numChannels >= 3 &&
          !decoded.hasPalette
      ? decoded
      : decoded.convert(format: img.Format.uint8, numChannels: 3);

  final xBounds = _centeredBounds(image.width, _patchSize);
  final yBounds = _centeredBounds(image.height, _patchSize);

  var redSum = 0;
  var greenSum = 0;
  var blueSum = 0;
  var count = 0;

  for (var y = yBounds.start; y < yBounds.end; y++) {
    for (var x = xBounds.start; x < xBounds.end; x++) {
      final pixel = image.getPixel(x, y);
      redSum += pixel.r.toInt();
      greenSum += pixel.g.toInt();
      blueSum += pixel.b.toInt();
      count++;
    }
  }

  return (
    red: (redSum / count).round(),
    green: (greenSum / count).round(),
    blue: (blueSum / count).round(),
  );
}

({int start, int end}) _centeredBounds(int length, int patchSize) {
  final span = length < patchSize ? length : patchSize;
  final start = (length - span) ~/ 2;
  return (start: start, end: start + span);
}
