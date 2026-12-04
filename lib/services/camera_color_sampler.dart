import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'color_sampler.dart';
import 'image_color_sampler.dart';

/// Immutable readiness state of a [CameraSession].
sealed class CameraSessionState {
  const CameraSessionState();

  /// Camera discovery or controller initialization is in progress.
  const factory CameraSessionState.initializing() = CameraInitializing;

  /// Camera is initialized and ready for previewing and capturing.
  const factory CameraSessionState.ready() = CameraReady;

  /// Camera permission was denied or restricted.
  const factory CameraSessionState.permissionDenied(String message) =
      CameraPermissionDenied;

  /// No camera is available or initialization failed for another reason.
  const factory CameraSessionState.unavailable(String message) =
      CameraUnavailable;
}

/// Camera is currently initializing or reinitializing.
final class CameraInitializing extends CameraSessionState {
  /// Creates a [CameraInitializing] state.
  const CameraInitializing();
}

/// Camera is ready for live preview and still capture.
final class CameraReady extends CameraSessionState {
  /// Creates a [CameraReady] state.
  const CameraReady();
}

/// Camera access was denied or restricted by the user or system policy.
final class CameraPermissionDenied extends CameraSessionState {
  /// Creates a [CameraPermissionDenied] state with [message].
  const CameraPermissionDenied(this.message);

  final String message;
}

/// Camera hardware is missing or failed to initialize.
final class CameraUnavailable extends CameraSessionState {
  /// Creates a [CameraUnavailable] state with [message].
  const CameraUnavailable(this.message);

  final String message;
}

/// Contract for a lifecycle-aware camera session that also samples center RGB.
abstract class CameraSession extends ChangeNotifier implements ColorSampler {
  /// Current camera initialization/readiness state.
  CameraSessionState get sessionState;

  /// Whether the camera is ready to capture.
  bool get isReady => sessionState is CameraReady;

  /// Initializes (or reinitializes) the camera session.
  Future<void> initialize();

  /// Updates camera ownership across app lifecycle transitions.
  Future<void> handleLifecycleChange(AppLifecycleState state);

  /// Builds the live preview widget, optionally stacking [overlay] over the
  /// actual preview area.
  Widget buildPreview({Widget? overlay});
}

/// Real device camera implementation of [CameraSession] and [ColorSampler].
class CameraColorSampler extends CameraSession {
  /// Creates a [CameraColorSampler].
  ///
  /// Optional [listCameras] and [createController] factories may be injected
  /// for unit testing.
  CameraColorSampler({
    Future<List<CameraDescription>> Function()? listCameras,
    CameraController Function(CameraDescription description)? createController,
  }) : _listCameras = listCameras ?? availableCameras,
       _createController = createController ?? _defaultCreateController;

  static const Set<String> _permissionDeniedCodes = {
    'CameraAccessDenied',
    'CameraAccessDeniedWithoutPrompt',
    'CameraAccessRestricted',
  };

  final Future<List<CameraDescription>> Function() _listCameras;
  final CameraController Function(CameraDescription description)
  _createController;

  CameraController? _controller;
  CameraSessionState _sessionState = const CameraSessionState.initializing();
  Future<void>? _initializeFuture;
  Future<void>? _pendingDispose;
  int _sessionEpoch = 0;
  bool _isDisposed = false;

  static CameraController _defaultCreateController(
    CameraDescription description,
  ) {
    return CameraController(
      description,
      ResolutionPreset.medium,
      enableAudio: false,
    );
  }

  @override
  CameraSessionState get sessionState => _sessionState;

  @override
  Future<void> initialize() {
    if (_isDisposed) {
      return Future<void>.value();
    }
    final activeController = _controller;
    if (activeController != null && activeController.value.isInitialized) {
      return Future<void>.value();
    }
    final inFlight = _initializeFuture;
    if (inFlight != null) {
      return inFlight;
    }

    final future = _initializeInternal();
    _initializeFuture = future;
    return future;
  }

