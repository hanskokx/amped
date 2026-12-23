# Network Share Media Sources Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add Samba and WebDAV shares as media sources through a guided, tested, step-by-step flow.

**Architecture:** Two new `RemoteSourceType`s share one `ShareSource` (`RemoteLibrarySource`) over the existing `RemoteFileSystem`. A UI-free `ShareProbe` runs the step tests; `ShareSetupBloc` and `ShareSetupPage` drive it. The player learns that a source location can resolve to a share URL, which goes through `RemoteFiles`.

**Tech Stack:** Flutter, `smb_connect` 0.0.9, `flutter_bloc`, `dart_mappable`.

**Spec:** `docs/superpowers/specs/2026-12-23-network-share-sources-design.md`

## Global Constraints

- Test timeout: 15 seconds for each step test.
- Samba port 445 only. Versions offered: Automatic (SMB 1 to 2.1) and SMB 1 only (`?smb=1` on the share URL).
- WebDAV: HTTPS on by default; a password with HTTPS off warns and does not block.
- No password in a stored config, a playlist or a log line.
- Not built: tag/cover reading while scanning, downloads, casting, watching the share.
- The branch is stacked on `feat/local-source-types` (d69dcfd); reuse its `FolderKind`, `pickFolderKind` and `folderTags`.
- A phone or tablet offers the kinds mixed, music, audiobooks and podcasts.
- American English; every user-facing string comes from an ARB catalog (`tool/ci/check_localizations.dart`).
- Features do not depend on features; protocol code stays in `amped_library`.
- After every `@MappableClass` change: `dart run build_runner build --workspace`.
- Before every commit: `dart format lib test tool && dart fix --apply && flutter analyze` (also format the touched `packages/*`).
- Coverage stays at or above `tool/ci/coverage_threshold.txt`; raise it if tests raise coverage.
- Worktree: set up pubspec overrides before `pub get` or tests, so they build this checkout and not the main one.

## Review Focus

1. A pasted address (`smb://nas/Music`, `\\nas\Music`, `https://nas:8443/dav/`, spaces around it) is taken apart, not used as a host name. Task 1.
2. A password or name containing `@ : / # ? %` or non-ASCII signs in as typed. Task 1.
3. Folders and files with spaces, `#`, `?`, `%` are listed and play. Task 3.
4. A huge share does not stall the last step: after 15 s it says it could not check, and still adds. Task 2.
5. A guest source on a server that later demands a login shows the source's error in the library, and playing one of its items asks for the login. Task 3.

## Files

| File | Holds |
|---|---|
| `amped_library/lib/src/remote/share_address.dart` | parsing typed addresses, building share URLs |
| `amped_library/lib/src/remote/share_probe.dart` | the four step tests |
| `amped_library/lib/src/remote/share_source.dart` | `ShareSource` |
| `amped_remote_sources/lib/src/bloc/share_setup_{bloc,event,state}.dart` | flow state |
| `amped_remote_sources/lib/src/screens/share_setup_page.dart` | the flow's page |
| `amped_remote_sources/lib/src/widgets/share_folder_browser.dart` | folder step |

---

### Task 1: Share addresses

**Files:**
- Create: `packages/core/amped_library/lib/src/remote/share_address.dart`
- Modify: `remote/remote_location.dart`, `remote/smb_file_system.dart`, `lib/amped_library.dart`
- Test: `packages/core/amped_library/test/share_address_test.dart`

**Interfaces:**
- Produces:
  - `typedef ShareAddress = ({String host, int? port, List<String> path, bool? secure});`
  - `ShareAddress parseShareAddress(String typed)` (`secure` is null unless a scheme said)
  - `String shareUrl({required RemoteScheme scheme, required String host, int? port, List<String> path = const [], bool secure = true, bool smb1Only = false})`, without credentials
  - `bool RemoteLocation.smb1Only`

- [ ] **Step 1: Write the failing tests**

