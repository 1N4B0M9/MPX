import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx/models/color_bookmark.dart';
import 'package:mpx/repositories/bookmark_repository.dart';
import 'package:mpx/services/camera_color_sampler.dart';
import 'package:mpx/services/color_matcher.dart';
import 'package:mpx/services/color_palette.dart';
import 'package:mpx/theme/app_theme.dart';
import 'package:mpx/viewmodels/catalog_view_model.dart';
import 'package:mpx/viewmodels/scan_view_model.dart';
import 'package:mpx/views/bookmark_screen.dart';
import 'package:mpx/views/my_colors_sheet.dart';
import 'package:mpx/views/scan_screen.dart';
import 'package:provider/provider.dart';

class _FakeCameraSession extends CameraSession {
  _FakeCameraSession({
    CameraSessionState initialState = const CameraSessionState.ready(),
  }) : _sessionState = initialState;

  CameraSessionState _sessionState;
  int initializeCalls = 0;
  int sampleCalls = 0;
  final List<AppLifecycleState> lifecycleEvents = [];
  Future<({int red, int green, int blue})> Function()? onSample;

  @override
  CameraSessionState get sessionState => _sessionState;

  void setSessionState(CameraSessionState nextState) {
    _sessionState = nextState;
    notifyListeners();
  }

  @override
  Future<void> initialize() async {
    initializeCalls++;
  }

  @override
  Future<void> handleLifecycleChange(AppLifecycleState state) async {
    lifecycleEvents.add(state);
  }

  @override
  Widget buildPreview({Widget? overlay}) {
    return AspectRatio(
      aspectRatio: 3 / 4,
      child: Stack(
        fit: StackFit.expand,
        children: [
          const ColoredBox(
            key: Key('fake-camera-preview'),
            color: Colors.black,
          ),
          ?overlay,
        ],
      ),
    );
  }

  @override
  Future<({int red, int green, int blue})> sampleCenter() {
    sampleCalls++;
    final handler = onSample;
    if (handler == null) {
      throw StateError('No sample handler configured');
    }
    return handler();
  }
}

class _FakeBookmarkRepository implements BookmarkRepository {
  final Map<int, ColorBookmark> _store = {};
  final List<StreamController<List<ColorBookmark>>> _controllers = [];
  bool _hasEmitted = false;
  Future<void> Function(ColorBookmark bookmark)? onSave;

  List<ColorBookmark> get _sortedBookmarks =>
      _store.values.toList(growable: false)
        ..sort((a, b) => a.colorId.compareTo(b.colorId));

  void emitBookmarks(List<ColorBookmark> bookmarks) {
    _hasEmitted = true;
    _store
      ..clear()
      ..addEntries(bookmarks.map((b) => MapEntry(b.colorId, b)));
    for (final controller in _controllers) {
      if (!controller.isClosed) {
        controller.add(_sortedBookmarks);
      }
    }
  }

  void emitError(Object error) {
    for (final controller in _controllers) {
      if (!controller.isClosed) {
        controller.addError(error);
      }
    }
  }

  @override
  Stream<List<ColorBookmark>> watchAll() {
    late StreamController<List<ColorBookmark>> controller;
    controller = StreamController<List<ColorBookmark>>(
      onListen: () {
        if (_hasEmitted && !controller.isClosed) {
          controller.add(_sortedBookmarks);
        }
      },
    );
    _controllers.add(controller);
    return controller.stream;
  }

  @override
  Future<void> save(ColorBookmark bookmark) async {
    final handler = onSave;
    if (handler != null) {
      await handler(bookmark);
    }
    _hasEmitted = true;
    _store[bookmark.colorId] = bookmark;
    for (final controller in _controllers) {
      if (!controller.isClosed) {
        controller.add(_sortedBookmarks);
      }
    }
  }

  Future<void> dispose() async {
    for (final controller in _controllers) {
      await controller.close();
    }
  }
}

Widget _buildTestApp(
  _FakeCameraSession cameraSession,
  _FakeBookmarkRepository repository, {
  Widget? home,
  double textScale = 1.0,
  EdgeInsets viewInsets = EdgeInsets.zero,
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<CameraSession>.value(value: cameraSession),
      ChangeNotifierProvider<ScanViewModel>(
        create: (_) => ScanViewModel(
          sampler: cameraSession,
          matcher: const ColorMatcher(),
        ),
      ),
      Provider<BookmarkRepository>.value(value: repository),
      ChangeNotifierProvider<CatalogViewModel>(
        create: (_) => CatalogViewModel(repository: repository),
      ),
    ],
    child: MaterialApp(
      theme: AppTheme.light(),
      builder: (context, child) {
        final media = MediaQuery.of(context);
        return MediaQuery(
          data: media.copyWith(
            textScaler: TextScaler.linear(textScale),
            viewInsets: viewInsets,
          ),
          child: child!,
        );
      },
      home: home ?? const ScanScreen(),
    ),
  );
}

