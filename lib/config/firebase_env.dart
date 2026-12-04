import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// Reads Firebase configuration passed at build/run time via `--dart-define` or
/// `--dart-define-from-file=.env` so API keys never need to be committed.
class FirebaseEnv {
  const FirebaseEnv._();

  static const String _projectId = String.fromEnvironment(
    'FIREBASE_PROJECT_ID',
  );
  static const String _messagingSenderId = String.fromEnvironment(
    'FIREBASE_MESSAGING_SENDER_ID',
  );
  static const String _storageBucket = String.fromEnvironment(
    'FIREBASE_STORAGE_BUCKET',
  );
  static const String _authDomain = String.fromEnvironment(
    'FIREBASE_AUTH_DOMAIN',
  );

  static const String _sharedApiKey = String.fromEnvironment(
    'FIREBASE_API_KEY',
  );
  static const String _sharedAppId = String.fromEnvironment('FIREBASE_APP_ID');

  static const String _androidApiKey = String.fromEnvironment(
    'FIREBASE_ANDROID_API_KEY',
  );
  static const String _androidAppId = String.fromEnvironment(
    'FIREBASE_ANDROID_APP_ID',
  );

  static const String _iosApiKey = String.fromEnvironment(
    'FIREBASE_IOS_API_KEY',
  );
  static const String _iosAppId = String.fromEnvironment('FIREBASE_IOS_APP_ID');
  static const String _iosBundleId = String.fromEnvironment(
    'FIREBASE_IOS_BUNDLE_ID',
  );

  static const String _webApiKey = String.fromEnvironment(
    'FIREBASE_WEB_API_KEY',
  );
  static const String _webAppId = String.fromEnvironment('FIREBASE_WEB_APP_ID');

  /// Initializes the default [FirebaseApp] once, preferring env-defined options
  /// when present and falling back to native platform config otherwise.
  static Future<void> initializeFirebase() async {
    if (Firebase.apps.isNotEmpty) {
      return;
    }
    final options = currentPlatformOptions();
    if (options != null) {
      await Firebase.initializeApp(options: options);
    } else {
      await Firebase.initializeApp();
    }
  }

  /// Resolves [FirebaseOptions] for the current platform from compile-time
  /// environment defines, or returns `null` if required fields are absent.
  static FirebaseOptions? currentPlatformOptions() {
    return resolveOptions(
      isWeb: kIsWeb,
      platform: defaultTargetPlatform,
      projectId: _projectId,
      messagingSenderId: _messagingSenderId,
      storageBucket: _storageBucket,
      authDomain: _authDomain,
      sharedApiKey: _sharedApiKey,
      sharedAppId: _sharedAppId,
      androidApiKey: _androidApiKey,
      androidAppId: _androidAppId,
      iosApiKey: _iosApiKey,
      iosAppId: _iosAppId,
      iosBundleId: _iosBundleId,
      webApiKey: _webApiKey,
      webAppId: _webAppId,
    );
  }

  /// Resolves [FirebaseOptions] from explicit environment string values.
  @visibleForTesting
  static FirebaseOptions? resolveOptions({
    required bool isWeb,
    required TargetPlatform platform,
    required String projectId,
    required String messagingSenderId,
    String storageBucket = '',
    String authDomain = '',
    String sharedApiKey = '',
    String sharedAppId = '',
    String androidApiKey = '',
    String androidAppId = '',
    String iosApiKey = '',
    String iosAppId = '',
    String iosBundleId = '',
    String webApiKey = '',
    String webAppId = '',
  }) {
    final trimmedProjectId = projectId.trim();
    final trimmedSenderId = messagingSenderId.trim();
    if (trimmedProjectId.isEmpty || trimmedSenderId.isEmpty) {
      return null;
    }

    final (platformApiKey, platformAppId) = isWeb
        ? (webApiKey, webAppId)
        : switch (platform) {
            TargetPlatform.android => (androidApiKey, androidAppId),
            TargetPlatform.iOS || TargetPlatform.macOS => (iosApiKey, iosAppId),
            _ => ('', ''),
          };

    final apiKey = _firstNonEmpty(platformApiKey, sharedApiKey);
    final appId = _firstNonEmpty(platformAppId, sharedAppId);
    if (apiKey == null || appId == null) {
      return null;
    }

    return FirebaseOptions(
      apiKey: apiKey,
      appId: appId,
      messagingSenderId: trimmedSenderId,
      projectId: trimmedProjectId,
      storageBucket: _nullIfEmpty(storageBucket),
      authDomain: isWeb ? _nullIfEmpty(authDomain) : null,
      iosBundleId: !isWeb && platform == TargetPlatform.iOS
          ? _nullIfEmpty(iosBundleId)
          : null,
    );
  }

  static String? _firstNonEmpty(String primary, String fallback) {
    return _nullIfEmpty(primary) ?? _nullIfEmpty(fallback);
  }

  static String? _nullIfEmpty(String value) {
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }
}
