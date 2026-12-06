import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'repositories/bookmark_repository.dart';
import 'repositories/firestore_bookmark_repository.dart';
import 'services/camera_color_sampler.dart';
import 'services/color_matcher.dart';
import 'theme/app_theme.dart';
import 'viewmodels/catalog_view_model.dart';
import 'viewmodels/scan_view_model.dart';
import 'views/scan_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await _tryInitializeFirebase();
  runApp(const MyApp());
}

Future<void> _tryInitializeFirebase() async {
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp();
    }
  } catch (_) {
    // Initialization errors are surfaced lazily by FirestoreBookmarkRepository
    // so CatalogViewModel can expose an error state and retry.
  }
}

/// Root application widget wiring camera scanning and Firebase bookmark
/// persistence to [ScanScreen].
class MyApp extends StatelessWidget {
  /// Creates [MyApp].
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<CameraSession>(
          create: (_) {
            final session = CameraColorSampler();
            unawaited(session.initialize());
            return session;
          },
        ),
        ChangeNotifierProvider<ScanViewModel>(
          create: (context) => ScanViewModel(
            sampler: context.read<CameraSession>(),
            matcher: const ColorMatcher(),
          ),
        ),
        Provider<BookmarkRepository>(
          create: (_) => FirestoreBookmarkRepository(),
        ),
        ChangeNotifierProvider<CatalogViewModel>(
          create: (context) =>
              CatalogViewModel(repository: context.read<BookmarkRepository>()),
        ),
      ],
      child: MaterialApp(
        title: 'Color Scan',
        theme: AppTheme.light(),
        home: const ScanScreen(),
      ),
    );
  }
}
