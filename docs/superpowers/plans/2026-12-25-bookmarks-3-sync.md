# Bookmark Server Sync Implementation Plan (3 of 3)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Two-way sync of position bookmarks with Audiobookshelf (books) and Subsonic/Navidrome (songs), deletions included.

**Architecture:** A `StoresBookmarks` capability on remote sources, a pure `reconcile` function that decides what to do, and a `BookmarkSync` service that reads, reconciles and applies, one run per source at a time.

**Spec:** `docs/superpowers/specs/2026-12-25-bookmarks-design.md`. Needs plan 1.

## Global Constraints

As in plan 1. Only position bookmarks sync. Folders stay on this device. Where both sides changed, this device wins. Nothing is removed when a server can't be read.

## Review Focus

- A source edited to another user or server: its sync record is cleared, and no bookmark is removed on either side. (Task 4)
- A server answer that is an error or not the expected shape: the run stops with nothing changed. It is never read as "no bookmarks". (Tasks 2, 3)
- On Subsonic, a newer position replaces the server's one: the older local bookmark stays. (Task 4)
- A removal while a run is under way or offline: it is not brought back. (Task 5)
- A book whose files changed, leaving a time past its end: that bookmark is skipped and left on the server. (Task 3)

---

### Task 1: Check both servers

No code. Against a real Navidrome and a real Audiobookshelf, with a test user.

- [ ] Call `getBookmarks`, `createBookmark`, `deleteBookmark`; and `GET /api/me/bookmarks`, `POST`/`PATCH /api/me/item/:id/bookmark`, `DELETE /api/me/item/:id/bookmark/:time`.
- [ ] Confirm that `time` is seconds from the start of the whole book, by comparing with a bookmark made in Audiobookshelf's own player in the second file of a book.
- [ ] Record the answers as test fixtures. If `time` means something else, stop and revise the spec first.

### Task 2: The capability and Subsonic

**Files:**
- Modify: `packages/core/amped_media_source/lib/src/remote_library_source.dart`; `packages/core/amped_subsonic/lib/src/subsonic_client.dart`, `subsonic_remote.dart`
- Test: `packages/core/amped_subsonic/test/subsonic_bookmarks_test.dart`

**Produces:**
```dart
@immutable class ServerBookmark {
  const ServerBookmark({required this.key, required this.itemId,
    required this.position, this.title = "", this.note = ""});
}
abstract interface class StoresBookmarks {
  bool get onePerItem;
  Future<bool> bookmarksItem(String itemId);
  Future<List<ServerBookmark>> bookmarks();                       // throws when unreadable
  Future<String> putBookmark(String itemId, Duration position,
      {required String title, required String note});             // returns the key
  Future<void> deleteBookmark(String key);
}
```
Subsonic: `onePerItem` true; position in milliseconds; note is `comment`; key is `<song id>@<ms>`; delete takes the song id from the key.

- [ ] Tests with the Task 1 fixtures: `reads songs, positions and comments`; `no bookmarks is an empty list`; `a failed status throws`; `put sends id, position and comment`; `delete sends the id`.
- [ ] Run; expect failure. Implement. Run; expect PASS. Commit `feat(subsonic): read and write bookmarks`.

### Task 3: Audiobookshelf

**Files:**
- Modify: `packages/core/amped_audiobookshelf/lib/src/audiobookshelf_client.dart`, `audiobookshelf_remote.dart`
- Test: `packages/core/amped_audiobookshelf/test/audiobookshelf_bookmarks_test.dart`

**Produces:** `AudiobookshelfRemote implements StoresBookmarks`: `onePerItem` false; `bookmarksItem` true for books only; key is `<item id>@<the server's time, as sent>`; no note.

- [ ] Tests: `a time in the second file becomes that file and the position in it`; `a put adds the lengths of the files before`; `delete sends the server's own time back`; `a podcast episode is not bookmarkable`; `a time past the end is left out`; `an error throws`.
- [ ] Run; expect failure. Implement with `_ItemInfo` (`offsetOf`, plus `({String ino, Duration within})? fileAt(Duration)`), ids built as `<item>|<ino>`.
- [ ] Run; expect PASS. Commit `feat(audiobookshelf): read and write bookmarks`.

