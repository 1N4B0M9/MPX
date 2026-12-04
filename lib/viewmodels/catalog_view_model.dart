import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/color_bookmark.dart';
import '../repositories/bookmark_repository.dart';

/// Immutable UI state for [CatalogViewModel].
sealed class CatalogState {
  const CatalogState();

  /// Initial or retry state while waiting for the bookmark stream.
  const factory CatalogState.loading() = CatalogLoading;

  /// Ready state holding an unmodifiable snapshot of saved [bookmarks].
  factory CatalogState.ready(List<ColorBookmark> bookmarks) = CatalogReady;

  /// Error state carrying a user-readable [message].
  const factory CatalogState.error(String message) = CatalogError;
}

/// Loading state while waiting for the bookmark stream's first emission.
final class CatalogLoading extends CatalogState {
  /// Creates a [CatalogLoading] state.
  const CatalogLoading();
}

/// Ready state containing an unmodifiable snapshot of saved bookmarks.
final class CatalogReady extends CatalogState {
  /// Creates a [CatalogReady] snapshot with an unmodifiable copy of
  /// [bookmarks].
  CatalogReady(List<ColorBookmark> bookmarks)
    : bookmarks = List<ColorBookmark>.unmodifiable(bookmarks);

  /// Unmodifiable list of bookmarks in this snapshot.
  final List<ColorBookmark> bookmarks;

  /// Returns the bookmark matching [colorId], or `null` if not saved.
  ColorBookmark? findByColorId(int colorId) {
    for (final bookmark in bookmarks) {
      if (bookmark.colorId == colorId) {
        return bookmark;
      }
    }
    return null;
  }
}

/// Error state holding a user-readable [message].
final class CatalogError extends CatalogState {
  /// Creates a [CatalogError] with [message].
  const CatalogError(this.message);

  final String message;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CatalogError && message == other.message);

  @override
  int get hashCode => message.hashCode;
}

/// Exposes a reactive snapshot of the user's saved [ColorBookmark] catalog.
class CatalogViewModel extends ChangeNotifier {
  /// Creates a [CatalogViewModel] and subscribes once to [repository.watchAll].
  CatalogViewModel({required this._repository}) {
    _subscribe();
  }

  final BookmarkRepository _repository;

  CatalogState _state = const CatalogState.loading();
  StreamSubscription<List<ColorBookmark>>? _subscription;
  int _subscriptionEpoch = 0;
  bool _disposed = false;

  /// The current catalog state.
  CatalogState get state => _state;

  /// Retries loading bookmarks after a [CatalogError].
  ///
  /// Ignored if the ViewModel is already loading, ready, or disposed.
  Future<void> retry() async {
    if (_disposed || _state is! CatalogError) {
      return;
    }

    _setState(const CatalogState.loading());

    final previous = _subscription;
    _subscription = null;
    _subscriptionEpoch++;
    if (previous != null) {
      unawaited(previous.cancel());
    }

    _subscribe();
  }

  void _subscribe() {
    if (_disposed) {
      return;
    }

    final epoch = ++_subscriptionEpoch;
    _subscription = _repository.watchAll().listen(
      (bookmarks) {
        if (_disposed || epoch != _subscriptionEpoch) {
          return;
        }
        _setState(CatalogState.ready(bookmarks));
      },
      onError: (Object _, StackTrace _) {
        if (_disposed || epoch != _subscriptionEpoch) {
          return;
        }
        _setState(
          const CatalogState.error(
            'Unable to load bookmarks. Please try again.',
          ),
        );
      },
    );
  }

  void _setState(CatalogState nextState) {
    if (_disposed) {
      return;
    }
    _state = nextState;
    notifyListeners();
  }

  @override
  void dispose() {
    if (_disposed) {
      return;
    }
    _disposed = true;
    _subscriptionEpoch++;
    final subscription = _subscription;
    _subscription = null;
    if (subscription != null) {
      unawaited(subscription.cancel());
    }
    super.dispose();
  }
}