```dart
test("pasted addresses are taken apart", () {
  expect(parseShareAddress(r" \\nas\Music\Jazz ").path, ["Music", "Jazz"]);
  expect(parseShareAddress("smb://nas/Music").host, "nas");
  final dav = parseShareAddress("https://nas:8443/dav/files/");
  expect((dav.host, dav.port, dav.secure), ("nas", 8443, true));
  expect(dav.path, ["dav", "files"]);
  expect(parseShareAddress("nas.local").secure, isNull);
  expect(parseShareAddress("   ").host, "");
});
test("built URLs round-trip names and logins with reserved signs", () {
  final url = shareUrl(scheme: RemoteScheme.smb, host: "nas",
      path: ["My Music", "#1 ?%"], smb1Only: true);
  final location = RemoteLocation.tryParse(url)!.withLogin("DOM;añ@n", "p:@/#?%");
  expect(location.segments, ["My Music", "#1 ?%"]);
  expect((location.domain, location.userName, location.password),
      ("DOM", "añ@n", "p:@/#?%"));
  expect(location.smb1Only, isTrue);
});
test("webdav is webdavs unless HTTPS is off", () {
  expect(shareUrl(scheme: RemoteScheme.webdav, host: "nas"), "webdavs://nas");
  expect(shareUrl(scheme: RemoteScheme.webdav, host: "nas", secure: false),
      "webdav://nas");
});
```

- [ ] **Step 2:** `flutter test packages/core/amped_library/test/share_address_test.dart` — FAIL, not defined.
- [ ] **Step 3:** Implement the three. In `SmbFileSystem.connect` pass `forceSmb1: location.smb1Only`; in `SmbFileSystem.list` throw `RemoteFileException.problem(SourceProblem.fileNotFound, subject: path)` when the folder does not exist.
- [ ] **Step 4:** Same command — PASS.
- [ ] **Step 5:** Commit `feat(library): share addresses and the SMB 1 option`.

### Task 2: `ShareProbe`

**Files:**
- Create: `packages/core/amped_library/lib/src/remote/share_probe.dart`; export it
- Test: `packages/core/amped_library/test/share_probe_test.dart` (a fake `RemoteFileSystem` over a `Map<String, List<RemoteEntry>>`)

**Interfaces:**
- Consumes: `RemoteLocation`, `RemoteFileSystemFactory`, `MediaFiles.isPlayable`
- Produces:

```dart
enum ShareStep { server, signIn, folder, contents }
enum ShareProblem { hostNotFound, unreachable, timedOut, badCertificate,
  loginRefused, guestRefused, noCommonVersion, folderNotFound, other }
class ShareFailure implements Exception {
  const ShareFailure(this.step, this.problem, [this.detail = ""]);
}
typedef PortOpener = Future<void> Function(String host, int port, Duration timeout);
class ShareProbe {
  ShareProbe({Map<RemoteScheme, RemoteFileSystemFactory>? factories,
      PortOpener? open, Duration timeout = const Duration(seconds: 15)});
  Future<void> reach(RemoteLocation location);
  /// The folder names at [location]; null when a Samba server will not list its shares.
  Future<List<String>?> signIn(RemoteLocation location);
  /// Subfolder names of [location], sorted without regard to case.
  Future<List<String>> folders(RemoteLocation location);
  /// Whether there is a file [kind] takes; null when the time ran out first.
  Future<bool?> hasPlayable(RemoteLocation location, FolderKind kind);
}
```

- [ ] **Step 1: Write the failing tests**, one per line:
  - `reach` opens port 445 for smb, 443 for webdavs, 80 for webdav, and the given port when there is one.
  - A `SocketException("Failed host lookup")` is `hostNotFound`; any other `SocketException` is `unreachable`; a `TimeoutException` or a never-completing opener is `timedOut`.
  - `signIn` calls the factory with the location's login; `RemoteAuthException` is `loginRefused` with a user and `guestRefused` without; `HandshakeException` is `badCertificate`; `SmbConnectException` or a thrown `"Can't connect to nas"` is `noCommonVersion`.
  - Samba: factory succeeds, `list("/")` throws → `signIn` returns null. WebDAV: `list` throws `HttpException("HTTP 404")` → `ShareFailure(signIn, folderNotFound)`.
  - `signIn` and `folders` omit files and names ending in `$`.
  - `folders` on a missing folder is `ShareFailure(folder, folderNotFound)`.
  - `hasPlayable` counts only video for `movies` and `shows`, only audio for `audiobooks`, `podcasts` and `music`.
  - `hasPlayable` is true at the first playable file (the fake records that later folders are not listed), false for a tree with none, null when the fake never answers within a 50 ms timeout.
  - Every opened file system is closed, after failures too.