### Task 4: Sync record and `reconcile`

**Files:**
- Modify: `bookmark.dart` (`remoteKey`, `bool dirty`), `tag_cache.dart`, `services/bookmarks.dart`
- Create: `packages/core/amped_library/lib/src/classes/bookmark_reconcile.dart`
- Test: `bookmark_reconcile_test.dart`, `bookmark_store_test.dart`

**Produces:**
```dart
@immutable class BookmarkRemoval { final String sourceId; final String key; }
@immutable class SyncPlan { final List<Bookmark> push, addLocal, updateLocal;
  final List<int> removeLocal, unlink; final List<String> deleteRemote; }
SyncPlan reconcile({required String sourceId, required List<Bookmark> local,
  required List<ServerBookmark> remote, required List<BookmarkRemoval> removals,
  required bool onePerItem});
// BookmarkStore gains: removals(), addRemoval(r), clearRemoval(r)
```
Columns `remote_key TEXT` and `dirty INTEGER` are added to an existing `bookmarks` table with `ALTER TABLE` when missing. `edit` sets `dirty` on a synced bookmark; `remove` of a synced one records a removal.

Rules, in order:
1. A recorded removal deletes on the server; its remote entry is not added locally.
2. Same location and second on both sides: link them; if the local one is `dirty` or was never linked, push when name or note differ, else take the server's.
3. Linked, key gone from the server, and `onePerItem` with the item still there elsewhere: move the local one to that position, keeping name, note and folder. If dirty, push instead.
4. Linked and gone otherwise: remove locally.
5. Server only: add locally, titled with the server's title, else the track's.
6. Never linked: push. With `onePerItem`, push only the newest of an item and `unlink` the others, which are then neither pushed nor removed.

- [ ] One test per rule, plus `nothing on either side does nothing`, `a second run after applying does nothing`, `an edit wins over a change on the server`, and `an old database gains the columns and keeps its bookmarks`.
- [ ] Run; expect failure. Implement. Run; expect PASS. Commit `feat(library): decide what bookmark sync does`.

### Task 5: `BookmarkSync`

**Files:**
- Create: `packages/core/amped_library/lib/src/services/bookmark_sync.dart`
- Modify: `library_source_manager.dart`, `desktop_services.dart`, `mobile_services.dart`, both shells, `CHANGELOG.md`, `GLOSSARY.md`, `docs/architecture.md` if it lists capabilities
- Test: `packages/core/amped_library/test/bookmark_sync_test.dart`

**Produces:**
```dart
// LibrarySourceManager
Future<T?> withRemote<T>(String sourceId, Future<T> Function(RemoteLibrarySource) use); // null: no source or login
void Function(String sourceId)? onSourceLoaded;
void Function(String sourceId)? onSourceChanged;   // server or user edited
class BookmarkSync {
  BookmarkSync(Bookmarks bookmarks, LibrarySourceManager sources);
  Future<void> sync(String sourceId);   // never throws
}
```
It runs when a source loads or is refreshed, and after a change to one of its bookmarks. It never asks for a login.

- [ ] Tests with a fake remote: `pushes a new position after it is added`; `an unreachable server changes nothing and keeps the removal`; `an offline removal is sent at the next run`; `two calls for one source do not run together`; `a change during a run causes one more run`; `an edited source loses its links and removals only`; `a source without the capability is ignored`.
- [ ] Run; expect failure. Implement; `withRemote` follows the `_login` / `remoteFactory` / `_keepRefreshed` / `close` pattern of `resumePosition`.
- [ ] Run; expect PASS. Run every AGENTS.md command, then repeat Task 1's scenarios through the app, including a removal on each side.
- [ ] Commit `feat: sync bookmarks with Audiobookshelf and Subsonic`.
