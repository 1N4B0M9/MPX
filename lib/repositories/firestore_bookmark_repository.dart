import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../models/color_bookmark.dart';
import 'bookmark_repository.dart';

/// Minimal document-store abstraction allowing [FirestoreBookmarkRepository]
/// unit tests to run without `@sealed` Firestore platform types.
@visibleForTesting
abstract interface class BookmarkDocumentStore {
  /// Streams raw documents under `users/{uid}/colors`.
  Stream<List<({String id, Map<String, dynamic> data})>> watchColors(
    String uid,
  );

  /// Writes [data] to `users/{uid}/colors/{docId}`.
  Future<void> setColor(String uid, String docId, Map<String, dynamic> data);
}

class _CloudFirestoreDocumentStore implements BookmarkDocumentStore {
  _CloudFirestoreDocumentStore(this._firestore);

  final FirebaseFirestore? _firestore;

  CollectionReference<Map<String, dynamic>> _colorsCollection(String uid) {
    final firestore = _firestore ?? FirebaseFirestore.instance;
    return firestore.collection('users').doc(uid).collection('colors');
  }

  @override
  Stream<List<({String id, Map<String, dynamic> data})>> watchColors(
    String uid,
  ) {
    return _colorsCollection(uid).snapshots().map(
      (snapshot) => snapshot.docs
          .map((doc) => (id: doc.id, data: doc.data()))
          .toList(growable: false),
    );
  }

  @override
  Future<void> setColor(String uid, String docId, Map<String, dynamic> data) {
    return _colorsCollection(uid).doc(docId).set(data);
  }
}

/// [BookmarkRepository] backed by Firebase Anonymous Auth and Cloud Firestore.
///
/// Stores each user's bookmarks at `users/{uid}/colors/{colorId}` using the
/// decimal [ColorBookmark.colorId] as the document ID.
class FirestoreBookmarkRepository implements BookmarkRepository {
  /// Creates a [FirestoreBookmarkRepository].
  ///
  /// Optional [auth], [firestore], [store], and [ensureInitialized] hooks allow
  /// deterministic testing without live Firebase credentials.
  FirestoreBookmarkRepository({
    this._auth,
    FirebaseFirestore? firestore,
    @visibleForTesting BookmarkDocumentStore? store,
    Future<void> Function()? ensureInitialized,
  }) : _store = store ?? _CloudFirestoreDocumentStore(firestore),
       _ensureInitialized = ensureInitialized ?? _defaultEnsureInitialized;

  final FirebaseAuth? _auth;
  final BookmarkDocumentStore _store;
  final Future<void> Function() _ensureInitialized;

  Future<void>? _pendingInit;
  Future<String>? _pendingSignIn;

  static Future<void> _defaultEnsureInitialized() async {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp();
    }
  }

  FirebaseAuth _resolveAuth() => _auth ?? FirebaseAuth.instance;

  Future<void> _runInitialize() async {
    final inFlight = _pendingInit;
    if (inFlight != null) {
      return inFlight;
    }
    final future = _ensureInitialized();
    _pendingInit = future;
    try {
      await future;
    } finally {
      if (identical(_pendingInit, future)) {
        _pendingInit = null;
      }
    }
  }

  Future<String> _ensureUserId() async {
    await _runInitialize();
    final auth = _resolveAuth();
    final currentUser = auth.currentUser;
    if (currentUser != null) {
      return currentUser.uid;
    }

    final inFlight = _pendingSignIn;
    if (inFlight != null) {
      return inFlight;
    }

    final future = _signInAnonymously(auth);
    _pendingSignIn = future;
    try {
      return await future;
    } finally {
      if (identical(_pendingSignIn, future)) {
        _pendingSignIn = null;
      }
    }
  }

  Future<String> _signInAnonymously(FirebaseAuth auth) async {
    final existing = auth.currentUser;
    if (existing != null) {
      return existing.uid;
    }
    final credential = await auth.signInAnonymously();
    final user = credential.user;
    if (user == null) {
      throw StateError('Anonymous sign-in returned no user.');
    }
    return user.uid;
  }

  @override
  Stream<List<ColorBookmark>> watchAll() async* {
    final uid = await _ensureUserId();
    yield* _store.watchColors(uid).map((docs) {
      final bookmarks = docs.map(_bookmarkFromRecord).toList(growable: false)
        ..sort((a, b) => a.colorId.compareTo(b.colorId));
      return bookmarks;
    });
  }

  @override
  Future<void> save(ColorBookmark bookmark) async {
    final uid = await _ensureUserId();
    await _store.setColor(
      uid,
      bookmark.colorId.toString(),
      _bookmarkToMap(bookmark),
    );
  }

  static ColorBookmark _bookmarkFromRecord(
    ({String id, Map<String, dynamic> data}) record,
  ) {
    final data = record.data;
    final colorId = (data['colorId'] as num?)?.toInt() ?? int.parse(record.id);
    return ColorBookmark(
      colorId: colorId,
      title: data['title'] as String? ?? '',
      note: data['note'] as String? ?? '',
      url: data['url'] as String? ?? '',
    );
  }

  static Map<String, dynamic> _bookmarkToMap(ColorBookmark bookmark) {
    return <String, dynamic>{
      'colorId': bookmark.colorId,
      'title': bookmark.title,
      'note': bookmark.note,
      'url': bookmark.url,
    };
  }
}
