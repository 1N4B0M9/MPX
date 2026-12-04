import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mpx/models/color_bookmark.dart';
import 'package:mpx/repositories/bookmark_repository.dart';
import 'package:mpx/viewmodels/catalog_view_model.dart';

class _FakeBookmarkRepository implements BookmarkRepository {
  final List<StreamController<List<ColorBookmark>>> controllers = [];
  int watchAllCalls = 0;
  int activeSubscriptions = 0;

  StreamController<List<ColorBookmark>> get latestController =>
      controllers.last;

  @override
  Stream<List<ColorBookmark>> watchAll() {
    watchAllCalls++;
    late StreamController<List<ColorBookmark>> controller;
    controller = StreamController<List<ColorBookmark>>(
      onListen: () => activeSubscriptions++,
      onCancel: () => activeSubscriptions--,
    );
    controllers.add(controller);
    return controller.stream;
  }

  @override
  Future<void> save(ColorBookmark bookmark) async {}

  Future<void> dispose() async {
    for (final controller in controllers) {
      await controller.close();
    }
  }
}

void main() {
  group('CatalogViewModel', () {
    test('transitions loading -> ready empty, updates snapshots, and preserves earlier snapshots', () async {
      final repository = _FakeBookmarkRepository();
      final viewModel = CatalogViewModel(repository: repository);
      addTearDown(() async {
        viewModel.dispose();
        await repository.dispose();
      });

      expect(viewModel.state, isA<CatalogLoading>());
      expect(repository.watchAllCalls, 1);
      expect(repository.activeSubscriptions, 1);

      final notifications = <CatalogState>[];
      viewModel.addListener(() => notifications.add(viewModel.state));

      repository.latestController.add(const []);
      await Future<void>.delayed(Duration.zero);

      expect(viewModel.state, isA<CatalogReady>());
      final emptyReady = viewModel.state as CatalogReady;
      expect(emptyReady.bookmarks, isEmpty);
      expect(emptyReady.findByColorId(224), isNull);

      final sourceList = <ColorBookmark>[
        const ColorBookmark(colorId: 224, title: 'Crimson', note: 'Accent'),
      ];
      repository.latestController.add(sourceList);
      await Future<void>.delayed(Duration.zero);

      final firstSnapshot = viewModel.state as CatalogReady;
      expect(firstSnapshot.findByColorId(224)?.title, 'Crimson');

      sourceList[0] = const ColorBookmark(
        colorId: 224,
        title: 'Scarlet',
        note: 'Updated',
      );
      repository.latestController.add(sourceList);
      await Future<void>.delayed(Duration.zero);

      final secondSnapshot = viewModel.state as CatalogReady;
      expect(secondSnapshot.findByColorId(224)?.title, 'Scarlet');
      expect(firstSnapshot.findByColorId(224)?.title, 'Crimson');
      expect(notifications, hasLength(3));
    });

    test(
      'recovers error -> retry -> ready with only one active subscription',
      () async {
        final repository = _FakeBookmarkRepository();
        final viewModel = CatalogViewModel(repository: repository);
        addTearDown(() async {
          viewModel.dispose();
          await repository.dispose();
        });

        repository.latestController.addError(Exception('Network error'));
        await Future<void>.delayed(Duration.zero);

        expect(viewModel.state, isA<CatalogError>());
        expect((viewModel.state as CatalogError).message, isNotEmpty);

        final firstRetry = viewModel.retry();
        final secondRetry = viewModel.retry();
        expect(viewModel.state, isA<CatalogLoading>());

        await Future.wait([firstRetry, secondRetry]);

        expect(repository.watchAllCalls, 2);
        expect(repository.activeSubscriptions, 1);
        expect(repository.controllers[0].hasListener, isFalse);
        expect(repository.controllers[1].hasListener, isTrue);

        repository.latestController.add(const [
          ColorBookmark(colorId: 12, title: 'Navy'),
        ]);
        await Future<void>.delayed(Duration.zero);

        expect(viewModel.state, isA<CatalogReady>());
        final ready = viewModel.state as CatalogReady;
        expect(ready.findByColorId(12)?.title, 'Navy');
      },
    );

    test(
      'disposal cancels active subscription and ignores late emissions',
      () async {
        final repository = _FakeBookmarkRepository();
        final viewModel = CatalogViewModel(repository: repository);
        addTearDown(repository.dispose);

        var notifiedAfterDispose = false;
        viewModel.addListener(() => notifiedAfterDispose = true);

        expect(repository.activeSubscriptions, 1);
        expect(repository.latestController.hasListener, isTrue);

        viewModel.dispose();
        await Future<void>.delayed(Duration.zero);

        expect(repository.activeSubscriptions, 0);
        expect(repository.latestController.hasListener, isFalse);

        repository.latestController.add(const [ColorBookmark(colorId: 1)]);
        await Future<void>.delayed(Duration.zero);
        expect(notifiedAfterDispose, isFalse);
      },
    );
  });
}
