import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx/config/firebase_env.dart';

void main() {
  group('FirebaseEnv', () {
    test('returns null when required values are missing', () {
      expect(
        FirebaseEnv.resolveOptions(
          isWeb: false,
          platform: TargetPlatform.android,
          projectId: '',
          messagingSenderId: '123456',
          sharedApiKey: 'key',
          sharedAppId: 'app',
        ),
        isNull,
      );

      expect(
        FirebaseEnv.resolveOptions(
          isWeb: false,
          platform: TargetPlatform.iOS,
          projectId: 'my-project',
          messagingSenderId: '123456',
          sharedApiKey: '',
          sharedAppId: '',
        ),
        isNull,
      );
    });

    test('resolves shared values and omits blank optional fields', () {
      final options = FirebaseEnv.resolveOptions(
        isWeb: false,
        platform: TargetPlatform.android,
        projectId: 'my-project',
        messagingSenderId: '123456',
        sharedApiKey: 'shared-key',
        sharedAppId: 'shared-app',
        storageBucket: '   ',
      );

      expect(options, isNotNull);
      expect(options!.projectId, 'my-project');
      expect(options.messagingSenderId, '123456');
      expect(options.apiKey, 'shared-key');
      expect(options.appId, 'shared-app');
      expect(options.storageBucket, isNull);
    });

    test('prefers platform-specific values over shared defaults', () {
      final iosOptions = FirebaseEnv.resolveOptions(
        isWeb: false,
        platform: TargetPlatform.iOS,
        projectId: 'my-project',
        messagingSenderId: '123456',
        storageBucket: 'my-project.firebasestorage.app',
        sharedApiKey: 'shared-key',
        sharedAppId: 'shared-app',
        iosApiKey: 'ios-key',
        iosAppId: 'ios-app',
        iosBundleId: 'com.example.mpx',
      );

      expect(iosOptions, isNotNull);
      expect(iosOptions!.apiKey, 'ios-key');
      expect(iosOptions.appId, 'ios-app');
      expect(iosOptions.iosBundleId, 'com.example.mpx');
      expect(iosOptions.storageBucket, 'my-project.firebasestorage.app');

      final webOptions = FirebaseEnv.resolveOptions(
        isWeb: true,
        platform: TargetPlatform.macOS,
        projectId: 'my-project',
        messagingSenderId: '123456',
        sharedApiKey: 'shared-key',
        sharedAppId: 'shared-app',
        webApiKey: 'web-key',
        webAppId: 'web-app',
        authDomain: 'my-project.firebaseapp.com',
      );

      expect(webOptions, isNotNull);
      expect(webOptions!.apiKey, 'web-key');
      expect(webOptions.appId, 'web-app');
      expect(webOptions.authDomain, 'my-project.firebaseapp.com');
    });
  });
}
