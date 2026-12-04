import 'dart:async';
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:mpx/services/camera_color_sampler.dart';

class _FakeCameraController extends CameraController {
  _FakeCameraController(
    CameraDescription description, {
    this.onInitialize,
    this.onTakePicture,
  }) : super(description, ResolutionPreset.medium, enableAudio: false);

  final Future<void> Function()? onInitialize;
  final Future<XFile> Function()? onTakePicture;
  int initializeCalls = 0;
  int disposeCalls = 0;

  @override
  Future<void> initialize() async {
    initializeCalls++;
    if (onInitialize != null) {
      await onInitialize!();
    }
    value = value.copyWith(isInitialized: true);
  }

  @override
  Future<XFile> takePicture() async {
    final handler = onTakePicture;
    if (handler == null) {
      throw StateError('No capture handler configured');
    }
    return handler();
  }

  @override
  Future<void> dispose() async {
    disposeCalls++;
    value = value.copyWith(isInitialized: false);
    await super.dispose();
  }
}

CameraDescription _camera(String name, CameraLensDirection direction) {
  return CameraDescription(
    name: name,
    lensDirection: direction,
    sensorOrientation: 90,
  );
}

Uint8List _solidPng(int red, int green, int blue) {
  final image = img.Image(width: 20, height: 20);
  img.fill(image, color: img.ColorRgb8(red, green, blue));
  return Uint8List.fromList(img.encodePng(image));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('CameraColorSampler', () {
    test('selects rear camera and samples center RGB via compute', () async {
      CameraDescription? selectedCamera;
      late _FakeCameraController controller;

      final sampler = CameraColorSampler(
        listCameras: () async => [
          _camera('front', CameraLensDirection.front),
          _camera('back', CameraLensDirection.back),
        ],
        createController: (description) {
          selectedCamera = description;
          controller = _FakeCameraController(
            description,
            onTakePicture: () async => XFile.fromData(_solidPng(248, 9, 7)),
          );
          return controller;
        },
      );

      await sampler.initialize();

      expect(selectedCamera?.name, 'back');
      expect(controller.enableAudio, isFalse);
      expect(sampler.sessionState, isA<CameraReady>());

      final sample = await sampler.sampleCenter();
      expect(sample, (red: 248, green: 9, blue: 7));

      sampler.dispose();
      expect(controller.disposeCalls, 1);
    });

    test('reports unavailable when no camera exists', () async {
      final sampler = CameraColorSampler(listCameras: () async => const []);

      await sampler.initialize();

      expect(sampler.sessionState, isA<CameraUnavailable>());
      sampler.dispose();
    });

    test('reports permissionDenied on CameraAccessDenied', () async {
      late _FakeCameraController controller;
      final sampler = CameraColorSampler(
        listCameras: () async => [_camera('back', CameraLensDirection.back)],
        createController: (description) {
          controller = _FakeCameraController(
            description,
            onInitialize: () async => throw CameraException(
              'CameraAccessDenied',
              'User denied camera permission.',
            ),
          );
          return controller;
        },
      );

      await sampler.initialize();

      expect(sampler.sessionState, isA<CameraPermissionDenied>());
      expect(controller.disposeCalls, 1);
      sampler.dispose();
    });

    test(
      'guards against duplicate initialize calls and disposal mid-init',
      () async {
        final initCompleter = Completer<void>();
        var createdCount = 0;
        late _FakeCameraController controller;

        final sampler = CameraColorSampler(
          listCameras: () async => [_camera('back', CameraLensDirection.back)],
          createController: (description) {
            createdCount++;
            controller = _FakeCameraController(
              description,
              onInitialize: () => initCompleter.future,
            );
            return controller;
          },
        );

        final first = sampler.initialize();
        final second = sampler.initialize();
        await Future<void>.delayed(Duration.zero);

        expect(createdCount, 1);
        expect(controller.initializeCalls, 1);

        sampler.dispose();
        initCompleter.complete();
        await Future.wait([first, second]);

        expect(controller.disposeCalls, 1);
        expect(sampler.isReady, isFalse);
      },
    );

    test('releases camera on inactive and reinitializes on resumed', () async {
      final controllers = <_FakeCameraController>[];
      final sampler = CameraColorSampler(
        listCameras: () async => [_camera('back', CameraLensDirection.back)],
        createController: (description) {
          final controller = _FakeCameraController(description);
          controllers.add(controller);
          return controller;
        },
      );

      await sampler.initialize();
      expect(sampler.isReady, isTrue);
      expect(controllers, hasLength(1));

      await sampler.handleLifecycleChange(AppLifecycleState.inactive);
      expect(controllers.first.disposeCalls, 1);
      expect(sampler.sessionState, isA<CameraInitializing>());

      await sampler.handleLifecycleChange(AppLifecycleState.resumed);
      expect(controllers, hasLength(2));
      expect(sampler.isReady, isTrue);

      sampler.dispose();
    });
  });
}