  Future<void> _initializeInternal() async {
    final epoch = ++_sessionEpoch;
    _setSessionState(const CameraSessionState.initializing());

    CameraController? candidate;
    try {
      await _pendingDispose;
      if (_isDisposed || epoch != _sessionEpoch) {
        return;
      }

      final cameras = await _listCameras();
      if (_isDisposed || epoch != _sessionEpoch) {
        return;
      }
      if (cameras.isEmpty) {
        _setSessionState(
          const CameraSessionState.unavailable(
            'No camera is available on this device.',
          ),
        );
        return;
      }

      final selected = cameras.firstWhere(
        (camera) => camera.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );

      candidate = _createController(selected);
      await candidate.initialize();

      if (_isDisposed || epoch != _sessionEpoch) {
        _scheduleDispose(candidate);
        return;
      }

      _controller = candidate;
      candidate = null;
      _setSessionState(const CameraSessionState.ready());
    } on CameraException catch (error) {
      if (candidate != null) {
        _scheduleDispose(candidate);
      }
      if (_isDisposed || epoch != _sessionEpoch) {
        return;
      }
      if (_permissionDeniedCodes.contains(error.code)) {
        _setSessionState(
          const CameraSessionState.permissionDenied(
            'Camera permission is required to scan colors. '
            'Grant access in settings and retry.',
          ),
        );
      } else {
        _setSessionState(
          CameraSessionState.unavailable(
            error.description ?? 'Unable to start the camera.',
          ),
        );
      }
    } catch (_) {
      if (candidate != null) {
        _scheduleDispose(candidate);
      }
      if (_isDisposed || epoch != _sessionEpoch) {
        return;
      }
      _setSessionState(
        const CameraSessionState.unavailable(
          'Unable to start the camera. Please try again.',
        ),
      );
    } finally {
      if (epoch == _sessionEpoch) {
        _initializeFuture = null;
      }
    }
  }

  @override
  Future<void> handleLifecycleChange(AppLifecycleState state) async {
    if (_isDisposed) {
      return;
    }

    if (state == AppLifecycleState.inactive) {
      final controller = _controller;
      if (controller == null || !controller.value.isInitialized) {
        return;
      }
      await _releaseController();
      return;
    }

    if (state == AppLifecycleState.resumed) {
      await initialize();
    }
  }

  @override
  Widget buildPreview({Widget? overlay}) {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) {
      return const SizedBox.shrink();
    }
    return CameraPreview(controller, child: overlay);
  }

  @override
  Future<({int red, int green, int blue})> sampleCenter() async {
    final controller = _controller;
    if (_isDisposed || controller == null || !controller.value.isInitialized) {
      throw StateError('Camera is not ready.');
    }

    final file = await controller.takePicture();
    final bytes = await file.readAsBytes();
    return compute(sampleCenterRgb, bytes);
  }

  Future<void> _releaseController() async {
    _sessionEpoch++;
    _initializeFuture = null;
    final controller = _controller;
    _controller = null;
    _setSessionState(const CameraSessionState.initializing());
    if (controller != null) {
      final disposeFuture = controller.dispose();
      _pendingDispose = disposeFuture;
      try {
        await disposeFuture;
      } finally {
        if (identical(_pendingDispose, disposeFuture)) {
          _pendingDispose = null;
        }
      }
    }
  }

  void _scheduleDispose(CameraController controller) {
    final disposeFuture = controller.dispose();
    _pendingDispose = disposeFuture;
    unawaited(
      disposeFuture.whenComplete(() {
        if (identical(_pendingDispose, disposeFuture)) {
          _pendingDispose = null;
        }
      }),
    );
  }

  void _setSessionState(CameraSessionState nextState) {
    if (_isDisposed) {
      return;
    }
    _sessionState = nextState;
    notifyListeners();
  }

  @override
  void dispose() {
    if (_isDisposed) {
      return;
    }
    _isDisposed = true;
    _sessionEpoch++;
    _initializeFuture = null;
    final controller = _controller;
    _controller = null;
    if (controller != null) {
      unawaited(controller.dispose());
    }
    super.dispose();
  }
}
