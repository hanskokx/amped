# Server Playlists and Collections Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Show, play and edit the music playlists and the collections of Plex, Jellyfin and Subsonic/Navidrome servers, and save copies of them as Amped playlists.

**Architecture:** `amped_media_source` defines one server-list model and two capability interfaces that each client implements. A new `ServerLists` service in `amped_library` holds the lists live from the server (nothing is persisted) and sends edits back. The Media Library view, the desktop app and the phone screens read that service.

**Tech Stack:** Dart 3, Flutter pub workspace, `dart:io` `HttpClient`, `flutter_test` / `package:test` with fake `HttpServer`s.

**Spec:** `docs/superpowers/specs/2026-12-24-server-playlists-collections-design.md`. Read it with this plan; its request tables are the reference for Tasks 2-5.

## Global Constraints

- Flutter `^3.50.3`, Dart `^3.14.3`. No SDK is preinstalled in a cloud session: install the stable channel, then `flutter pub get` and `dart run build_runner build --workspace`.
- A feature package never depends on another feature.
- No method returns a widget: use widget classes (`dart run tool/ci/check_widget_methods.dart`).
- Every user-facing string is localized (`dart run tool/ci/check_localizations.dart`); American English. Every new key goes in each `.arb` language file beside the English one.
- Coverage does not drop below `tool/ci/coverage_threshold.txt` (92.5); raise the floor if it rises.
- Before each commit: `dart format lib test tool packages`, `dart fix --apply`, `flutter analyze` at the root and in each touched package, and `flutter test` in each touched package.
- Commit messages: `type(scope): summary`, with no attribution trailers. Branch: `feat/server-playlists-collections`.
- Server lists are never written to disk. An edit shows at once; if the server rejects it, the list is read again and a message says what failed. A rejected edit never marks a source signed out.
- Video playlists in the Movies view are unchanged. No copying to a server, and no creating lists on a server.

## Review Focus

1. A list holding an item with no playable file: it is not shown, but a reorder or remove must keep it in place (Tasks 5, 6).
2. Removing the last item, after which the server may delete the playlist: the list leaves the sidebar, with no error (Task 6).
3. A source refresh while a list is open: the list reloads, it does not stay empty (Task 6).
4. A source removed or edited while its lists are loading: nothing from the old connection appears (Task 6).
5. A list changed elsewhere since it was read: Amped must not remove or overwrite the wrong entries (Tasks 5, 6).

## File Structure

| File | Responsibility |
| --- | --- |
| `packages/core/amped_media_source/lib/src/server_list.dart` (new) | Model, capability interfaces, move planning |
| `packages/core/amped_{plex,jellyfin,subsonic}/lib/src/*_lists.dart` (new) | Each client's list requests, as a `part` of its client file |
| `packages/core/amped_library/lib/src/services/server_lists.dart` (new) | Lists of all sources: load, hold, edit |
| `packages/feature/amped_library_browser/lib/src/screens/library_view_server_list_body.dart` (new) | The open server list |
| `packages/feature/amped_library_browser/lib/src/menus/server_list_menu.dart` (new) | Its context menus |
| `lib/src/app/server_list_actions.dart` (new) | Confirm, rename, save a copy, report failures (desktop and phone) |
| `lib/src/dialogs/server_list_page.dart` (new) | Desktop confirm and failure dialog |

---

### Task 1: Server list model and interfaces

**Files:**
- Create: `packages/core/amped_media_source/lib/src/server_list.dart`
- Modify: `packages/core/amped_media_source/lib/amped_media_source.dart`, `lib/src/source_exception.dart`
- Test: `packages/core/amped_media_source/test/server_list_test.dart`

**Interfaces:**
- Produces:

