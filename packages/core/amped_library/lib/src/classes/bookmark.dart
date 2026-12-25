import "package:flutter/foundation.dart";

/// What a bookmarked item is, which decides where it is listed.
enum BookmarkKind { music, video, podcast, audiobook, radio }

/// Something the user keeps to get back to: an item, or with a [position] a
/// spot in it.
@immutable
class Bookmark {
  const Bookmark({
    required this.location,
    required this.title,
    required this.kind,
    required this.added,
    this.id = 0,
    this.artist,
    this.duration,
    this.position,
    this.note = "",
    this.folderId,
    this.origin,
    this.remoteKey,
    this.remoteOwner,
    this.dirty = false,
  });

  /// The [remoteKey] of a bookmark that stays on this device.
  static const heldKey = "";

  /// Given by the store that keeps it; 0 until then.
  final int id;

  /// A file path, a URL or an `amped-source://` address.
  final String location;
  final String title;
  final BookmarkKind kind;
  final DateTime added;
  final String? artist;
  final Duration? duration;

  /// Where in the item to start; null for a bookmark of the whole item.
  final Duration? position;
  final String note;

  /// The [BookmarkFolder] it is in, if any.
  final int? folderId;

  /// The type and server of the source a bookmark waits for, when the device
  /// has no matching source.
  final String? origin;

  /// What names it on its source's server, once both have it. Null when it was
  /// never sent there, and [heldKey] when it is not to be: the server keeps
  /// another one of the item, or lost this one with all the others.
  final String? remoteKey;

  /// The server and user that [remoteKey] is of (`StoresBookmarks`'
  /// `bookmarksOwner`): to any other it was never sent.
  final String? remoteOwner;

  /// Whether its title or note was changed here since the server last had it,
  /// or, if that never did, since it was made.
  final bool dirty;

  /// Whether its source's server has it too.
  bool get isLinked => !isHeld && remoteKey != null;

  /// Whether it stays on this device: it is neither sent to the server nor
  /// removed for want of it there.
  bool get isHeld => remoteKey == heldKey;

  Bookmark copyWith({
    String? location,
    String? title,
    BookmarkKind? kind,
    DateTime? added,
    String? note,
    Duration? position,
    int? Function()? folderId,
    String? Function()? origin,
    String? Function()? remoteKey,
    String? Function()? remoteOwner,
    bool? dirty,
  }) => Bookmark(
    id: id,
    location: location ?? this.location,
    title: title ?? this.title,
    kind: kind ?? this.kind,
    added: added ?? this.added,
    artist: artist,
    duration: duration,
    position: position ?? this.position,
    note: note ?? this.note,
    folderId: folderId == null ? this.folderId : folderId(),
    origin: origin == null ? this.origin : origin(),
    remoteKey: remoteKey == null ? this.remoteKey : remoteKey(),
    remoteOwner: remoteOwner == null ? this.remoteOwner : remoteOwner(),
    dirty: dirty ?? this.dirty,
  );

  /// This bookmark as the store that gave it [id] keeps it.
  Bookmark withId(int id) => Bookmark(
    id: id,
    location: location,
    title: title,
    kind: kind,
    added: added,
    artist: artist,
    duration: duration,
    position: position,
    note: note,
    folderId: folderId,
    origin: origin,
    remoteKey: remoteKey,
    remoteOwner: remoteOwner,
    dirty: dirty,
  );
}

/// A bookmark that was removed here and is still to be removed on the server
/// of its source.
@immutable
class BookmarkRemoval {
  const BookmarkRemoval(this.sourceId, this.key, {this.owner = ""});

  final String sourceId;

  /// The [Bookmark.remoteKey] it had.
  final String key;

  /// The [Bookmark.remoteOwner] it had, or "" when that is not known. It is
  /// to be removed for no other.
  final String owner;

  @override
  bool operator ==(Object other) =>
      other is BookmarkRemoval &&
      other.sourceId == sourceId &&
      other.key == key &&
      other.owner == owner;

  @override
  int get hashCode => Object.hash(sourceId, key, owner);
}

/// A named group of the bookmarks of one [kind].
@immutable
class BookmarkFolder {
  const BookmarkFolder(this.id, this.name, this.kind);

  final int id;
  final String name;
  final BookmarkKind kind;
}

/// Everything a [BookmarkStore] holds.
@immutable
class BookmarkShelf {
  const BookmarkShelf(this.bookmarks, this.folders);

  /// Oldest first.
  final List<Bookmark> bookmarks;

  /// Oldest first.
  final List<BookmarkFolder> folders;
}

/// Where the user's bookmarks are kept. A tag cache that also implements
/// this keeps them beside the tags (never trimmed away: they are the user's
/// own).
abstract interface class BookmarkStore {
  Future<BookmarkShelf> bookmarks();

  /// Keeps a new bookmark and returns its id.
  Future<int> addBookmark(Bookmark bookmark);

  /// Replaces the bookmark that has the id of [bookmark].
  Future<void> updateBookmark(Bookmark bookmark);

  Future<void> removeBookmarks(List<int> ids);

  /// Keeps a new folder and returns its id.
  Future<int> addBookmarkFolder(String name, BookmarkKind kind);

  Future<void> renameBookmarkFolder(int id, String name);

  /// Removes the folder; its bookmarks stay, outside any folder.
  Future<void> removeBookmarkFolder(int id);

  /// What is still to be removed on servers.
  Future<List<BookmarkRemoval>> removals();

  /// Keeps [removal]; one that is kept already stays as it is.
  Future<void> addRemoval(BookmarkRemoval removal);

  Future<void> clearRemoval(BookmarkRemoval removal);
}
