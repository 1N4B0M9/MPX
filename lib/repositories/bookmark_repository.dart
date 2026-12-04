import '../models/color_bookmark.dart';

/// Persistence contract for the current user's saved [ColorBookmark] entries.
abstract interface class BookmarkRepository {
  /// Emits the current user's saved bookmarks, starting with an empty list when
  /// none exist, and continues emitting updates as bookmarks change.
  Stream<List<ColorBookmark>> watchAll();

  /// Creates or updates the current user's bookmark for [bookmark.colorId].
  ///
  /// Saving multiple times with the same [ColorBookmark.colorId] updates the
  /// single existing entry rather than creating duplicates.
  Future<void> save(ColorBookmark bookmark);
}
