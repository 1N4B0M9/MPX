import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:mpx/services/image_color_sampler.dart';

void main() {
  group('sampleCenterRgb', () {
    test(
      'returns pure red for a 31x31 blue image with a centered 15x15 red patch',
      () {
        final image = img.Image(width: 31, height: 31);
        img.fill(image, color: img.ColorRgb8(0, 0, 255));

        for (var y = 8; y < 23; y++) {
          for (var x = 8; x < 23; x++) {
            image.setPixelRgb(x, y, 255, 0, 0);
          }
        }

        final bytes = Uint8List.fromList(img.encodePng(image));
        expect(sampleCenterRgb(bytes), (red: 255, green: 0, blue: 0));
      },
    );

    test(
      'averages and rounds a 2x1 black-and-white image to (128, 128, 128)',
      () {
        final image = img.Image(width: 2, height: 1);
        image.setPixelRgb(0, 0, 0, 0, 0);
        image.setPixelRgb(1, 0, 255, 255, 255);

        final bytes = Uint8List.fromList(img.encodePng(image));
        expect(sampleCenterRgb(bytes), (red: 128, green: 128, blue: 128));
      },
    );

    test('throws FormatException for invalid image bytes', () {
      final invalidBytes = Uint8List.fromList([1, 2, 3, 4]);
      expect(() => sampleCenterRgb(invalidBytes), throwsFormatException);
    });
  });
}
