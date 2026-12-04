import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mpx/models/color_bookmark.dart';
import 'package:mpx/repositories/bookmark_repository.dart';
import 'package:mpx/viewmodels/bookmark_view_model.dart';

class _FakeBookmarkRepository implements BookmarkRepository {
  final List<ColorBookmark> savedBookmarks = [];
  int saveCalls = 0;
  Future<void> Function(ColorBookmark bookmark)? onSave;

  @override
  Stream<List<ColorBookmark>> watchAll() => const Stream.empty();

  @override
  Future<void> save(ColorBookmark bookmark) async {
    saveCalls++;
    final handler = onSave;
    if (handler != null) {
      await handler(bookmark);
    }
    savedBookmarks.add(bookmark);
  }
}

void main() {
  group('BookmarkViewModel', () {
    test('saves a valid note-only bookmark with trimmed fields', () async {
      final repository = _FakeBookmarkRepository();
      final viewModel = BookmarkViewModel(repository: repository, colorId: 224);
      addTearDown(viewModel.dispose);

      viewModel.updateNote('  Living room accent  ');
      await viewModel.save();

      expect(viewModel.state.isSaved, isTrue);
      expect(viewModel.state.noteError, isNull);
      expect(viewModel.state.urlError, isNull);
      expect(repository.saveCalls, 1);

      final saved = repository.savedBookmarks.single;
      expect(saved.colorId, 224);
      expect(saved.title, '');
      expect(saved.note, 'Living room accent');
      expect(saved.url, '');
    });

    test('saves a valid link-only bookmark with trimmed URL', () async {
      final repository = _FakeBookmarkRepository();
      final viewModel = BookmarkViewModel(repository: repository, colorId: 42);
      addTearDown(viewModel.dispose);

      viewModel.updateUrl('  https://example.com/colors/42  ');
      await viewModel.save();

      expect(viewModel.state.isSaved, isTrue);
      expect(repository.saveCalls, 1);

      final saved = repository.savedBookmarks.single;
      expect(saved.colorId, 42);
      expect(saved.note, '');
      expect(saved.url, 'https://example.com/colors/42');
    });

    test('rejects title-only bookmark without writing to repository', () async {
      final repository = _FakeBookmarkRepository();
      final viewModel = BookmarkViewModel(repository: repository, colorId: 10);
      addTearDown(viewModel.dispose);

      viewModel.updateTitle('Accent');
      viewModel.updateNote('   ');
      viewModel.updateUrl('   ');
      await viewModel.save();

      expect(repository.saveCalls, 0);
      expect(viewModel.state.isSaved, isFalse);
      expect(viewModel.state.noteError, isNotNull);
    });

    test('rejects invalid links without writing to repository', () async {
      final repository = _FakeBookmarkRepository();
      final viewModel = BookmarkViewModel(repository: repository, colorId: 10);
      addTearDown(viewModel.dispose);

      for (final invalidUrl in [
        'example.com',
        'ftp://example.com',
        'https://',
      ]) {
        viewModel.updateUrl(invalidUrl);
        await viewModel.save();

        expect(repository.saveCalls, 0);
        expect(viewModel.state.isSaved, isFalse);
        expect(viewModel.state.urlError, isNotNull);
      }
    });

    test(
      'edits an existing bookmark while retaining its fixed colorId',
      () async {
        final repository = _FakeBookmarkRepository();
        final viewModel = BookmarkViewModel(
          repository: repository,
          colorId: 224,
          initialBookmark: const ColorBookmark(
            colorId: 224,
            title: 'Old Title',
            note: 'Old note',
            url: 'https://example.com/old',
          ),
        );
        addTearDown(viewModel.dispose);

        expect(viewModel.state.colorId, 224);
        expect(viewModel.state.title, 'Old Title');
        expect(viewModel.state.note, 'Old note');
        expect(viewModel.state.url, 'https://example.com/old');

        viewModel.updateTitle('Crimson');
        viewModel.updateNote('Updated wall coat');
        await viewModel.save();

        expect(viewModel.state.isSaved, isTrue);
        final saved = repository.savedBookmarks.single;
        expect(saved.colorId, 224);
        expect(saved.title, 'Crimson');
        expect(saved.note, 'Updated wall coat');
        expect(saved.url, 'https://example.com/old');
      },
    );

    test('ignores duplicate save calls while a write is pending', () async {
      final completer = Completer<void>();
      final repository = _FakeBookmarkRepository()
        ..onSave = (_) => completer.future;
      final viewModel = BookmarkViewModel(repository: repository, colorId: 5);
      addTearDown(viewModel.dispose);

      viewModel.updateNote('Ocean');

      final firstSave = viewModel.save();
      final secondSave = viewModel.save();

      expect(viewModel.state.isSaving, isTrue);
      expect(repository.saveCalls, 1);

      completer.complete();
      await Future.wait([firstSave, secondSave]);

      expect(repository.saveCalls, 1);
      expect(viewModel.state.isSaved, isTrue);
    });

    test('preserves draft on failure and allows retry to succeed', () async {
      var shouldFail = true;
      final repository = _FakeBookmarkRepository()
        ..onSave = (_) async {
          if (shouldFail) {
            throw Exception('Write failed');
          }
        };
      final viewModel = BookmarkViewModel(repository: repository, colorId: 99);
      addTearDown(viewModel.dispose);

      viewModel.updateTitle('Studio Trim');
      viewModel.updateNote('Semi-gloss');
      viewModel.updateUrl('https://example.com/trim');

      await viewModel.save();

      expect(viewModel.state.status, isA<BookmarkSaveError>());
      expect(viewModel.state.errorMessage, isNotEmpty);
      expect(viewModel.state.title, 'Studio Trim');
      expect(viewModel.state.note, 'Semi-gloss');
      expect(viewModel.state.url, 'https://example.com/trim');

      shouldFail = false;
      await viewModel.save();

      expect(repository.saveCalls, 2);
      expect(viewModel.state.isSaved, isTrue);
      expect(viewModel.state.errorMessage, isNull);
    });

    test('does not notify listeners after disposal', () async {
      final completer = Completer<void>();
      final repository = _FakeBookmarkRepository()
        ..onSave = (_) => completer.future;
      final viewModel = BookmarkViewModel(repository: repository, colorId: 12);

      var notifiedAfterDispose = false;
      viewModel.updateNote('Pending note');
      final saveFuture = viewModel.save();

      viewModel.addListener(() => notifiedAfterDispose = true);
      viewModel.dispose();

      completer.complete();
      await saveFuture;

      expect(notifiedAfterDispose, isFalse);
    });
  });
}
