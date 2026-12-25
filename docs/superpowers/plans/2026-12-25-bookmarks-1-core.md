# Bookmarks, Folders and Notes Implementation Plan (1 of 3)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Item and position bookmarks, with folders and notes, in the Media Library and menus on desktop and phone.

**Architecture:** A `bookmarks` table in the library's SQLite database behind a `BookmarkStore` interface, and a `Bookmarks` service in `amped_library`. `BookmarkActions` in the app does what needs the player and sources; both shells share it. The library view adds its own sidebar rows.

**Tech Stack:** Flutter, Dart, `sqlite3`, `flutter gen-l10n`.

**Spec:** `docs/superpowers/specs/2026-12-25-bookmarks-design.md`

## Global Constraints

- Layer rules of `docs/architecture.md`; a feature never imports another feature.
- Every user-facing string is in an ARB (`tool/ci/check_localizations.dart`); American English.
- No method returns a widget (`tool/ci/check_widget_methods.dart`).
- Before every commit: `dart format lib test tool`, `dart fix --apply`, `flutter analyze` at the root and in each touched package, and `flutter test` in each. Coverage never drops.
- Never write the name of the original player in code, tests, changelog or commit text.
- No attribution trailers. Rename the branch to `feat/bookmarks` before the first commit.
- A bookmark location never holds a password or token.

## Review Focus

- A stream or CD whose length is unknown or still growing: "Bookmark this position" is off for a live stream, on once a length is known. (Task 4)
- A position past the end (the file was replaced by a shorter one): plays from the start, no crash. (Task 3)
- The last bookmark of a kind is removed while its row is open: the view moves to another source. (Task 6)
- Bookmarks of a kind whose section does not exist (source removed, no videos yet): the section appears with only the Bookmarks row. (Task 6)
- A position bookmark opened while casting: it starts at the position on the cast device. (Task 3)

---

### Task 1: Model and store

**Files:**
- Create: `packages/core/amped_library/lib/src/classes/bookmark.dart`
- Modify: `packages/core/amped_library/lib/src/cache/tag_cache.dart`, `lib/amped_library.dart`
- Test: `packages/core/amped_library/test/bookmark_store_test.dart`

**Produces:**
```dart
enum BookmarkKind { music, video, podcast, audiobook, radio }

@immutable class Bookmark {
  const Bookmark({this.id = 0, required this.location, required this.title,
    required this.kind, required this.added, this.artist, this.duration,
    this.position, this.note = "", this.folderId, this.origin});
  // copyWith for location, title, note, position, folderId (nullable via a function), origin
}
@immutable class BookmarkFolder { const BookmarkFolder(this.id, this.name, this.kind); }
@immutable class BookmarkShelf { const BookmarkShelf(this.bookmarks, this.folders); }

abstract interface class BookmarkStore {
  Future<BookmarkShelf> bookmarks();               // oldest first
  Future<int> addBookmark(Bookmark bookmark);
  Future<void> updateBookmark(Bookmark bookmark);  // by id
  Future<void> removeBookmarks(List<int> ids);
  Future<int> addBookmarkFolder(String name, BookmarkKind kind);
  Future<void> renameBookmarkFolder(int id, String name);
  Future<void> removeBookmarkFolder(int id);       // its bookmarks lose the folder
}
```
`origin` is unused until plan 2; the column exists from the start so no migration is needed. `MemoryTagCache` and `SqliteTagCache` implement `BookmarkStore`.

- [ ] Write tests, run against a `SqliteTagCache` on a temp file: `every field survives closing and opening`; `a database without bookmarks reads as empty and has no bookmarks table`; `removing a folder keeps its bookmarks outside any folder`; `a change of the tag schema keeps bookmarks` (set `user_version` to 1, reopen).
- [ ] Run `flutter test test/bookmark_store_test.dart`; expect compile failure.
- [ ] Implement, following `_Request`, `_setRatings` and `_ensurePlaylistTables`: tables `bookmarks` and `bookmark_folders`, made on first write.
- [ ] Run the test; expect PASS. Commit `feat(library): keep bookmarks in the library database`.

### Task 2: The `Bookmarks` service

**Files:**
- Create: `packages/core/amped_library/lib/src/services/bookmarks.dart`
- Modify: barrel; `lib/src/app/desktop_services.dart`, `lib/src/mobile/mobile_services.dart`, `amped_shell.dart` and `mobile_shell.dart` (call `load()` beside `ratings.load()`)
- Test: `packages/core/amped_library/test/bookmarks_test.dart`

**Consumes:** Task 1.