- [ ] **Step 2:** `flutter test packages/core/amped_library/test/share_probe_test.dart` — FAIL.
- [ ] **Step 3:** Implement. `hasPlayable` searches breadth first, depth limit 16.
- [ ] **Step 4:** PASS.
- [ ] **Step 5:** Commit `feat(library): test a network share step by step`.

### Task 3: `ShareSource` and the two source types

**Files:**
- Create: `packages/core/amped_library/lib/src/remote/share_source.dart`
- Modify: `classes/remote_source_type.dart` (`smb`, `webdav`), `widgets/source_type_icon.dart` (`Icons.folder_shared_outlined`, `Icons.cloud_queue`), `services/library_source_manager.dart`, `amped_remote_sources/.../widgets/remote_source_card.dart`, `amped_l10n/lib/l10n/app_en.arb` (`libraryTypeSamba` "Samba share", `libraryDescribeSamba`, `libraryDescribeWebDav`; "WebDAV" is a literal product name)
- Test: `amped_library/test/share_source_test.dart`, `amped_library/test/share_source_manager_test.dart`, `amped_remote_sources/test/remote_source_card_test.dart`

**Interfaces:**
- Consumes: Task 1; `SourceConnection`, `SourceLocation.build`, `MediaFiles`
- Produces:
  - `class ShareSource extends RemoteLibrarySource implements HasBooks { ShareSource(SourceConnection connection, String password, {FolderKind kind = FolderKind.mixed, Map<RemoteScheme, RemoteFileSystemFactory>? factories}); String Function(int season) seasonLabel; }`
  - `FolderKind RemoteSourceConfig.kind` (JSON `"kind"`, absent means mixed); `copyWith({FolderKind? kind})`; `LibrarySourceManager.edit(..., FolderKind? kind)` reads the source again when it changes
  - `Future<RemoteSourceConfig> LibrarySourceManager.addShare({required RemoteSourceType type, required String name, required String url, required String user, required String password, FolderKind kind = FolderKind.mixed, SourceSettings? settings})`
  - `Future<String?> LibrarySourceManager.shareUrl(String location)`: the share URL with login for a share source's item, else null

- [ ] **Step 1: Write the failing tests**

```dart
test("tracks are named from their folders, ids are paths below the source", () async {
  // share tree: /Music/Miles Davis/Kind of Blue/01 So What.mp3, cover.jpg, /Music/#1 ?%/a b.flac
  final tracks = await loaded(url: "smb://nas/Music");
  final track = tracks.first;
  expect((track.artist, track.album, track.title),
      ("Miles Davis", "Kind of Blue", "01 So What"));
  expect(SourceLocation.parse(track.path)!.itemId,
      "Miles Davis/Kind of Blue/01 So What.mp3");
  expect(tracks.length, 2);
});
test("streamUrl carries the login and keeps reserved signs", () async {
  final url = await source.streamUrl("#1 ?%/a b.flac");
  final location = RemoteLocation.tryParse(url as String)!;
  expect(location.segments, ["Music", "#1 ?%", "a b.flac"]);
  expect((location.user, location.password), ("ann", "p@ss"));
});
```

  Also: a file directly in the folder has no artist or album, one level down has an album only; `loadVideos` adds only `MediaFiles.isVideo` files and `load` only `isAudio`; an unreadable subfolder is skipped while an unreadable root throws; a guest's `streamUrl` has no user info; `check` throws `RemoteAuthException` once when a guest is refused (the factory is called once); the file system is closed after each call.

  Manager tests: `addShare` saves the URL without credentials and the password in the credential store; adds nothing when `check` throws; an empty name becomes the last folder or the host; `restore` brings the source back; `shareUrl` is null for a Plex source and for a downloaded or unknown location; `canDownload` is false for a share item; `remove` forgets the login.

  Kind tests (`share_source_test.dart` and `share_source_manager_test.dart`):
  - `load` adds audio for mixed, music and podcasts and nothing for the others; `loadBooks` adds audio only for audiobooks; `loadVideos` adds video only for mixed, movies and shows.
  - Audiobooks, podcasts, movies and shows are named as `folderTags` names them, with `seasonLabel` for a season without a folder; a mixed video has a title and no artist or album.
  - `sections()`: a music share is under remote sources; an audiobooks share only under audiobooks (`isBook` true); a podcasts share only under podcasts (`isPodcast` true); a movies or shows share only under videos, listed even before it was read. The source-type tests `_isPodcast` and `audiobookshelf` become tests of the config.
  - Changing the kind with `edit` clears and reloads; `restore` keeps it.

  Card test: the card of `smb://nas/Music?smb=1` shows `smb://nas/Music`.

