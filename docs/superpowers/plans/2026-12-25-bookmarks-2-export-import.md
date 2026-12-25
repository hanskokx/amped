# Bookmark Export and Import Implementation Plan (2 of 3)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Write bookmarks to a JSON file and read them back, on this device or another.

**Architecture:** A pure codec in `amped_library` writes bookmarks with their sources' type and server. A bookmark whose source is not there keeps that as its `origin` and is rebound when a matching source is added.

**Spec:** `docs/superpowers/specs/2026-12-25-bookmarks-design.md`. Needs plan 1.

## Global Constraints

As in plan 1. The file never holds a user name, password or token, except a token in a URL's path, which cannot be recognized.

## Review Focus

- A file that is not this format, is cut off, or is from a newer version: nothing is imported and the user is told. (Task 1)
- Two sources on one server (two users): the first is used; nothing is duplicated on a second import. (Task 2)
- A server address that differs only in a trailing slash or in the case of the host: still matches. (Task 2)
- A URL location with a user name, password or token in it: those parts are not written. (Task 1)
- A folder name that exists for that kind: the imported bookmarks join it. (Task 2)

---

### Task 1: The file format

**Files:**
- Create: `packages/core/amped_library/lib/src/classes/bookmark_file.dart`
- Test: `packages/core/amped_library/test/bookmark_file_test.dart`

**Produces:**
```dart
@immutable class BookmarkSourceRef { final String type; final String server;
  String get origin; }   // "type|normalized server"
@immutable class BookmarkFile {
  final Map<String, BookmarkSourceRef> sources;   // by source id
  final List<BookmarkFolder> folders; final List<Bookmark> bookmarks;
  String encode();
  static BookmarkFile? decode(String text);       // null when unreadable
}
```
Format: `{"amped_bookmarks": 1, "sources": {id: {type, server}}, "folders": [{id, name, kind}], "bookmarks": [{location, title, artist, duration_ms, position_ms, note, folder, kind, added, origin}]}`, `added` in ISO 8601.

- [ ] Tests: `round trip keeps every field`; `no user, password or token is written` (source ref, and a `https://u:p@host/a.mp3?token=x` location loses `u:p@` and the `token`, `t`, `s`, `p`, `api_key`, `X-Plex-Token` parameters); `garbage, a truncated file and version 2 decode to null`; `an entry without a location is skipped, the rest are read`.
- [ ] Run; expect failure. Implement. Run; expect PASS. Commit `feat(library): read and write a bookmark file`.

### Task 2: Import and rebinding

**Files:**
- Modify: `packages/core/amped_library/lib/src/services/bookmarks.dart`, `library_source_manager.dart` (public `List<RemoteSourceConfig>` if there is none)
- Test: `bookmarks_test.dart`

**Produces:**
```dart
BookmarkFile Bookmarks.export(List<RemoteSourceConfig> sources, {BookmarkKind? kind, int? folderId});
Future<int> Bookmarks.importFile(BookmarkFile file, List<RemoteSourceConfig> sources); // number added
Future<void> Bookmarks.rebind(List<RemoteSourceConfig> sources);
```
Import maps each `amped-source://<id>/…` to the local source with the same origin, else keeps the location and stores `origin`. A bookmark that already exists (plan 1's uniqueness, after mapping) is left as it is. `rebind` rewrites the source id of bookmarks whose `origin` now matches and whose id names no source, then clears `origin`; the shells call it when the source list changes.

- [ ] Tests: `a server bookmark is mapped to the matching source`; `without one it keeps its origin, and rebind moves it when the source is added`; `importing twice adds nothing`; `existing names and notes are not overwritten`; `one section and one folder export only their own`; the Review Focus cases above.
- [ ] Run; expect failure. Implement. Run; expect PASS. Commit `feat(library): import bookmarks and rebind them to sources`.

### Task 3: Menus and file dialogs

**Files:**
- Modify: `bookmark_actions.dart`, `amped_menus.dart`, `mobile_menus.dart`, `library_menu.dart`, ARBs, `CHANGELOG.md`, `GLOSSARY.md`
- Test: `test/bookmark_actions_test.dart`, `test/amped_menus_test.dart`

**Produces:** Main menu > Bookmarks and the phone's main menu gain "Import bookmarks..." and "Export bookmarks..." (all); a row's menu offers Export of that section, a folder's menu Export of that folder. Export is off with no bookmarks, Import never.

- [ ] Tests: `import is offered with no bookmarks`; `export is off with none`; `an unreadable file shows a message and adds nothing`; `the message after import says how many were added`.
- [ ] Run; expect failure. Saving and picking files follow `LibraryActions.exportSavedPlaylist` and `importPlaylists`, and their phone counterparts.
- [ ] Run; expect PASS. Run every AGENTS.md command; export on desktop, import on an iOS simulator. Commit `feat: export and import bookmarks`.