**Produces:**
```dart
class Bookmarks extends ArcaneService {
  Bookmarks(BookmarkStore? Function() storeOf);
  Future<void> load();
  List<Bookmark> get all;
  List<Bookmark> of(BookmarkKind kind);               // oldest first
  List<BookmarkFolder> foldersOf(BookmarkKind kind);
  bool has(BookmarkKind kind);
  Bookmark? byId(int id);
  Future<void> add(Iterable<Bookmark> bookmarks);
  Future<void> edit(int id, {String? title, String? note});
  Future<void> move(Iterable<int> ids, int? folderId);
  Future<void> remove(Iterable<int> ids);
  Future<void> createFolder(BookmarkKind kind, String name);
  Future<void> renameFolder(int id, String name);
  Future<void> removeFolder(int id);
}
BookmarkKind bookmarkKindOf(LibrarySourceManager sources, String location);
```

- [ ] Tests: `an item is bookmarked once per location`; `positions in the same second are one bookmark`; `positions a second apart are two`; `an item and a position bookmark of one location both stay`; `a folder of another kind cannot take a bookmark`; `a store that throws is logged and the service keeps working`; `bookmarkKindOf` in order: audiobook (`isBook`) → podcast (`isPodcast`) → for `amped-source://`, video (`isVideo`) else music → `http(s)` without a video extension is radio → `MediaFiles.isVideo` is video → music.
- [ ] Run; expect failure. Implement like `SavedPlaylists` (change memory, notify, write, log failures). Register with the injector and in `services`.
- [ ] Run; expect PASS. Commit `feat(library): add the bookmarks service`.

### Task 3: Start playback at a position

**Files:**
- Modify: `lib/src/player/player_state.dart`
- Test: `test/player_state_playback_test.dart`

**Produces:** `void PlayerState.startNextAt(String location, Duration at);` The next `playIndex` of an entry at `location` starts there and does not call `resumeOffer`. Any `playIndex` clears it.

- [ ] Tests: `starts at the position without asking to resume`; `is used once`; `another track played first clears it`; `a position past the end plays from the start`; `a video starts there`; `a cast starts there`.
- [ ] Run; expect failure. In `playIndex`, take the pending value before `resumeOffer` and use it as `resumeAt`; the existing `resumeAt < length` checks stay.
- [ ] Run; expect PASS. Commit `feat(player): start a track at a given position`.

### Task 4: `BookmarkActions`

**Files:**
- Create: `lib/src/app/bookmark_actions.dart`
- Modify: `lib/src/app/menu_host.dart` (`LibraryMenus` gains `BookmarkActions get bookmarkActions`), `amped_shell.dart`, `mobile_shell.dart`, `test/shell_fakes.dart`
- Test: `test/bookmark_actions_test.dart`

**Consumes:** `Bookmarks`, `bookmarkKindOf`, `PlayerState.startNextAt`.

**Produces:**
```dart
class BookmarkActions {
  BookmarkActions({required Bookmarks bookmarks, required LibrarySourceManager sources,
    required PlayerState player, required TrackTags? Function(String location) tagsOf,
    required Future<void> Function(List<String> paths, {required bool play}) openPaths});
  Bookmarks get bookmarks;
  Future<void> addItems(Iterable<String> locations);
  Future<void> addCurrent();
  bool get canAddPosition;          // something loaded and durationSec > 0
  Future<void> addPosition();       // at elapsedSec
  Future<void> open(List<int> ids, {required bool play});
}
```
Title and artist come from `tagsOf`, else the playlist entry, else the file name.

- [ ] Tests: `an item takes its title and artist from the tags`; `without tags it is named after the file`; `the current position is saved in whole seconds`; `no position for a live stream`; `playing a position bookmark calls startNextAt then openPaths`; `of several, only the first one's position is used`; `enqueue ignores positions`.
- [ ] Run; expect failure. Implement and wire both shells.
- [ ] Run; expect PASS. Commit `feat: add bookmark actions to both shells`.

### Task 5: Menus and shortcuts

**Files:**
- Modify: `packages/feature/amped_library_browser/lib/src/menus/library_menu.dart`, its ARB; `lib/src/app/shell_library_menu_actions.dart`; `lib/src/app/amped_menus.dart`; `lib/src/app/amped_shortcuts.dart`; `lib/src/mobile/mobile_library_menus.dart`, `mobile_menus.dart`; `packages/core/amped_l10n/lib/l10n/app_en.arb`
- Test: `library_menu_test.dart`, `test/amped_menus_test.dart`, `test/amped_shortcuts_test.dart`, `test/mobile/`

**Consumes:** Task 4.

Anything with a bookmark also gets a **Bookmarks** submenu in its menu (library, playlist, phone item and track menus), for one item only: the whole-item bookmark first, then positions in order, labelled by position (`1:02:03`) or the title; picking one plays it. Add `List<Bookmark> Bookmarks.forLocation(String location)` (item first, then by position) and build the submenu in one place shared by the menus. Tests: `an item with bookmarks has the submenu`; `without any, or with several items selected, it has none`; `picking a position plays from there`.

**Produces:** `Future<void> LibraryMenuActions.bookmarkPaths(List<String> paths);`
New strings: `bookmarks` "Bookmarks", `bookmarkAddCurrent` "Add current as bookmark", `bookmarkPosition` "Bookmark this position", `bookmarkEdit` "Edit bookmarks".

