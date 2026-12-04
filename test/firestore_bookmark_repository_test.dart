import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mpx/models/color_bookmark.dart';
import 'package:mpx/repositories/firestore_bookmark_repository.dart';
import 'package:mpx/viewmodels/catalog_view_model.dart';

class _FakeUser implements User {
  _FakeUser(this._uid);

  final String _uid;

  @override
  String get uid => _uid;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeUserCredential implements UserCredential {
  _FakeUserCredential(this._user);

  final User? _user;

  @override
  User? get user => _user;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeFirebaseAuth implements FirebaseAuth {
  User? _currentUser;
  int signInCalls = 0;
  Future<UserCredential> Function()? onSignInAnonymously;

  void setCurrentUser(User? user) {
    _currentUser = user;
  }

  @override
  User? get currentUser => _currentUser;

  @override
  Future<UserCredential> signInAnonymously() async {
    signInCalls++;
    final handler = onSignInAnonymously;
    if (handler != null) {
      final credential = await handler();
      _currentUser = credential.user;
      return credential;
    }
    final user = _FakeUser('anon-user');
    _currentUser = user;
    return _FakeUserCredential(user);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeBookmarkDocumentStore implements BookmarkDocumentStore {
  final Map<String, Map<String, Map<String, dynamic>>> usersStore = {};
  final Map<
    String,
    StreamController<List<({String id, Map<String, dynamic> data})>>
  >
  _controllers = {};

  List<({String id, Map<String, dynamic> data})> _snapshotFor(String uid) {
    final userColors = usersStore[uid] ?? const {};
    return userColors.entries
        .map(
          (entry) =>
              (id: entry.key, data: Map<String, dynamic>.from(entry.value)),
        )
        .toList(growable: false);
  }

  @override
  Stream<List<({String id, Map<String, dynamic> data})>> watchColors(
    String uid,
  ) async* {
    final controller = _controllers.putIfAbsent(
      uid,
      StreamController<List<({String id, Map<String, dynamic> data})>>
          .broadcast,
    );
    yield _snapshotFor(uid);
    yield* controller.stream;
  }

  @override
  Future<void> setColor(
    String uid,
    String docId,
    Map<String, dynamic> data,
  ) async {
    final userColors = usersStore.putIfAbsent(uid, () => {});
    userColors[docId] = Map<String, dynamic>.from(data);
    final controller = _controllers[uid];
    if (controller != null && !controller.isClosed) {
      controller.add(_snapshotFor(uid));
    }
  }

  Future<void> dispose() async {
    for (final controller in _controllers.values) {
      await controller.close();
    }
  }
}

void main() {
  group('FirestoreBookmarkRepository', () {
    test('reuses currentUser, emits empty catalog, and updates one document per colorId', () async {
      var initCalls = 0;
      final auth = _FakeFirebaseAuth()..setCurrentUser(_FakeUser('uid-123'));
      final store = _FakeBookmarkDocumentStore();
      addTearDown(store.dispose);

      final repository = FirestoreBookmarkRepository(
        auth: auth,
        store: store,
        ensureInitialized: () async => initCalls++,
      );

      final emissions = <List<ColorBookmark>>[];
      final sub = repository.watchAll().listen(emissions.add);
      addTearDown(sub.cancel);

      await Future<void>.delayed(Duration.zero);

      expect(initCalls, 1);
      expect(auth.signInCalls, 0);
      expect(emissions, hasLength(1));
      expect(emissions.first, isEmpty);

      await repository.save(
        const ColorBookmark(
          colorId: 224,
          title: 'Crimson',
          note: 'Living room',
          url: 'https://example.com/crimson',
        ),
      );
      await Future<void>.delayed(Duration.zero);

      await repository.save(
        const ColorBookmark(
          colorId: 224,
          title: 'Crimson Satin',
          note: 'Updated coat',
          url: 'https://example.com/crimson-satin',
        ),
      );
      await Future<void>.delayed(Duration.zero);

      final userColors = store.usersStore['uid-123']!;
      expect(userColors.keys, ['224']);
      expect(emissions.last, hasLength(1));
      final saved = emissions.last.single;
      expect(saved.colorId, 224);
      expect(saved.title, 'Crimson Satin');
      expect(saved.note, 'Updated coat');
      expect(saved.url, 'https://example.com/crimson-satin');
    });

    test('concurrent watchAll and save share one anonymous sign-in', () async {
      final signInCompleter = Completer<UserCredential>();
      final auth = _FakeFirebaseAuth()
        ..onSignInAnonymously = () => signInCompleter.future;
      final store = _FakeBookmarkDocumentStore();
      addTearDown(store.dispose);

      final repository = FirestoreBookmarkRepository(
        auth: auth,
        store: store,
        ensureInitialized: () async {},
      );

      final emissions = <List<ColorBookmark>>[];
      final sub = repository.watchAll().listen(emissions.add);
      addTearDown(sub.cancel);

      final saveFuture = repository.save(
        const ColorBookmark(colorId: 7, title: 'Ocean'),
      );

      await Future<void>.delayed(Duration.zero);
      expect(auth.signInCalls, 1);

      signInCompleter.complete(_FakeUserCredential(_FakeUser('anon-42')));
      await saveFuture;
      await Future<void>.delayed(Duration.zero);

      expect(auth.signInCalls, 1);
      expect(store.usersStore.keys, ['anon-42']);
      expect(emissions.last.single.title, 'Ocean');
    });

    test(
      'surfaces auth failure to CatalogViewModel and recovers on retry',
      () async {
        var shouldFailAuth = true;
        final auth = _FakeFirebaseAuth()
          ..onSignInAnonymously = () async {
            if (shouldFailAuth) {
              throw FirebaseAuthException(
                code: 'network-request-failed',
                message: 'Offline',
              );
            }
            return _FakeUserCredential(_FakeUser('recovered-uid'));
          };
        final store = _FakeBookmarkDocumentStore();
        addTearDown(store.dispose);

        final repository = FirestoreBookmarkRepository(
          auth: auth,
          store: store,
          ensureInitialized: () async {},
        );
        final viewModel = CatalogViewModel(repository: repository);
        addTearDown(viewModel.dispose);

        await Future<void>.delayed(Duration.zero);
        expect(viewModel.state, isA<CatalogError>());

        shouldFailAuth = false;
        await viewModel.retry();
        await Future<void>.delayed(Duration.zero);

        expect(viewModel.state, isA<CatalogReady>());
        expect((viewModel.state as CatalogReady).bookmarks, isEmpty);
      },
    );
  });
}
