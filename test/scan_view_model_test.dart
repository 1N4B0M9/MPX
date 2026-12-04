import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mpx/services/color_matcher.dart';
import 'package:mpx/services/color_sampler.dart';
import 'package:mpx/viewmodels/scan_view_model.dart';

class _FakeColorSampler implements ColorSampler {
  int callCount = 0;
  Future<({int red, int green, int blue})> Function()? onSample;

  @override
  Future<({int red, int green, int blue})> sampleCenter() {
    callCount++;
    final handler = onSample;
    if (handler == null) {
      throw StateError('No sample handler configured');
    }
    return handler();
  }
}

void main() {
  group('ScanViewModel', () {
    test(
      'transitions idle -> scanning -> matched with swatch ID 224',
      () async {
        final sampler = _FakeColorSampler()
          ..onSample = () async => (red: 248, green: 9, blue: 7);
        final viewModel = ScanViewModel(
          sampler: sampler,
          matcher: const ColorMatcher(),
        );

        final history = <ScanState>[viewModel.state];
        viewModel.addListener(() => history.add(viewModel.state));

        await viewModel.scan();

        expect(history, hasLength(3));
        expect(history[0], isA<ScanIdle>());
        expect(history[1], isA<ScanScanning>());
        expect(history[2], isA<ScanMatched>());
        final matched = history[2] as ScanMatched;
        expect(matched.color.id, 224);
      },
    );

    test('ignores a second scan call while a scan is in progress', () async {
      final completer = Completer<({int red, int green, int blue})>();
      final sampler = _FakeColorSampler()..onSample = () => completer.future;
      final viewModel = ScanViewModel(
        sampler: sampler,
        matcher: const ColorMatcher(),
      );

      final notifications = <ScanState>[];
      viewModel.addListener(() => notifications.add(viewModel.state));

      final firstScan = viewModel.scan();
      final secondScan = viewModel.scan();

      expect(sampler.callCount, 1);
      expect(viewModel.state, isA<ScanScanning>());

      completer.complete((red: 0, green: 0, blue: 0));
      await Future.wait([firstScan, secondScan]);

      expect(sampler.callCount, 1);
      expect(notifications, hasLength(2));
      expect(notifications[0], isA<ScanScanning>());
      expect(notifications[1], isA<ScanMatched>());
      expect((viewModel.state as ScanMatched).color.id, 0);
    });

    test('enters error on failure and recovers on a subsequent scan', () async {
      var shouldFail = true;
      final sampler = _FakeColorSampler()
        ..onSample = () async {
          if (shouldFail) {
            throw Exception('Camera unavailable');
          }
          return (red: 255, green: 255, blue: 255);
        };
      final viewModel = ScanViewModel(
        sampler: sampler,
        matcher: const ColorMatcher(),
      );

      final notifications = <ScanState>[];
      viewModel.addListener(() => notifications.add(viewModel.state));

      await viewModel.scan();

      expect(viewModel.state, isA<ScanError>());
      expect((viewModel.state as ScanError).message, isNotEmpty);

      shouldFail = false;
      await viewModel.scan();

      expect(notifications, hasLength(4));
      expect(notifications[0], isA<ScanScanning>());
      expect(notifications[1], isA<ScanError>());
      expect(notifications[2], isA<ScanScanning>());
      expect(notifications[3], isA<ScanMatched>());
      expect((viewModel.state as ScanMatched).color.id, 255);
    });
  });
}