- [ ] Tests: library menu `a server track has Bookmark item` and `a local file's entry bookmarks it`; playlist menu `Bookmark item(s) adds the selection` and is off with none; main menu `has a Bookmarks submenu with add, position, edit and the bookmarks to play`; position entry off when `canAddPosition` is false; `Edit bookmarks is off with none`; shortcut `Ctrl+Alt+B bookmarks the playlist selection, else the current track`; phone item menu, track menu and main menu have the entries.
- [ ] Run; expect failure. Move the `mlMenuBookmark` entry out of the `!fromServer` block. The submenu lists the newest 30 bookmarks. Ctrl+Alt+I is wired in Task 6.
- [ ] Run; expect PASS. Commit `feat: bookmark from the menus and keyboard`.

### Task 6: Sidebar rows and the list

**Files:**
- Modify: `packages/core/amped_library/lib/src/classes/library_sources.dart` (`LibrarySource.bookmarks`, a `BookmarkKind?`); in the library browser: `screens/library_view.dart`, `library_view_touch.dart`, `classes/refresh_scope.dart`, ARB; `lib/src/app/library_content.dart`, `lib/src/mobile/mobile_library_view.dart`
- Create: `screens/library_view_bookmarks.dart`, `classes/bookmark_rows.dart`
- Test: `packages/feature/amped_library_browser/test/bookmarks_view_test.dart`

**Consumes:** `Bookmarks`.

**Produces:**
```dart
const bookmarkSourcePrefix = "bookmarks:";   // id = prefix + kind.name
List<LibrarySourceSection> withBookmarkRows(List<LibrarySourceSection> sections,
    Bookmarks bookmarks, {required String label, required bool videos});
// LibraryView gains: Bookmarks? bookmarks;
//   void Function(List<int> ids, {required bool play})? onOpenBookmarks;
//   void Function(List<int> ids)? onBookmarkMenu;
//   void Function(int folderId)? onBookmarkFolderMenu;
//   static final ValueNotifier<String?> sourceRequest;
```
Section per kind: music → `local`, video → `videos`, podcast → `podcasts`, audiobook → `audiobooks`, radio → `radio`. A missing section is created, holding only that row. `videos` is false by touch.

- [ ] Tests: `no row without bookmarks`; `each kind's row is in its section`; `a missing section is created`; `folders alone show no row`; `removing the last one hides the row and shows another source`; `lists title, artist, position, added and note, newest last`; `bookmarks in a folder are listed under its name`; `double click plays`; `a long press opens the menu by touch`; `sourceRequest picks the row`.
- [ ] Run; expect failure. Implement; `BookmarksBody(host, kind)` joins the content switch beside `StatsBody`, and bookmark rows are left out of refresh scopes and podcast discovery.
- [ ] Wire Edit bookmarks (Ctrl+Alt+I): open the library and set `sourceRequest` to the row on show, else the first kind that has bookmarks.
- [ ] Run; expect PASS. Commit `feat(library): show bookmarks in the sidebar`.

### Task 7: Managing bookmarks and folders

**Files:**
- Modify: `library_menu.dart`, ARB, `shell_library_menu_actions.dart`, `mobile_library_menus.dart`, `bookmark_actions.dart`
- Test: `library_menu_test.dart`, `test/bookmark_actions_test.dart`

**Produces:** `LibraryMenu.bookmarkContext(LibraryMenuActions shell, List<int> ids)` and `LibraryMenu.bookmarkFolderContext(LibraryMenuActions shell, int folderId)`. Entries: Play, Enqueue, Rename, Edit note..., Move to folder (New folder..., None, each folder of the kind), Remove; for a folder, Rename and Delete. The empty space of the Bookmarks list has New folder..., which adds a folder to that row's kind (`LibraryView` gains `void Function(BookmarkKind kind)? onNewBookmarkFolder;`).

- [ ] Tests: `New folder from the empty space adds one of the row's kind, listed even while empty`; `Move to folder lists only folders of the kind`; `New folder creates it and moves the selection`; `Rename and Edit note are for one bookmark`; `an empty name changes nothing`; `an emptied note is saved`; `Delete folder keeps the bookmarks`.
- [ ] Run; expect failure. Prompts use the same `promptText` / `askName` that renames a saved playlist.
- [ ] Run; expect PASS. Commit `feat(library): rename, note and file bookmarks`.

### Task 8: Docs and the whole check

**Files:** `GLOSSARY.md`, `CHANGELOG.md` (Unreleased; `[desktop]` and `[mobile]` tags per CONTRIBUTING.md), `docs/features.md` if a contract changed.

- [ ] Add **Bookmark** (item and position) and **Bookmark folder** to the glossary; add the changelog entry.
- [ ] Run every command in AGENTS.md "Commands"; all clean.
- [ ] Run the app on macOS and an iOS simulator: bookmark a local song, a server track and a position; reopen it after a restart; try a classic and a modern skin.
- [ ] Commit `docs: describe bookmarks`.
