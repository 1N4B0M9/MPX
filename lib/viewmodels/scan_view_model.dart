import 'package:flutter/foundation.dart';

import '../models/palette_color.dart';
import '../services/color_matcher.dart';
import '../services/color_sampler.dart';

/// Immutable UI state for [ScanViewModel].
sealed class ScanState {
  const ScanState();

  /// Initial state before any scan has started.
  const factory ScanState.idle() = ScanIdle;

  /// A camera color sample is currently being captured and matched.
  const factory ScanState.scanning() = ScanScanning;

  /// A scan succeeded and produced a matched [PaletteColor].
  const factory ScanState.matched(PaletteColor color) = ScanMatched;

  /// A scan failed with a user-readable error [message].
  const factory ScanState.error(String message) = ScanError;
}

/// Idle state before a scan begins.
final class ScanIdle extends ScanState {
  /// Creates an idle [ScanState].
  const ScanIdle();
}

/// Active state while sampling and matching a color.
final class ScanScanning extends ScanState {
  /// Creates a scanning [ScanState].
  const ScanScanning();
}

/// Success state holding the matched [color].
final class ScanMatched extends ScanState {
  /// Creates a matched [ScanState] for [color].
  const ScanMatched(this.color);

  final PaletteColor color;

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is ScanMatched && color == other.color);

  @override
  int get hashCode => color.hashCode;
}

/// Error state holding a user-readable [message].
final class ScanError extends ScanState {
  /// Creates an error [ScanState] with [message].
  const ScanError(this.message);

  final String message;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ScanError && message == other.message);

  @override
  int get hashCode => message.hashCode;
}

/// Coordinates sampling a color and matching it against the palette.
class ScanViewModel extends ChangeNotifier {
  /// Creates a [ScanViewModel] with the given [sampler] and [matcher].
  ScanViewModel({required this._sampler, required this._matcher});

  final ColorSampler _sampler;
  final ColorMatcher _matcher;

  ScanState _state = const ScanState.idle();

  /// The current scan state.
  ScanState get state => _state;

  /// Samples the center color and matches it to the nearest palette swatch.
  Future<void> scan() async {
    if (_state is ScanScanning) {
      return;
    }

    _setState(const ScanState.scanning());

    try {
      final sample = await _sampler.sampleCenter();
      final match = _matcher.nearest(sample.red, sample.green, sample.blue);
      _setState(ScanState.matched(match));
    } catch (_) {
      _setState(
        const ScanState.error('Unable to sample color. Please try again.'),
      );
    }
  }

  void _setState(ScanState nextState) {
    _state = nextState;
    notifyListeners();
  }
}