- [ ] **Step 2:** `flutter test packages/core/amped_library packages/feature/amped_remote_sources/test/remote_source_card_test.dart` — FAIL.
- [ ] **Step 3:** Implement; `createRemote` maps both types to `ShareSource`; `_normalizeServer` returns share URLs trimmed. `flutter analyze` names every other switch to complete.
- [ ] **Step 4:** PASS, and `flutter analyze` clean.
- [ ] **Step 5:** Commit `feat(library): Samba and WebDAV shares as media sources`.

### Task 4: Playing from a share source

**Files:**
- Modify: `amped_media_source/lib/src/source_location.dart`, `lib/src/player/player_state.dart`, `lib/src/app/amped_shell.dart` and `lib/src/mobile/mobile_playback_sources.dart` (set the resolver), `lib/src/app/cast_playback.dart`
- Test: `test/player_state_playback_test.dart`, `test/cast_playback_test.dart`

**Interfaces:**
- Consumes: `LibrarySourceManager.shareUrl`, `RemoteFiles.fetch` / `stream` / `isRemote`
- Produces: `static Future<String?> Function(String location)? SourceLocation.shareResolver;`

- [ ] **Step 1: Write the failing tests** (fake `RemoteFiles` and engines, `shareResolver` returning `smb://ann:pw@nas/Music/a.mp3`):
  - Playing a share source's audio calls `fetch` with that URL and hands the engine the local file.
  - Its video, and an `.m4a` item, call `stream` and hand the video engine the served address.
  - A resolver returning null leaves the location as it is (the engine resolves it, as today).
  - A fetch that throws skips to the next entry, and no log line contains `pw`.
  - Casting a share item gives the device no address.
- [ ] **Step 2:** `flutter test test/player_state_playback_test.dart test/cast_playback_test.dart` — FAIL.
- [ ] **Step 3:** In `playIndex`, take `final share = await SourceLocation.shareResolver?.call(entry.location);` once and use `share ?? entry.location` wherever a path on a share is looked at (remote checks, `needsDecoder`, subtitles). The entry keeps its source location.
- [ ] **Step 4:** PASS.
- [ ] **Step 5:** Commit `feat(player): play from network share sources`.

### Task 5: `ShareSetupBloc`

**Files:**
- Create: `amped_remote_sources/lib/src/bloc/share_setup_bloc.dart`, `share_setup_event.dart`, `share_setup_state.dart`
- Modify: `api/remote_sources_api.dart` (`AddShare extends SourceSave`; editing uses `EditSource`, whose `server` is the new URL)
- Test: `amped_remote_sources/test/share_setup_bloc_test.dart`

**Interfaces:**
- Consumes: Tasks 1 to 3
- Produces:
  - `enum SetupStep { server, signIn, folder, finish }`
  - `ShareForm` (mappable): `host, port (String), https = true, smb1Only = false, guest = true, user, domain, password, path (List<String>), name, kind = FolderKind.mixed`
  - events `ShareSetupChanged(ShareForm)`, `ShareSetupNext()`, `ShareSetupBack()`, `ShareSetupFolderOpened(List<String> path)`, `ShareSetupSaved(SourceSettings)`
  - state: `step, form, busy, failure (ShareFailure?), folders (List<String>?), playable (bool?), saved, saveError (SourceFailure?)`
  - `ShareSetupBloc(RemoteSourcesApi api, ShareProbe probe, {required RemoteSourceType type, RemoteSourceConfig? editing})`

