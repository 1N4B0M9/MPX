import 'package:flutter/foundation.dart';

import '../models/color_bookmark.dart';
import '../repositories/bookmark_repository.dart';

/// Immutable save status for [BookmarkViewModel].
sealed class BookmarkSaveStatus {
  const BookmarkSaveStatus();

  /// Draft is being edited and is not currently saving.
  const factory BookmarkSaveStatus.editing() = BookmarkEditing;

  /// A repository write is currently in flight.
  const factory BookmarkSaveStatus.saving() = BookmarkSaving;

  /// The bookmark was saved successfully.
  const factory BookmarkSaveStatus.saved() = BookmarkSaved;

  /// Saving failed with a user-readable [message].
  const factory BookmarkSaveStatus.error(String message) = BookmarkSaveError;
}

/// Active editing status.
final class BookmarkEditing extends BookmarkSaveStatus {
  /// Creates a [BookmarkEditing] status.
  const BookmarkEditing();
}

/// In-flight save status.
final class BookmarkSaving extends BookmarkSaveStatus {
  /// Creates a [BookmarkSaving] status.
  const BookmarkSaving();
}

/// Completed save status.
final class BookmarkSaved extends BookmarkSaveStatus {
  /// Creates a [BookmarkSaved] status.
  const BookmarkSaved();
}

/// Recoverable save failure status carrying [message].
final class BookmarkSaveError extends BookmarkSaveStatus {
  /// Creates a [BookmarkSaveError] with [message].
  const BookmarkSaveError(this.message);

  final String message;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is BookmarkSaveError && message == other.message);

  @override
  int get hashCode => message.hashCode;
}

/// Immutable editor draft, validation messages, and save status.
class BookmarkState {
  /// Creates a [BookmarkState].
  const BookmarkState({
    required this.colorId,
    this.title = '',
    this.note = '',
    this.url = '',
    this.noteError,
    this.urlError,
    this.status = const BookmarkSaveStatus.editing(),
  });

  final int colorId;
  final String title;
  final String note;
  final String url;
  final String? noteError;
  final String? urlError;
  final BookmarkSaveStatus status;

  /// Whether a save request is currently pending.
  bool get isSaving => status is BookmarkSaving;

  /// Whether the latest save completed successfully.
  bool get isSaved => status is BookmarkSaved;

  /// Error message when [status] is [BookmarkSaveError], otherwise `null`.
  String? get errorMessage => switch (status) {
    BookmarkSaveError(:final message) => message,
    _ => null,
  };

  /// Returns a copy of this state with the provided overrides.
  BookmarkState copyWith({
    String? title,
    String? note,
    String? url,
    String? Function()? noteError,
    String? Function()? urlError,
    BookmarkSaveStatus? status,
  }) {
    return BookmarkState(
      colorId: colorId,
      title: title ?? this.title,
      note: note ?? this.note,
      url: url ?? this.url,
      noteError: noteError != null ? noteError() : this.noteError,
      urlError: urlError != null ? urlError() : this.urlError,
      status: status ?? this.status,
    );
  }
}

/// Manages draft editing, validation, and saving for a [ColorBookmark].
class BookmarkViewModel extends ChangeNotifier {
  /// Creates a [BookmarkViewModel] bound to a fixed [colorId] and optional
  /// existing [initialBookmark].
  BookmarkViewModel({
    required this._repository,
    required int colorId,
    ColorBookmark? initialBookmark,
  }) : _state = BookmarkState(
         colorId: colorId,
         title: initialBookmark?.title ?? '',
         note: initialBookmark?.note ?? '',
         url: initialBookmark?.url ?? '',
       );

  final BookmarkRepository _repository;

  BookmarkState _state;
  bool _disposed = false;

  /// The current immutable editor state.
  BookmarkState get state => _state;

  /// Updates the draft title.
  void updateTitle(String value) {
    if (_disposed || _state.isSaving) {
      return;
    }
    _setState(
      _state.copyWith(title: value, status: const BookmarkSaveStatus.editing()),
    );
  }

  /// Updates the draft note and clears any prior note validation error.
  void updateNote(String value) {
    if (_disposed || _state.isSaving) {
      return;
    }
    _setState(
      _state.copyWith(
        note: value,
        noteError: () => null,
        status: const BookmarkSaveStatus.editing(),
      ),
    );
  }

  /// Updates the draft web link and clears prior validation errors.
  void updateUrl(String value) {
    if (_disposed || _state.isSaving) {
      return;
    }
    _setState(
      _state.copyWith(
        url: value,
        noteError: () => null,
        urlError: () => null,
        status: const BookmarkSaveStatus.editing(),
      ),
    );
  }

  /// Validates the draft and saves the bookmark for the fixed [colorId].
  Future<void> save() async {
    if (_disposed || _state.isSaving) {
      return;
    }

    final trimmedTitle = _state.title.trim();
    final trimmedNote = _state.note.trim();
    final trimmedUrl = _state.url.trim();

    final noteError = trimmedNote.isEmpty && trimmedUrl.isEmpty
        ? 'Enter a note or a web link.'
        : null;
    final urlError = trimmedUrl.isNotEmpty && !_isValidWebUrl(trimmedUrl)
        ? 'Enter a valid http:// or https:// web link.'
        : null;

    if (noteError != null || urlError != null) {
      _setState(
        _state.copyWith(
          noteError: () => noteError,
          urlError: () => urlError,
          status: const BookmarkSaveStatus.editing(),
        ),
      );
      return;
    }

    _setState(
      _state.copyWith(
        noteError: () => null,
        urlError: () => null,
        status: const BookmarkSaveStatus.saving(),
      ),
    );

    final bookmark = ColorBookmark(
      colorId: _state.colorId,
      title: trimmedTitle,
      note: trimmedNote,
      url: trimmedUrl,
    );

    try {
      await _repository.save(bookmark);
      if (_disposed) {
        return;
      }
      _setState(_state.copyWith(status: const BookmarkSaveStatus.saved()));
    } catch (_) {
      if (_disposed) {
        return;
      }
      _setState(
        _state.copyWith(
          status: const BookmarkSaveStatus.error(
            'Unable to save bookmark. Please try again.',
          ),
        ),
      );
    }
  }

  static bool _isValidWebUrl(String value) {
    if (value.contains(RegExp(r'\s'))) {
      return false;
    }
    final uri = Uri.tryParse(value);
    if (uri == null) {
      return false;
    }
    final isHttp = uri.scheme == 'http' || uri.scheme == 'https';
    return isHttp && uri.hasAuthority && uri.host.isNotEmpty;
  }

  void _setState(BookmarkState nextState) {
    if (_disposed) {
      return;
    }
    _state = nextState;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
