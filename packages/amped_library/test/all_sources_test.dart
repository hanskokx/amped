import "package:amped_library/amped_library.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter_test/flutter_test.dart";

class _Remote extends RemoteLibrarySource {
  _Remote(this.sourceId, this.titles);

  final String sourceId;
  final List<String> titles;

  @override
  Future<void> check() async {}

  @override
  Future<void> load(
    void Function(List<TrackTags> tracks) add,
    bool Function() isCancelled,
  ) async => add([
    for (final title in titles)
      TrackTags(
        SourceLocation.build(sourceId, title),
        title: title,
        artist: "Artist",
        album: "Album",
      ),
  ]);

  @override
  String streamUrl(String id) => "http://x/$id";

  @override
  void close() {}
}

class _Credentials implements RemoteCredentialStore {
  final Map<String, RemoteLogin> logins = {};

  @override
  Future<RemoteLogin?> read(String server) async => logins[server];

  @override
  Future<void> write(String server, RemoteLogin login) async =>
      logins[server] = login;

  @override
  Future<void> delete(String server) async => logins.remove(server);
}

void main() {
  late LibrarySourceManager manager;

  setUp(() {
    manager = LibrarySourceManager(
      store: MemoryKeyValueStore(),
      local: MediaLibrary(readTags: (files) async => const []),
      credentials: _Credentials(),
      remoteFactory: (config, password) => _Remote(config.id, [
        "Shared",
        if (config.name == "One") "Only one" else "Only two",
      ]),
    );
  });
  tearDown(() => manager.dispose());

  test("sources that have the same song are combined under All", () async {
    final one = await manager.addNavidrome(
      name: "One",
      server: "a.local",
      user: "u",
      password: "p",
    );
    final two = await manager.addNavidrome(
      name: "Two",
      server: "b.local",
      user: "u",
      password: "p",
    );
    final sections = manager.sections(localLabel: "L");
    final all = sections.first.sources.firstWhere(
      (s) => s.id == LibrarySourceManager.allMusicSourceId,
    );
    all.onOpen!();
    await manager.open(one.id);
    await manager.open(two.id);
    await Future<void>.delayed(const Duration(milliseconds: 800));

    expect(manager.allMusic.tracks, hasLength(3));
    final shared = manager.allMusic.tracks.firstWhere(
      (t) => t.title == "Shared",
    );
    final item = manager.combinedItemAt(shared.path)!;
    expect(item.hasChoice, isTrue);
    expect(item.variants, hasLength(2));
    expect(manager.combinedItemAt("nowhere"), isNull);

    // The user is asked which copy to take, and the answer decides.
    final asked = <int>[];
    final chooser = manager.sourceChooser((request) async {
      asked.add(request.remaining);
      return ChosenSource(request.options.last.sourceId);
    });
    final paths = await chooser.resolve([shared.path]);
    expect(asked, [0]);
    expect(paths, [item.variants.last.path]);

    // Cancelling the question cancels the action.
    final cancelled = manager.sourceChooser((request) async => null);
    expect(await cancelled.resolve([shared.path]), isNull);
  });

  test("play counts are kept for the lists", () async {
    final stats = PlayStats(() => MemoryTagCache());
    final at = DateTime(2026, 1, 1);
    await stats.record("a", PlayKind.music, title: "A", at: at);
    await stats.record(
      "b",
      PlayKind.music,
      title: "B",
      at: at.add(const Duration(days: 1)),
    );
    expect(stats.recentlyPlayed(PlayKind.music).first.label, "B");
    stats.dispose();
    await stats.record("c", PlayKind.music);
    expect(stats.playsOf("c"), 1);
  });

  test("a play count that cannot be kept is still counted", () async {
    final stats = PlayStats(() => throw StateError("no store"));
    await stats.record("a", PlayKind.music);
    expect(stats.playsOf("a"), 1);
    await stats.load();
  });
}