- [ ] **Step 1: Write the failing tests:**
  - `Next` with an empty host does nothing; each passing test moves one step; a failing one stays and sets `failure`.
  - A pasted `smb://nas/Music` in host leaves `host == "nas"`, `path == ["Music"]`; a pasted `http://` address turns `https` off.
  - Changing the host clears `failure` and `folders` and returns the flow to `server`; changing only `name` clears nothing.
  - `Next` while busy is ignored.
  - Opening a folder lists it; a listing failure keeps the previous list and sets `failure`.
  - Entering `finish` prefills `name` from the last folder (host when none) and sets `playable`.
  - Changing `kind` on the finish step searches again and updates `playable`; `AddShare` and `EditSource` carry the kind.
  - Saving sends `AddShare` with the URL free of credentials and `user == "DOM;ann"`; a failure sets `saveError`.
  - Editing: fields come from the config; an empty password tests with the saved one and saves `password: null`.
- [ ] **Step 2:** `flutter test packages/feature/amped_remote_sources/test/share_setup_bloc_test.dart` — FAIL.
- [ ] **Step 3:** Implement. Editing reads the saved password through a new `Future<String?> LibrarySourceManager.savedPassword(String id)`, exposed on the api.
- [ ] **Step 4:** PASS.
- [ ] **Step 5:** Commit `feat(remote-sources): state of the share setup flow`.

### Task 6: The setup page

**Files:**
- Create: `screens/share_setup_page.dart`, `widgets/share_folder_browser.dart`
- Modify: `screens/library_preferences_page.dart` (show `ShareSetupPage` in place of `SourceForm` for `smb`/`webdav`, adding and editing), `lib/l10n/remote_sources_en.arb` (run `flutter gen-l10n` in the package)
- Test: `amped_remote_sources/test/share_setup_page_test.dart`, `library_page_test.dart`

**Interfaces:**
- Consumes: Task 5; `PreferencesSubpageHeader`, `SourcePanel`, `SourceSettingsSection`, `RemoveSourceButton`
- Produces: `ShareSetupPage({required LibrarySourceManager sources, required RemoteSourceType type, required VoidCallback onDone, VoidCallback? onBack, RemoteSourceConfig? editing, bool showBack = true, @visibleForTesting RemoteSourcesApi? api, @visibleForTesting ShareProbe? probe})`

- [ ] **Step 1: Write the failing widget tests:**
  - For each of Samba and WebDAV: fill all four steps against fakes and save; the source appears in `sources.remotes`, and `onDone` is called.
  - A failing server test shows that step's message and the system's detail, and stays.
  - WebDAV with a password and HTTPS off shows the unencrypted warning; `Next` still works.
  - A Samba server that will not list shares shows the field to type a path.
  - `playable == false` shows "nothing playable" and `null` shows "could not check"; both can still be added.
  - The finish step shows the chosen kind; tapping it opens `pickFolderKind`, with all kinds on desktop and the four audio-capable ones on a phone.
  - While a test runs the fields are disabled and a spinner shows.
  - A 360 px wide screen lays out without overflow.
  - `library_page_test`: picking "Samba share" opens `ShareSetupPage`; editing a share source does too, with the remove button.
- [ ] **Step 2:** `flutter test packages/feature/amped_remote_sources` — FAIL.
- [ ] **Step 3:** Implement. Back goes one step, then leaves the page; no method returns a widget (`tool/ci/check_widget_methods.dart`).
- [ ] **Step 4:** PASS; `dart run tool/ci/check_localizations.dart` and `dart tool/ci/check_widget_methods.dart` pass.
- [ ] **Step 5:** Commit `feat(remote-sources): guided setup for Samba and WebDAV shares`.

### Task 7: Docs, changelog, final checks

**Files:** `README.md`, `GLOSSARY.md` ("Share source"), `CHANGELOG.md`, `docs/features.md` / `docs/architecture.md` where source types are listed

- [ ] **Step 1:** Write the docs. Changelog, at the end of the `[all]` group: `- [all] Add a Samba or WebDAV share as a media source, with a step-by-step setup that tests the connection as you go.`
- [ ] **Step 2:** Run `dart run tool/ci/check_dependencies.dart`, `dart run tool/ci/check_localizations.dart`, `dart tool/ci/check_widget_methods.dart`, `flutter analyze`, `flutter test` — all pass; compare coverage with the floor.
- [ ] **Step 3:** Build the macOS app under a temporary bundle ID, set `amped.migratedBundleId` before first launch, and add a real or local test share of each protocol; play a track and a video. Say plainly if no server was available.
- [ ] **Step 4:** Commit `docs: network share media sources`.
