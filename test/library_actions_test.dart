import "dart:io";

import "package:amped/src/app/dialog_requests.dart";
import "package:amped/src/app/file_actions.dart";
import "package:amped/src/app/library_actions.dart";
import "package:amped/src/player/player_assembly.dart";
import "package:amped/src/player/player_state.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_playlist/amped_playlist.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter/services.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

import "shell_fakes.dart";

/// The clear-library question, answered with [answer] and remembered by what
/// it was asked about.
class _Requests implements DialogRequests {
  final List<bool> askedWatchFolders = [];
  bool answer = true;

  @override
  Future<bool> promptClearLibrary({required bool watchFolders}) async {
    askedWatchFolders.add(watchFolders);
    return answer;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel("test/library_actions");
  late Directory dir;
  late PlayerState player;
  late SavedPlaylists saved;
  late _Requests requests;
  late LibraryActions actions;
  Object? Function(MethodCall call) reply = (_) => null;

  setUp(() async {
    dir = Directory.systemTemp.createTempSync("library_actions");
    reply = (_) => null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async => reply(call));
    final store = MemoryKeyValueStore();
    final cache = await SqliteTagCache.open("${dir.path}/tags.sqlite");
    player = PlayerAssembly.create(
      store: store,
      engine: QuietEngine(),
      playlist: Playlist()..tagCache = cache,
    );
    saved = SavedPlaylists();
    await saved.open(cache);
    final localizations = lookupAppLocalizations(const Locale("en"));
    final files = FileActions(
      player: player,
      store: store,
      localizations: localizations,
      channel: channel,
      owner: () => null,
      installSkin: (path) async {},
      addPreset: (path) async {},
      viaChannel: true,
    );
    final library = MediaLibrary();
    requests = _Requests();
    actions = LibraryActions(
      player: player,
      localizations: localizations,
      files: files,
      requests: requests,
      library: library,
      videoLibrary: MediaLibrary(),
      savedPlaylists: saved,
      watchFolders: WatchFolders(library: library, store: store),
    );
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);

    dir.deleteSync(recursive: true);
  });

  test("the current playlist is saved under the name asked for", () async {
    await player.playlist.add(["http://a.example/1", "http://a.example/2"]);
    reply = (_) => "Road trip";
    await actions.saveCurrentPlaylistToLibrary();
    expect(saved.playlists.single.name, "Road trip");
    expect(saved.playlists.single.items, hasLength(2));
  });

  test("an empty playlist, or a cancelled name, saves nothing", () async {
    reply = (_) => "Nope";
    await actions.saveCurrentPlaylistToLibrary();
    await player.playlist.add(["http://a.example/1"]);
    reply = (_) => null;
    await actions.saveCurrentPlaylistToLibrary();
    expect(saved.playlists, isEmpty);
  });

  test("a new playlist is created, or none when cancelled", () async {
    reply = (_) => null;
    expect(await actions.newSavedPlaylist(), isNull);
    reply = (_) => "Mix";
    final made = await actions.newSavedPlaylist();
    expect(made!.name, "Mix");
  });

  test("a playlist is copied, renamed and deleted", () async {
    reply = (_) => "Mix";
    final made = (await actions.newSavedPlaylist())!;
    await actions.duplicateSavedPlaylist(made.id);
    expect(saved.playlists.map((p) => p.name), ["Mix", "Mix copy"]);
    await actions.duplicateSavedPlaylist(9999);

    reply = (_) => "Renamed";
    await actions.renameSavedPlaylist(made.id);
    await actions.renameSavedPlaylist(9999);
    expect(saved.byId(made.id)!.name, "Renamed");
    reply = (_) => null;
    await actions.renameSavedPlaylist(made.id);
    expect(saved.byId(made.id)!.name, "Renamed");

    await actions.deleteSavedPlaylist(made.id);
    expect(saved.byId(made.id), isNull);
  });

  test("files go to an existing playlist or to a new one", () async {
    reply = (_) => "Mix";
    final made = (await actions.newSavedPlaylist())!;
    await actions.addToSavedPlaylist(made.id, ["/a.mp3"]);
    expect(saved.byId(made.id)!.items.single.location, "/a.mp3");
    reply = (_) => "Fresh";
    await actions.addToSavedPlaylist(null, ["/b.mp3"]);
    expect(saved.playlists.last.name, "Fresh");
  });

  test("a saved playlist is opened into the player", () async {
    final track = (File("${dir.path}/a.mp3")..createSync()).path;
    reply = (_) => "Mix";
    final made = (await actions.newSavedPlaylist(
      items: [SavedPlaylistItem(track)],
    ))!;
    await actions.openSavedPlaylist(made.id, play: false);
    expect(player.playlist.entries.single.location, track);
    await actions.openSavedPlaylist(9999, play: false);
  });

  test("the playlist's local files go to the library", () async {
    await player.playlist.add(["http://a.example/1"]);
    await actions.addPlaylistToLibrary();
    expect(actions.library.isEmpty, isTrue);
  });

  test("a saved playlist is exported through the save panel", () async {
    reply = (call) => call.method == "promptText"
        ? "Mix"
        : {"path": "${dir.path}/Mix.m3u8", "format": 2};
    final made = (await actions.newSavedPlaylist(
      items: [const SavedPlaylistItem("/a.mp3")],
    ))!;
    await actions.exportSavedPlaylist(made.id);
    expect(File("${dir.path}/Mix.m3u8").existsSync(), isTrue);
    await actions.exportSavedPlaylist(9999);
    reply = (_) => null;
    await actions.exportSavedPlaylist(made.id);
  });

  test("playlist files are imported", () async {
    final list = File("${dir.path}/Mine.m3u")..writeAsStringSync("/a.mp3\n");
    reply = (_) => [list.path];
    await actions.importPlaylists();
    expect(saved.playlists, hasLength(1));
  });

  test("a folder is picked to watch, or to add to the library", () async {
    final folder = Directory("${dir.path}/music")..createSync();
    reply = (_) => [folder.path];
    await actions.addWatchFolder();
    await actions.addToLibrary();
    reply = (_) => <String>[];
    await actions.addToLibrary();
  });

  test("Clear Library empties it once the question is answered yes", () async {
    actions.library.replaceWith([const TrackTags("/a.mp3")]);
    requests.answer = true;
    await actions.clearLibrary();
    expect(requests.askedWatchFolders, [false]);
    expect(actions.library.isEmpty, isTrue);
  });

  test("a kept library stays, and watched folders are mentioned", () async {
    final folder = Directory("${dir.path}/watched")..createSync();
    await actions.watchFolders.add(folder.path);
    actions.library.replaceWith([const TrackTags("/a.mp3")]);
    requests.answer = false;
    await actions.clearLibrary();
    expect(requests.askedWatchFolders, [true]);
    expect(actions.library.isEmpty, isFalse);
  });
}