```dart
enum ServerListKind { music, movies, shows, mixed }
enum ServerListEdit { rename, delete, add, remove, move }
enum ServerMemberType { track, album, artist, movie, show, season, episode }

@immutable
class ServerList {   // value equality
  const ServerList({required this.id, required this.name, required this.kind,
    this.collection = false, this.edits = const {}, this.section, this.memberType});
  final String id; final String name; final ServerListKind kind;
  final bool collection; final Set<ServerListEdit> edits;  // empty: read-only
  final String? section;                 // Plex library key
  final ServerMemberType? memberType;    // what a collection holds; null = any
}

/// One entry of a list, in the server's order. [tracks] is empty when the
/// member has nothing playable; it is still a member.
class ServerListMember {
  const ServerListMember({required this.entryId, required this.itemId, required this.tracks});
  final String entryId; final String itemId; final List<TrackTags> tracks;
}

/// An item of the same server to add: its item id and TrackTags.ratingId.
typedef ServerItemRef = ({String itemId, String? ratingId});

abstract interface class HasServerPlaylists {
  Future<List<ServerList>> loadServerPlaylists();
  Future<List<ServerListMember>> loadMembers(ServerList list);
  Future<void> renameList(ServerList list, String name);
  Future<void> deleteList(ServerList list);
  Future<void> addToList(ServerList list, List<ServerItemRef> items);
  Future<void> removeFromList(ServerList list, List<ServerListMember> members);
  /// [before] is every member as last read; [after] the same in the new order.
  Future<void> reorderList(ServerList list, List<ServerListMember> before, List<ServerListMember> after);
}

/// Collections are used through the same methods, told apart by
/// [ServerList.collection].
abstract interface class HasServerCollections implements HasServerPlaylists {
  Future<List<ServerList>> loadServerCollections();
}

/// The one-at-a-time moves that turn [before] into [after] (lists of entry
/// ids): move [entryId] to [index], which is after [afterId] (null: first).
List<({String entryId, String? afterId, int index})> listMoves(List<String> before, List<String> after);
```
- Produces, in `source_exception.dart`: `class NotAllowedException extends SourceException` (same constructors as `SourceException`'s plain one).

- [ ] **Step 1: Write the failing test**

```dart
List<String> replay(List<String> from, List<({String entryId, String? afterId, int index})> moves) {
  final list = [...from];
  for (final move in moves) {
    list.remove(move.entryId);
    expect(move.index == 0 ? null : list[move.index - 1], move.afterId);
    list.insert(move.index, move.entryId);
  }
  return list;
}

test("listMoves turns one order into the other", () {
  for (final after in [["c", "a", "b", "d"], ["b", "c", "d", "a"], ["d", "c", "b", "a"]]) {
    expect(replay(["a", "b", "c", "d"], listMoves(["a", "b", "c", "d"], after)), after);
  }
});
test("listMoves does nothing for the same order", () {
  expect(listMoves(["a", "b"], ["a", "b"]), isEmpty);
});
test("moving one entry to the front is one move", () {
  expect(listMoves(["a", "b", "c"], ["c", "a", "b"]), [(entryId: "c", afterId: null, index: 0)]);
});
```

- [ ] **Step 2: Run** `cd packages/core/amped_media_source && flutter test test/server_list_test.dart`. Expected: FAIL, `listMoves` undefined.
- [ ] **Step 3: Implement the block above.** `listMoves` walks `after`, keeping a working copy of `before`, and records a move wherever position `i` differs.
- [ ] **Step 4: Run the test again.** Expected: PASS.
- [ ] **Step 5: Commit** `feat(media-source): describe server playlists and collections`

### Task 2: Plex playlists

**Files:**
- Create: `packages/core/amped_plex/lib/src/plex_lists.dart` (`part of "plex_client.dart"`, an extension on `PlexClient`)
- Modify: `plex_client.dart` (`_send` also accepts POST/DELETE answers), `plex_remote.dart`
- Test: `packages/core/amped_plex/test/plex_lists_test.dart`

**Interfaces:**
- Consumes: Task 1.
- Produces: `PlexRemote implements HasServerPlaylists`. `PlexClient` methods mirror the interface with an extra `String Function(String partKey)? pathOf` where tracks are built.

Behavior: `GET /playlists?playlistType=audio`. `smart` true (as `1`, `"1"` or `true`) gives `edits: {}`, else all five. Member `entryId` = `playlistItemID`, `itemId` = `ratingKey`, `tracks` = `_track(item)` or empty. Add, remove, move and rename and delete use the spec's Plex table; `machineIdentifier` from `GET /identity`; `after` is the preceding `playlistItemID`, omitted for first. Entry id for moves is `playlistItemID`.

- [ ] **Step 1: Write the failing tests** with a fake server like `plex_video_test.dart`, recording `"${request.method} ${request.uri.path}"` and the query. Fixtures: playlist `7` "Mix" (not smart), playlist `8` "Recent" (`smart: 1`); `/playlists/7/items` has `playlistItemID` 11 (ratingKey 1, with a part), 12 (ratingKey 2, no `Media`), 13 (ratingKey 3).

```dart
test("lists the music playlists, smart ones read-only", () async {
  final lists = await remote.loadServerPlaylists();
  expect(lists.map((l) => (l.id, l.name, l.edits.isEmpty)), [("7", "Mix", false), ("8", "Recent", true)]);
  expect(calls.single.query["playlistType"], "audio");
});
test("members keep the server's order, unplayable ones included", () async {
  final members = await remote.loadMembers(mix);
  expect(members.map((m) => m.entryId), ["11", "12", "13"]);
  expect(members[1].tracks, isEmpty);
});
test("add names the items by the server's uri", () async {
  await remote.addToList(mix, [(itemId: "/library/parts/4/1/f.mp3", ratingId: "4")]);
  expect(calls.last.line, "PUT /playlists/7/items");
  expect(calls.last.query["uri"], "server://abc/com.plexapp.plugins.library/library/metadata/4");
});
test("remove, reorder, rename and delete", () async {
  final members = await remote.loadMembers(mix);
  await remote.removeFromList(mix, [members[0]]);
  expect(calls.last.line, "DELETE /playlists/7/items/11");
  await remote.reorderList(mix, members, [members[2], members[0], members[1]]);
  expect(calls.last.line, "PUT /playlists/7/items/13/move");
  expect(calls.last.query.containsKey("after"), isFalse);
  await remote.renameList(mix, "New & improved");
  expect((calls.last.line, calls.last.query["title"]), ("PUT /playlists/7", "New & improved"));
  await remote.deleteList(mix);
  expect(calls.last.line, "DELETE /playlists/7");
});
test("a refused edit throws RemoteAuthException", () async {
  status = 403;
  expect(remote.deleteList(mix), throwsA(isA<RemoteAuthException>()));
});
```

- [ ] **Step 2: Run** `flutter test test/plex_lists_test.dart`. Expected: FAIL to compile.
- [ ] **Step 3: Implement.** An item with no `ratingId` cannot be added: throw `PlexException.problem(SourceProblem.notInLibrary)`.
- [ ] **Step 4: Run** `flutter test` in the package. Expected: PASS.
- [ ] **Step 5: Commit** `feat(plex): read and edit music playlists`

### Task 3: Plex collections

**Files:** as Task 2.

**Interfaces:**
- Produces: `PlexRemote implements HasServerCollections`.

Behavior: for each section of type `artist`, `movie`, `show`: `GET /library/sections/{key}/collections`. `kind` follows the section type; `section` is its key; `memberType` from the collection's `subtype`. Smart: `edits: {}`. Members: `GET /library/collections/{id}/children`, `entryId` = `itemId` = member `ratingKey`. Tracks per member: artist and show `/library/metadata/{rk}/allLeaves`; album and season `/library/metadata/{rk}/children`; track, movie, episode: the member itself. Video members are built with `_video`. Edits: the spec's table; rename is `PUT /library/sections/{section}/all?type=18&id={id}&title.value={name}&title.locked=1`; the first reorder sends `PUT /library/metadata/{id}/prefs?collectionSort=2`. `addToList` reads `/library/metadata/{ratingIds joined by ","}` and adds `grandparentRatingKey` (artist, show), `parentRatingKey` (album, season) or the item itself, each once; an item whose `librarySectionID` differs from `section` throws `PlexException.problem(SourceProblem.notInLibrary)` and nothing is added.

- [ ] **Step 1: Write the failing tests**

```dart
test("an artist collection expands to its artists' tracks", () async {
  final members = await remote.loadMembers(britpop); // memberType artist, members 100 and 200
  expect(members.map((m) => (m.entryId, m.tracks.length)), [("100", 2), ("200", 1)]);
});
test("adding a track adds its artist once", () async {
  await remote.addToList(britpop, [(itemId: "a", ratingId: "1"), (itemId: "b", ratingId: "2")]); // both by artist 300
  expect(calls.last.query["uri"], endsWith("/library/metadata/300"));
});
test("a track of another library is refused and nothing is added", () async {
  await expectLater(remote.addToList(britpop, [(itemId: "c", ratingId: "9")]), throwsA(isA<PlexException>()));
  expect(calls.where((c) => c.line.startsWith("PUT")), isEmpty);
});
test("reordering sets the custom sort first", () async {
  await remote.reorderList(britpop, members, members.reversed.toList());
  expect(calls.map((c) => c.line).where((l) => l.startsWith("PUT")), [
    "PUT /library/metadata/50/prefs",
    "PUT /library/collections/50/items/200/move",
  ]);
});
```
Also assert the lines for remove (`DELETE /library/collections/50/items/100`), rename and delete (`DELETE /library/collections/50`), and that a smart collection has no edits.

- [ ] **Step 2: Run them.** Expected: FAIL.
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run** `flutter test` in `amped_plex`. Expected: PASS.
- [ ] **Step 5: Commit** `feat(plex): read and edit collections`

Manual check, when a real server is available: collection rename, custom sort, reading members, and removing a playlist's last item.

### Task 4: Jellyfin playlists and collections

**Files:**
- Create: `packages/core/amped_jellyfin/lib/src/jellyfin_lists.dart` (part of the client)
- Modify: `jellyfin_client.dart` (`_request` accepts a POST with no body), `jellyfin_remote.dart`
- Test: `packages/core/amped_jellyfin/test/jellyfin_lists_test.dart`

**Interfaces:**
- Produces: `JellyfinRemote implements HasServerCollections`.

Behavior: playlists are `IncludeItemTypes=Playlist` with `MediaType == "Audio"`; all five edits (refusal is reported, spec "Where the servers differ"). Member `entryId` = `PlaylistItemId`, `itemId` = `Id`. Reorder sends `POST /Playlists/{id}/Items/{entryId}/Move/{index}` per `listMoves`. Collections are `IncludeItemTypes=BoxSet`; `edits: {rename, delete, add, remove}` (never `move`). `kind` from the member types: all audio/album/artist = music, all movies = movies, all series/season/episode = shows, else mixed; `memberType` only when all members share one. Tracks of containers: `ParentId={id}&Recursive=true&IncludeItemTypes=Audio,Episode`; artists use `ArtistIds={id}`. Collection rename: `GET /Users/{userId}/Items/{id}`, set `Name`, `POST /Items/{id}` with the whole map. Item ids sent to the server are `_idOf(itemId)`. Adding to a collection of one `memberType` adds `AlbumId`, `ArtistItems.first.Id`, `SeasonId` or `SeriesId` of each item.

- [ ] **Step 1: Write the failing tests** (fake server as `jellyfin_library_test.dart`; playlist `pl1` entries `e1,e2,e3`, box set `b1` of two albums)

```dart
test("lists audio playlists only", () async {
  expect((await remote.loadServerPlaylists()).map((l) => l.id), ["pl1"]);
});
test("removes by entry id and moves by index", () async {
  final members = await remote.loadMembers(playlist);
  await remote.removeFromList(playlist, [members[0], members[2]]);
  expect((calls.last.method, calls.last.uri.path), ("DELETE", "/Playlists/pl1/Items"));
  expect(calls.last.uri.queryParameters["entryIds"], "e1,e3");
  await remote.reorderList(playlist, members, [members[2], members[0], members[1]]);
  expect(calls.last.uri.path, "/Playlists/pl1/Items/e3/Move/0");
});
test("a collection has no move and expands its albums", () async {
  final box = (await remote.loadServerCollections()).single;
  expect((box.kind, box.memberType, box.edits.contains(ServerListEdit.move)), (ServerListKind.music, ServerMemberType.album, false));
  expect((await remote.loadMembers(box)).map((m) => m.tracks.length), [2, 1]);
});
test("renaming a collection posts the whole item", () async {
  await remote.renameList(box, "New");
  expect(jsonDecode(calls.last.body), containsPair("Overview", "kept"));
  expect(jsonDecode(calls.last.body), containsPair("Name", "New"));
});
```
Also assert add, delete (`DELETE /Items/{id}`), playlist rename (`POST /Playlists/pl1` with `{"Name": ...}`) and that a 403 throws `RemoteAuthException`.

- [ ] **Step 2: Run them.** Expected: FAIL.
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run** `flutter test` in the package. Expected: PASS.
- [ ] **Step 5: Commit** `feat(jellyfin): read and edit music playlists and collections`

### Task 5: Subsonic/Navidrome playlists

**Files:**
- Create: `packages/core/amped_subsonic/lib/src/subsonic_lists.dart` (part of the client)
- Modify: `subsonic_client.dart`, `subsonic_remote.dart`
- Test: `packages/core/amped_subsonic/test/subsonic_lists_test.dart`

**Interfaces:**
- Produces: `SubsonicRemote implements HasServerPlaylists`. `_get` takes `Map<String, Object>` (a `List<String>` value repeats the parameter); a private `_post` sends the same parameters as an `application/x-www-form-urlencoded` body.

Behavior: `readonly: true` gives `edits: {}`, else all five. `entryId` is the entry's position as read (`"0"`, `"1"`, ...), `itemId` the song id. `removeFromList` and `reorderList` first read the playlist again and throw `SubsonicException.problem(SourceProblem.notInLibrary)` if its song ids differ from those the given members came from; remove sends `songIndexToRemove` repeated; reorder `POST`s `createPlaylist` with `playlistId` and every `songId` in order. Error code 50 throws `NotAllowedException`.

- [ ] **Step 1: Write the failing tests** (songs `s1, s2, s1` in playlist `p1`)

```dart
test("a read-only playlist has no edits", () async {
  playlist["readonly"] = true;
  expect((await remote.loadServerPlaylists()).single.edits, isEmpty);
});
test("removes by position, so a repeated song loses one copy", () async {
  final members = await remote.loadMembers(list);
  await remote.removeFromList(list, [members[2]]);
  expect(calls.last.uri.queryParametersAll["songIndexToRemove"], ["2"]);
});
test("a playlist changed elsewhere is not touched", () async {
  final members = await remote.loadMembers(list);
  songs = ["s2"];
  await expectLater(remote.removeFromList(list, [members[0]]), throwsA(isA<SubsonicException>()));
  expect(calls.where((c) => c.uri.path.endsWith("updatePlaylist")), isEmpty);
});
test("reorder posts every song in the new order", () async {
  await remote.reorderList(list, members, [members[1], members[0], members[2]]);
  expect(calls.last.method, "POST");
  expect(Uri.splitQueryString(calls.last.body)["playlistId"], "p1");
  expect(RegExp("songId=(\\w+)").allMatches(calls.last.body).map((m) => m[1]), ["s2", "s1", "s1"]);
});
test("error 50 means not allowed", () async {
  errorCode = 50;
  expect(remote.deleteList(list), throwsA(isA<NotAllowedException>()));
});
```
Also assert rename (`updatePlaylist` with `name`), add (`songIdToAdd` repeated) and delete (`deletePlaylist?id=p1`).

- [ ] **Step 2: Run them.** Expected: FAIL.
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run** `flutter test` in the package. Expected: PASS.
- [ ] **Step 5: Commit** `feat(subsonic): read and edit playlists`

### Task 6: The ServerLists service

**Files:**
- Create: `packages/core/amped_library/lib/src/services/server_lists.dart`
- Modify: `library_source_manager.dart`, `amped_library.dart`
- Test: `packages/core/amped_library/test/server_lists_test.dart`

**Interfaces:**
- Consumes: Task 1.
- Produces:

```dart
typedef ServerListSource = ({String id, String name, RemoteSourceType type});
enum ServerListFailure { notAllowed, failed }

class ServerListState {
  final ServerListSource source; final ServerList list;
  final List<ServerListMember>? members;   // null until read
  final SourceFailure? error;
  String get key;                          // "$sourceId/p/$listId" or "$sourceId/c/$listId"
  List<TrackTags> get tracks;              // members' tracks, flattened
}

class ServerLists extends ChangeNotifier {
  ServerLists({
    required List<ServerListSource> Function() sources,
    required Future<T> Function<T>(String sourceId, Future<T> Function(RemoteLibrarySource) body) connect,
    void Function(List<TrackTags> tracks)? onTracks,
  });
  List<ServerListState> get playlists;     // by source, then name
  List<ServerListState> get collections;
  ServerListState? byKey(String key);
  Future<void> loadAll();                  // names, each source once
  Future<void> refresh(String sourceId);   // names again, members dropped, open ones re-read
  void drop(String sourceId);
  Future<void> open(String key);
  bool canAdd(String key, Iterable<String> locations);
  Future<ServerListFailure?> rename(String key, String name);
  Future<ServerListFailure?> delete(String key);
  Future<ServerListFailure?> add(String key, List<String> locations);
  // [indices] and [to] are positions in tracks
  Future<ServerListFailure?> remove(String key, List<int> indices);
  Future<ServerListFailure?> move(String key, List<int> indices, int to);
}
```
- `LibrarySourceManager.serverLists` (a `ServerLists`); `LibrarySourceManager.serverLists` is the only addition to the manager's surface.

Behavior: `canAdd` is true when the list edits `add`, every location parses to that source, and the item's media fits `list.kind`. Indices map to whole members: touching one track of an artist acts on the artist. Members with no tracks keep their place in `reorderList`'s `after`. Edits apply locally, call the server, then re-read the list; a `RemoteAuthException` or `NotAllowedException` returns `notAllowed`, anything else `failed`, and both re-read. A list that is gone on re-read after a remove is dropped with no failure. Each source has a generation counter: results from an older generation are discarded. `connect` throws `RemoteAuthException` without a saved login; loading failures are logged and never touch the source's `_Outage`. The manager calls `refresh(id)` after a successful `_open`, `_refresh` and `reload`, and `drop(id)` from `edit` and `remove`. Opening a movie or show list also calls `openVideos(sourceId)`.

- [ ] **Step 1: Write the failing tests** with a `FakeRemote implements RemoteLibrarySource, HasServerCollections` that records calls and can be told to throw or to wait on a `Completer`

```dart
test("loadAll reads names once per source and not their members", () async {
  await lists.loadAll();
  await lists.loadAll();
  expect(remote.calls, ["playlists", "collections"]);
  expect(lists.playlists.single.members, isNull);
});
test("an edit shows at once and is re-read when refused", () async {
  remote.refuse = true;
  final result = lists.rename(key, "New");
  expect(lists.byKey(key)!.list.name, "New");
  expect(await result, ServerListFailure.notAllowed);
  expect(lists.byKey(key)!.list.name, "Mix");
});
test("an unplayable member keeps its place when others move", () async {
  await lists.move(key, [1], 0);   // tracks: a, c; b has none
  expect(remote.lastAfter.map((m) => m.itemId), ["c", "a", "b"]);
});
test("removing one track of an artist removes the artist", () async {
  await lists.remove(artistsKey, [1]); // artist1 has tracks 0 and 1
  expect(remote.removed, ["artist1"]);
});
test("a playlist the server deleted with its last item leaves quietly", () async {
  remote.deleteWhenEmpty = true;
  expect(await lists.remove(key, [0]), isNull);
  expect(lists.byKey(key), isNull);
});
test("refresh re-reads the open list", () async {
  await lists.open(key);
  await lists.refresh("s1");
  expect(lists.byKey(key)!.members, isNotNull);
});
test("a load that outlives its source leaves nothing", () async {
  final loading = lists.loadAll();
  lists.drop("s1");
  remote.release();
  await loading;
  expect(lists.playlists, isEmpty);
});
test("canAdd refuses another server's track", () {
  expect(lists.canAdd(key, [SourceLocation.build("s1", "x")]), isTrue);
  expect(lists.canAdd(key, [SourceLocation.build("s2", "x")]), isFalse);
});
test("a refused edit does not sign the source out", () async {
  remote.refuse = true;
  await manager.serverLists.delete(key);
  expect(manager.needsLogin("s1"), isFalse);
});
```

- [ ] **Step 2: Run** `flutter test test/server_lists_test.dart`. Expected: FAIL to compile.
- [ ] **Step 3: Implement the service, then wire the manager** (`connect` wraps `_login`, `_connectionTo`, `_keepRefreshed` and `close`, as `similarTo` does).
- [ ] **Step 4: Run** `flutter test` in `amped_library`. Expected: PASS.
- [ ] **Step 5: Commit** `feat(library): hold and edit the servers' playlists and collections`

### Task 7: The Media Library shows the lists

**Files:**
- Create: `lib/src/screens/library_view_server_list_body.dart` (in `amped_library_browser`, as are the paths below)
- Modify: `packages/core/amped_library/lib/src/classes/library_sources.dart`, `library_view.dart`, `library_view_browser.dart`, `library_view_touch.dart`, `library_view_controls.dart`, `library_view_tracks.dart`, `library_view_keys.dart`, `classes/refresh_scope.dart`, `l10n/*.arb`
- Test: `test/server_lists_view_test.dart`

**Interfaces:**
- Produces in `amped_library`: `LibrarySource.serverList` (`String?`, the key); `LibrarySourceKind.collections`; `const collectionsSectionId = "collections"`; `const serverListSourcePrefix = "list:"`.
- Produces on `LibraryView`: `ServerLists? serverLists`; `ValueChanged<String>? onServerListMenu`; `void Function(String key, List<int> indices)? onRemoveFromServerList`; `void Function(String key, List<int> indices, int to)? onMoveInServerList`; `void Function(String key, List<String> paths)? onDropOnServerList`; `void Function(String key, List<int> indices, List<String> paths)? onServerListTrackMenu`.
- Changes: `int? playlistId` on `TrackList` and `TrackDrag` becomes `Object? listId` (an `int` for saved playlists, the key `String` for server ones).
- `class ServerListBody extends StatelessWidget { const ServerListBody({required LayoutHost host, required ServerListState state}); }`

Behavior: server playlists follow the saved ones in the Playlists section; collections have their own section after it, omitted when empty. Rows show the source type's icon, and " (server name)" when more than one server has lists; collections add their kind (music, movies, TV, mixed). With `touch`, only music playlists and music collections are listed. The view calls `serverLists.loadAll()` when first built and `open(key)` when one is picked. The body shows loading, the error, or the tracks; remove and reorder controls only when `edits` has them. Delete and Alt+Up/Down work as for saved playlists. Dragged tracks, and the touch bar's Add sheet, reach `onDropOnServerList` when `canAdd` is true; other rows do not accept the drag.

- [ ] **Step 1: Write the failing widget tests** (pump as `saved_playlists_test.dart` does, with a fake `ServerLists`)

```dart
testWidgets("server playlists follow the saved ones, collections have a section", ...);
  // find.text("Road trip") is above find.text("Late night"); find.text("Collections") findsOneWidget
testWidgets("picking a list shows its tracks in the server's order", ...);
testWidgets("Delete removes the picked entry from an editable list", ...); // onRemoveFromServerList called with [1]
testWidgets("Delete does nothing in a smart list", ...);
testWidgets("by touch, movie collections are left out", ...);
testWidgets("no collections, no section", ...);
```

- [ ] **Step 2: Run** `flutter test test/server_lists_view_test.dart`. Expected: FAIL.
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run** `flutter test` in the package. Expected: PASS, existing playlist tests included.
- [ ] **Step 5: Commit** `feat(library-browser): show server playlists and collections`

### Task 8: Menus

**Files:**
- Create: `packages/feature/amped_library_browser/lib/src/menus/server_list_menu.dart`
- Modify: `menus/library_menu.dart`, `amped_library_browser.dart`, `l10n/*.arb`
- Test: `packages/feature/amped_library_browser/test/library_menu_test.dart`

**Interfaces:**
- Produces on `LibraryMenuActions`: `ServerLists get serverLists; Future<void> openServerList(String key, {required bool play}); Future<void> renameServerList(String key); Future<void> deleteServerList(String key); Future<void> copyServerList(String key); Future<void> addToServerList(String key, List<String> paths);`
- `static List<NativeMenuItem> LibraryMenu.serverListContext(LibraryMenuActions shell, String key)`

Behavior: Play, Enqueue, separator, Rename (if `rename`), "Save a copy", separator, "Delete from server" (if `delete`). The "Add to playlist" submenu also lists server playlists and collections for which `canAdd` is true for the picked paths. For an artist, album or show collection, the track menu's remove item reads "Remove artist from collection" (album, show likewise).

- [ ] **Step 1: Write the failing tests**: an editable list offers Rename and Delete; a smart one offers neither but keeps "Save a copy"; "Add to playlist" omits another server's list; an artist collection's remove label.
- [ ] **Step 2: Run** `flutter test test/library_menu_test.dart`. Expected: FAIL.
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run** `flutter test` in the package. Expected: PASS. The app does not compile until Task 9 implements the new `LibraryMenuActions` members, so the root checks wait for it.
- [ ] **Step 5: Commit** `feat(library-browser): menus for server playlists and collections`

### Task 9: Desktop app

**Files:**
- Create: `lib/src/app/server_list_actions.dart`, `lib/src/dialogs/server_list_page.dart`
- Modify: `lib/src/app/{library_content,shell_library_menu_actions,amped_shell,dialog_requests,dialog_specs,amped_menus,menu_host}.dart`, `lib/src/common/amped_dialog.dart`, `packages/core/amped_l10n/lib/l10n/*.arb`
- Test: `test/server_list_actions_test.dart`; extend `test/registered_dialogs.dart`

**Interfaces:**
- Produces:

```dart
class ServerListActions {
  ServerListActions({required ServerLists lists, required SavedPlaylists saved,
    required Future<void> Function(List<String> paths, {required bool play}) open,
    required Future<String?> Function(String current) askName,
    required Future<bool> Function(String question) confirm,
    required void Function(String message) tell,
    required AppLocalizations Function() localizations});
  Future<void> openList(String key, {required bool play});
  Future<void> rename(String key);
  Future<void> delete(String key);        // confirms first
  Future<void> saveCopy(String key);      // saved playlist of the tracks, under an unused name
  Future<void> add(String key, List<String> paths);
  Future<void> remove(String key, List<int> indices);
  Future<void> move(String key, List<int> indices, int to);
}
// DialogRequests
Future<bool> promptServerList({required String message, String? confirmLabel}); // null label: OK only
```

Failure messages: `notAllowed` "{server} did not allow that change to {list}."; `failed` "Could not change {list} on {server}." Delete question: "Delete {list} from {server}? The media stays on the server."

- [ ] **Step 1: Write the failing tests**: delete cancelled leaves the list; confirmed calls `lists.delete`; a refused rename tells the `notAllowed` message; `saveCopy` of a list whose name a saved playlist has creates "Mix 2" with the tracks' paths in order; `saveCopy` of an unopened list opens it first.
- [ ] **Step 2: Run** `flutter test test/server_list_actions_test.dart`. Expected: FAIL.
- [ ] **Step 3: Implement the actions and dialog, then pass `serverLists` and the Task 7 callbacks to `LibraryView` in `library_content.dart`.** The playlist LIST button's menu (`AmpedMenus.playlistList`) lists server playlists after saved ones.
- [ ] **Step 4: Run** `flutter test` at the root and `dart run tool/ci/check_localizations.dart`. Expected: PASS.
- [ ] **Step 5: Commit** `feat(app): server playlists and collections on the desktop`

### Task 10: Phones and tablets

**Files:**
- Modify: `lib/src/mobile/{mobile_library_view,mobile_library_menus,mobile_playlists_page,mobile_services,mobile_shell}.dart`, `packages/core/amped_l10n/lib/l10n/*.arb`
- Test: `test/mobile/mobile_server_lists_test.dart`

**Interfaces:**
- Consumes: `ServerListActions` (Task 9), with `AlertDialog`s for `askName` and `confirm` and `shell.showMessage` for `tell`.
- Produces: `List<NativeMenuItem> serverListMenu(String key)` and `serverListTrackMenu(String key, List<int> indices, List<String> paths)` in `mobile_library_menus.dart`.

Behavior: the library view gets the same parameters as Task 9. The Playlists page lists server music playlists after saved ones, each with Add to playlist, Rename, Save a copy and Delete as `edits` allow. The "no sources and no playlists" empty state also counts server lists.

- [ ] **Step 1: Write the failing tests** (with `mobile_harness.dart`): the Playlists page shows a server playlist with the server's icon; a smart one has no Rename or Delete; Delete asks before calling the server.
- [ ] **Step 2: Run** `flutter test test/mobile/mobile_server_lists_test.dart`. Expected: FAIL.
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run** `flutter test`. Expected: PASS.
- [ ] **Step 5: Commit** `feat(mobile): server playlists and collections`

### Task 11: Docs and the full check

**Files:**
- Modify: `CHANGELOG.md`, `GLOSSARY.md`, `README.md`, the three server packages' `README.md`, `tool/ci/coverage_threshold.txt`

- [ ] **Step 1: Write** a changelog entry under Unreleased tagged `[all]`, in that group; GLOSSARY definitions for "collection" and "server playlist"; one line per README on what its lists support.
- [ ] **Step 2: Run** the commands of `AGENTS.md`: the three `tool/ci` checks, `flutter analyze` and `flutter test` in every package, and `dart run tool/ci/coverage.dart --check`. Expected: all pass.
- [ ] **Step 3: Commit** `docs: describe server playlists and collections`