double _contrastRatio(Color foreground, Color background) {
  double linearize(double channel) => channel <= 0.03928
      ? channel / 12.92
      : math.pow((channel + 0.055) / 1.055, 2.4).toDouble();

  double luminance(Color c) =>
      0.2126 * linearize(c.r) +
      0.7152 * linearize(c.g) +
      0.0722 * linearize(c.b);

  final l1 = luminance(foreground);
  final l2 = luminance(background);
  final lighter = math.max(l1, l2);
  final darker = math.min(l1, l2);
  return (lighter + 0.05) / (darker + 0.05);
}

void main() {
  group('ScanScreen and BookmarkScreen flow', () {
    testWidgets(
      'ready camera shows preview, centered target, and enabled Scan button',
      (tester) async {
        final session = _FakeCameraSession();
        final repository = _FakeBookmarkRepository();
        addTearDown(repository.dispose);

        await tester.pumpWidget(_buildTestApp(session, repository));

        expect(find.byKey(const Key('fake-camera-preview')), findsOneWidget);
        expect(find.byKey(const Key('scan-target-reticle')), findsOneWidget);

        final previewRect = tester.getRect(
          find.byKey(const Key('fake-camera-preview')),
        );
        final targetRect = tester.getRect(
          find.byKey(const Key('scan-target-reticle')),
        );
        expect(targetRect.center.dx, closeTo(previewRect.center.dx, 0.01));
        expect(targetRect.center.dy, closeTo(previewRect.center.dy, 0.01));

        final button = tester.widget<FilledButton>(
          find.widgetWithText(FilledButton, 'Scan'),
        );
        expect(button.onPressed, isNotNull);
        expect(find.byType(CircularProgressIndicator), findsNothing);
      },
    );

    testWidgets('pending scan shows progress and disables the button', (
      tester,
    ) async {
      final completer = Completer<({int red, int green, int blue})>();
      final session = _FakeCameraSession()..onSample = () => completer.future;
      final repository = _FakeBookmarkRepository();
      addTearDown(repository.dispose);

      await tester.pumpWidget(_buildTestApp(session, repository));
      await tester.tap(find.widgetWithText(FilledButton, 'Scan'));
      await tester.pump();

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      final button = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Scan'),
      );
      expect(button.onPressed, isNull);

      completer.complete((red: 0, green: 0, blue: 0));
      await tester.pump();
    });

    testWidgets(
      'completing a scan with (248, 9, 7) opens BookmarkScreen showing 224 and #FF0000 and rebuilds do not reopen',
      (tester) async {
        final session = _FakeCameraSession()
          ..onSample = () async => (red: 248, green: 9, blue: 7);
        final repository = _FakeBookmarkRepository();
        addTearDown(repository.dispose);

        await tester.pumpWidget(_buildTestApp(session, repository));
        repository.emitBookmarks(const []);
        await tester.pump();

        await tester.tap(find.widgetWithText(FilledButton, 'Scan'));
        await tester.pumpAndSettle();

        expect(find.byType(BookmarkScreen), findsOneWidget);
        expect(find.textContaining('224'), findsOneWidget);
        expect(find.text('#FF0000'), findsOneWidget);

        await tester.pageBack();
        await tester.pumpAndSettle();

        expect(find.byType(BookmarkScreen), findsNothing);
        expect(find.byType(ScanScreen), findsOneWidget);

        // Rebuilding ScanScreen while the previous ScanMatched stays in state
        // must not reopen BookmarkScreen.
        session.setSessionState(const CameraSessionState.ready());
        await tester.pumpAndSettle();
        expect(find.byType(BookmarkScreen), findsNothing);
      },
    );

    testWidgets(
      'initializing camera shows loading state and disables Scan until ready',
      (tester) async {
        final session = _FakeCameraSession(
          initialState: const CameraSessionState.initializing(),
        );
        final repository = _FakeBookmarkRepository();
        addTearDown(repository.dispose);

        await tester.pumpWidget(_buildTestApp(session, repository));

        expect(find.text('Initializing camera...'), findsOneWidget);
        expect(find.byType(CircularProgressIndicator), findsOneWidget);
        expect(
          tester
              .widget<FilledButton>(find.widgetWithText(FilledButton, 'Scan'))
              .onPressed,
          isNull,
        );

        session.setSessionState(const CameraSessionState.ready());
        await tester.pump();

        expect(find.byKey(const Key('fake-camera-preview')), findsOneWidget);
        expect(
          tester
              .widget<FilledButton>(find.widgetWithText(FilledButton, 'Scan'))
              .onPressed,
          isNotNull,
        );
      },
    );

    testWidgets(
      'permission denied shows message, disables Scan, and offers recovery',
      (tester) async {
        final session = _FakeCameraSession(
          initialState: const CameraSessionState.permissionDenied(
            'Camera permission is required.',
          ),
        );
        final repository = _FakeBookmarkRepository();
        addTearDown(repository.dispose);

        await tester.pumpWidget(_buildTestApp(session, repository));

        expect(find.text('Camera permission is required.'), findsOneWidget);
        expect(
          tester
              .widget<FilledButton>(find.widgetWithText(FilledButton, 'Scan'))
              .onPressed,
          isNull,
        );

        await tester.tap(find.widgetWithText(OutlinedButton, 'Retry Camera'));
        await tester.pump();

        expect(session.initializeCalls, 1);
      },
    );

    testWidgets('forwards inactive and resumed lifecycle states to session', (
      tester,
    ) async {
      final session = _FakeCameraSession();
      final repository = _FakeBookmarkRepository();
      addTearDown(repository.dispose);

      await tester.pumpWidget(_buildTestApp(session, repository));

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();

      expect(session.lifecycleEvents, [
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]);
    });

    testWidgets(
      'full loop: scan 224 on empty catalog, save note, stay on scanner, rescan 224 to read note with Edit',
      (tester) async {
        final session = _FakeCameraSession()
          ..onSample = () async => (red: 248, green: 9, blue: 7);
        final repository = _FakeBookmarkRepository();
        addTearDown(repository.dispose);

        await tester.pumpWidget(_buildTestApp(session, repository));
        repository.emitBookmarks(const []);
        await tester.pump();

        // First scan: swatch 224 is new, so editor opens immediately.
        await tester.tap(find.widgetWithText(FilledButton, 'Scan'));
        await tester.pumpAndSettle();

        expect(find.byType(BookmarkScreen), findsOneWidget);
        expect(find.byKey(const Key('bookmark-note-field')), findsOneWidget);

        await tester.enterText(
          find.byKey(const Key('bookmark-note-field')),
          'Living room accent',
        );
        await tester.tap(find.widgetWithText(FilledButton, 'Save'));
        await tester.pumpAndSettle();

        // Returns to scanner and remains there ready for another scan.
        expect(find.byType(BookmarkScreen), findsNothing);
        expect(find.byType(ScanScreen), findsOneWidget);
        expect(
          tester
              .widget<FilledButton>(find.widgetWithText(FilledButton, 'Scan'))
              .onPressed,
          isNotNull,
        );

        // Second scan of 224 shows saved note immediately with Edit and no link.
        await tester.tap(find.widgetWithText(FilledButton, 'Scan'));
        await tester.pumpAndSettle();

        expect(find.byType(BookmarkScreen), findsOneWidget);
        expect(find.text('Living room accent'), findsOneWidget);
        expect(find.widgetWithText(FilledButton, 'Edit'), findsOneWidget);
        expect(find.text('Open link'), findsNothing);
      },
    );

    testWidgets('shows catalog loading and error with Retry before lookup', (
      tester,
    ) async {
      final session = _FakeCameraSession()
        ..onSample = () async => (red: 248, green: 9, blue: 7);
      final repository = _FakeBookmarkRepository();
      addTearDown(repository.dispose);

      await tester.pumpWidget(_buildTestApp(session, repository));
      await tester.tap(find.widgetWithText(FilledButton, 'Scan'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(find.byType(BookmarkScreen), findsOneWidget);
      expect(find.text('Loading bookmark...'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      repository.emitError(Exception('Network offline'));
      await tester.pump();

      expect(
        find.text('Unable to load bookmarks. Please try again.'),
        findsOneWidget,
      );
      expect(find.widgetWithText(OutlinedButton, 'Retry'), findsOneWidget);

      await tester.tap(find.widgetWithText(OutlinedButton, 'Retry'));
      await tester.pump();
      expect(find.text('Loading bookmark...'), findsOneWidget);

      repository.emitBookmarks(const [
        ColorBookmark(colorId: 224, note: 'Loaded after retry'),
      ]);
      await tester.pumpAndSettle();

      expect(find.text('Loaded after retry'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Edit'), findsOneWidget);
    });

    testWidgets(
      'preserves in-progress edit across unrelated catalog update, pending write, and save failure',
      (tester) async {
        final saveCompleter = Completer<void>();
        var failNextSave = true;
        final session = _FakeCameraSession()
          ..onSample = () async => (red: 248, green: 9, blue: 7);
        final repository = _FakeBookmarkRepository()
          ..onSave = (_) async {
            await saveCompleter.future;
            if (failNextSave) {
              throw Exception('Write failed');
            }
          };
        addTearDown(repository.dispose);

        await tester.pumpWidget(_buildTestApp(session, repository));
        repository.emitBookmarks(const []);
        await tester.pump();

        await tester.tap(find.widgetWithText(FilledButton, 'Scan'));
        await tester.pumpAndSettle();

        // Empty save displays validation message without leaving the editor.
        await tester.tap(find.widgetWithText(FilledButton, 'Save'));
        await tester.pump();
        expect(find.text('Enter a note or a web link.'), findsOneWidget);

        await tester.enterText(
          find.byKey(const Key('bookmark-note-field')),
          'In-progress note',
        );

        // Unrelated catalog update must not reset typed text or mode.
        repository.emitBookmarks(const [
          ColorBookmark(colorId: 5, title: 'Ocean', note: 'Other color'),
        ]);
        await tester.pump();

        expect(
          tester
              .widget<TextField>(find.byKey(const Key('bookmark-note-field')))
              .controller
              ?.text,
          'In-progress note',
        );

        // Pending save disables form fields and Save button.
        await tester.tap(find.widgetWithText(FilledButton, 'Save'));
        await tester.pump();

        expect(
          tester
              .widget<TextField>(find.byKey(const Key('bookmark-note-field')))
              .enabled,
          isFalse,
        );
        expect(
          tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
          isNull,
        );

        // Failed save keeps typed text and re-enables editing for retry.
        saveCompleter.complete();
        await tester.pump();

        expect(
          find.text('Unable to save bookmark. Please try again.'),
          findsOneWidget,
        );
        expect(
          tester
              .widget<TextField>(find.byKey(const Key('bookmark-note-field')))
              .controller
              ?.text,
          'In-progress note',
        );
        expect(
          tester
              .widget<TextField>(find.byKey(const Key('bookmark-note-field')))
              .enabled,
          isTrue,
        );

        failNextSave = false;
        repository.onSave = null;
        await tester.tap(find.widgetWithText(FilledButton, 'Save'));
        await tester.pumpAndSettle();

        expect(find.byType(BookmarkScreen), findsNothing);
      },
    );

    testWidgets(
      'saved bookmark with URL invokes url_launcher and shows feedback if launch fails',
      (tester) async {
        final session = _FakeCameraSession();
        final repository = _FakeBookmarkRepository();
        addTearDown(repository.dispose);

        final launchedUris = <Uri>[];
        var shouldLaunch = true;

        await tester.pumpWidget(
          _buildTestApp(
            session,
            repository,
            home: BookmarkScreen(
              color: ColorPalette.colors[224],
              launchUri: (uri) async {
                launchedUris.add(uri);
                return shouldLaunch;
              },
            ),
          ),
        );
        repository.emitBookmarks(const [
          ColorBookmark(
            colorId: 224,
            title: 'Crimson',
            url: 'https://example.com/crimson',
          ),
        ]);
        await tester.pump();

        expect(find.text('Open link'), findsOneWidget);
        await tester.tap(find.widgetWithText(OutlinedButton, 'Open link'));
        await tester.pump();

        expect(launchedUris, [Uri.parse('https://example.com/crimson')]);
        expect(find.text('Could not open link.'), findsNothing);

        shouldLaunch = false;
        await tester.tap(find.widgetWithText(OutlinedButton, 'Open link'));
        await tester.pump();

        expect(find.text('Could not open link.'), findsOneWidget);
      },
    );

    testWidgets(
      'drag expands My colors sheet, tapping header collapses it, and Scan stays usable when collapsed',
      (tester) async {
        final session = _FakeCameraSession()
          ..onSample = () async => (red: 248, green: 9, blue: 7);
        final repository = _FakeBookmarkRepository();
        addTearDown(repository.dispose);

        await tester.pumpWidget(_buildTestApp(session, repository));
        repository.emitBookmarks(const []);
        await tester.pump();

        expect(find.byKey(const Key('my-colors-drag-handle')), findsOneWidget);
        expect(find.text('My colors (0)'), findsOneWidget);
        expect(
          find.text('Scan a color to save your first bookmark'),
          findsNothing,
        );

        final collapsedRect = tester.getRect(
          find.byKey(const Key('my-colors-sheet-surface')),
        );
        final scanButtonRect = tester.getRect(
          find.widgetWithText(FilledButton, 'Scan'),
        );
        expect(scanButtonRect.bottom, lessThanOrEqualTo(collapsedRect.top));

        // Upward drag expands the sheet and shows the empty-state prompt.
        await tester.drag(
          find.byKey(const Key('my-colors-header')),
          const Offset(0, -320),
        );
        await tester.pumpAndSettle();

        final expandedRect = tester.getRect(
          find.byKey(const Key('my-colors-sheet-surface')),
        );
        expect(expandedRect.height, greaterThan(collapsedRect.height + 150));
        expect(
          find.text('Scan a color to save your first bookmark'),
          findsOneWidget,
        );

        // Tapping the header animates back to collapsed.
        await tester.tap(find.byKey(const Key('my-colors-header')));
        await tester.pumpAndSettle();

        final recollapsedRect = tester.getRect(
          find.byKey(const Key('my-colors-sheet-surface')),
        );
        expect(recollapsedRect.height, closeTo(collapsedRect.height, 1.0));
        expect(
          find.text('Scan a color to save your first bookmark'),
          findsNothing,
        );

        // Scan remains usable while collapsed.
        await tester.tap(find.widgetWithText(FilledButton, 'Scan'));
        await tester.pumpAndSettle();
        expect(find.byType(BookmarkScreen), findsOneWidget);
      },
    );

    testWidgets(
      'catalog emission updates count and tiles, and tapping a saved tile opens note without scanning even when permission denied',
      (tester) async {
        final session = _FakeCameraSession(
          initialState: const CameraSessionState.permissionDenied(
            'Camera permission is required.',
          ),
        );
        final repository = _FakeBookmarkRepository();
        addTearDown(repository.dispose);

        await tester.pumpWidget(_buildTestApp(session, repository));
        repository.emitBookmarks(const []);
        await tester.pump();
        expect(find.text('My colors (0)'), findsOneWidget);

        repository.emitBookmarks(const [
          ColorBookmark(colorId: 3, note: 'Pure blue note'),
          ColorBookmark(
            colorId: 224,
            title: 'Crimson',
            note: 'Accent wall note',
          ),
        ]);
        await tester.pumpAndSettle();

        expect(find.text('My colors (2)'), findsOneWidget);

        // Expand sheet by tapping header.
        await tester.tap(find.byKey(const Key('my-colors-header')));
        await tester.pumpAndSettle();

        expect(find.text('Crimson'), findsOneWidget);
        expect(find.text('Color 3'), findsOneWidget);

        await tester.tap(find.text('Crimson'));
        await tester.pumpAndSettle();

        expect(find.byType(BookmarkScreen), findsOneWidget);
        expect(find.text('Accent wall note'), findsOneWidget);
        expect(find.widgetWithText(FilledButton, 'Edit'), findsOneWidget);
        expect(session.sampleCalls, 0);

        // Returning keeps the sheet at its previous expanded position.
        await tester.pageBack();
        await tester.pumpAndSettle();
        expect(find.text('Crimson'), findsOneWidget);
      },
    );

    testWidgets(
      'expanded sheet renders catalog loading, error with Retry, and scrolls long catalogs',
      (tester) async {
        final session = _FakeCameraSession();
        final repository = _FakeBookmarkRepository();
        addTearDown(repository.dispose);

        await tester.pumpWidget(_buildTestApp(session, repository));

        // Tap header to expand while catalog is still loading.
        await tester.tap(find.byKey(const Key('my-colors-header')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));

        expect(find.byType(CircularProgressIndicator), findsOneWidget);

        repository.emitError(Exception('Catalog offline'));
        await tester.pump();

        expect(
          find.text('Unable to load bookmarks. Please try again.'),
          findsOneWidget,
        );
        await tester.tap(find.widgetWithText(OutlinedButton, 'Retry'));
        await tester.pump();

        final manyBookmarks = List<ColorBookmark>.generate(
          20,
          (i) => ColorBookmark(colorId: i, title: 'Swatch $i', note: 'Note $i'),
        );
        repository.emitBookmarks(manyBookmarks);
        await tester.pumpAndSettle();

        expect(find.text('My colors (20)'), findsOneWidget);
        expect(find.text('Swatch 0'), findsOneWidget);

        await tester.scrollUntilVisible(
          find.text('Swatch 19'),
          200,
          scrollable: find.descendant(
            of: find.byKey(const Key('my-colors-sheet')),
            matching: find.byType(Scrollable),
          ),
        );
        expect(find.text('Swatch 19'), findsOneWidget);
      },
    );

    test('AppTheme meets >= 4.5:1 contrast for text, errors, and actions', () {
      final scheme = AppTheme.light().colorScheme;
      expect(
        _contrastRatio(scheme.onSurface, scheme.surface),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrastRatio(scheme.onSurfaceVariant, scheme.surface),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrastRatio(scheme.onSurfaceVariant, scheme.surfaceContainerLow),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrastRatio(scheme.onPrimary, scheme.primary),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrastRatio(scheme.primary, scheme.surface),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrastRatio(scheme.error, scheme.surface),
        greaterThanOrEqualTo(4.5),
      );
      expect(
        _contrastRatio(scheme.error, scheme.surfaceContainerLow),
        greaterThanOrEqualTo(4.5),
      );
    });

    testWidgets(
      'narrow 320px width at 200% text scale grows sheet header and keeps Scan reachable',
      (tester) async {
        tester.view.physicalSize = const Size(320, 568);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final session = _FakeCameraSession()
          ..onSample = () async => (red: 248, green: 9, blue: 7);
        final repository = _FakeBookmarkRepository();
        addTearDown(repository.dispose);

        await tester.pumpWidget(
          _buildTestApp(session, repository, textScale: 2.0),
        );
        repository.emitBookmarks(const [
          ColorBookmark(colorId: 224, title: 'Crimson', note: 'Accent'),
          ColorBookmark(colorId: 255, note: 'White wall'),
        ]);
        await tester.pumpAndSettle();

        final sheetSurfaceRect = tester.getRect(
          find.byKey(const Key('my-colors-sheet-surface')),
        );
        expect(
          sheetSurfaceRect.height,
          greaterThan(MyColorsSheet.minCollapsedHeight),
        );
        expect(find.text('My colors (2)'), findsOneWidget);

        final scanButtonRect = tester.getRect(
          find.widgetWithText(FilledButton, 'Scan'),
        );
        expect(scanButtonRect.bottom, lessThanOrEqualTo(sheetSurfaceRect.top));

        // Expand sheet at 200% text scale and verify tile text + IDs render cleanly.
        await tester.tap(find.byKey(const Key('my-colors-header')));
        await tester.pumpAndSettle();
        expect(find.text('Crimson'), findsOneWidget);
        expect(find.text('ID 224 • #FF0000'), findsOneWidget);
        expect(find.text('Color 255'), findsOneWidget);
        expect(find.text('ID 255 • #FFFFFF'), findsOneWidget);

        // Collapse again and verify Scan is reachable and opens BookmarkScreen.
        await tester.tap(find.byKey(const Key('my-colors-header')));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FilledButton, 'Scan'));
        await tester.pumpAndSettle();
        expect(find.byType(BookmarkScreen), findsOneWidget);
      },
    );

    testWidgets(
      'narrow 320px bookmark editor at 200% text scale scrolls to Save with keyboard open',
      (tester) async {
        tester.view.physicalSize = const Size(320, 568);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final session = _FakeCameraSession();
        final repository = _FakeBookmarkRepository();
        addTearDown(repository.dispose);

        await tester.pumpWidget(
          _buildTestApp(
            session,
            repository,
            textScale: 2.0,
            viewInsets: const EdgeInsets.only(bottom: 240),
            home: BookmarkScreen(color: ColorPalette.colors[224]),
          ),
        );
        repository.emitBookmarks(const []);
        await tester.pumpAndSettle();

        expect(find.text('ID 224'), findsOneWidget);
        expect(find.text('#FF0000'), findsOneWidget);

        await tester.enterText(
          find.byKey(const Key('bookmark-note-field')),
          'Saved with keyboard open',
        );
        await tester.ensureVisible(find.widgetWithText(FilledButton, 'Save'));
        await tester.pumpAndSettle();

        await tester.tap(find.widgetWithText(FilledButton, 'Save'));
        await tester.pumpAndSettle();

        expect(repository._store[224]?.note, 'Saved with keyboard open');
      },
    );
  });
}
