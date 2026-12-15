import "package:amped_library/amped_library.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter_test/flutter_test.dart";

class _Rated extends RemoteLibrarySource implements StoresRatings {
  _Rated({this.failRatings = false});

  final bool failRatings;
  String sourceId = "";
  final List<(String, int, String?)> rated = [];

  @override
  Future<void> check() async {}

  @override
  Future<void> load(
    void Function(List<TrackTags> tracks) add,
    bool Function() isCancelled,
  ) async => add([
    TrackTags(
      SourceLocation.build(sourceId, "s1"),
      title: "One",
      rating: 2,
      ratingId: "r1",
    ),
    TrackTags(SourceLocation.build(sourceId, "s2"), title: "Two"),
  ]);

  @override
  String streamUrl(String id) => "http://x/$id";

  @override
  Future<void> setRating(String id, int stars, {String? ratingId}) async {
    if (failRatings) throw StateError("refused");
    rated.add((id, stars, ratingId));
  }

  @override
  void close() {}
}

class _Store implements RemoteCredentialStore {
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
  late _Store store;
  late LibrarySourceManager manager;
  late _Rated remote;
  late String id;

  Future<void> setUpManager({bool fail = false}) async {
    store = _Store();
    remote = _Rated(failRatings: fail);
    manager = LibrarySourceManager(
      store: MemoryKeyValueStore(),
      local: MediaLibrary(readTags: (files) async => const []),
      credentials: store,
      remoteFactory: (config, password) => remote..sourceId = config.id,
    );
    final config = await manager.addNavidrome(
      name: "Server",
      server: "http://x",
      user: "u",
      password: "p",
    );
    id = config.id;
  }

  tearDown(() => manager.dispose());

  String location(String item) => SourceLocation.build(id, item);

  test("ratings of a server are shown and sent to it", () async {
    await setUpManager();
    await manager.open(id);
    expect(manager.typeOf(id), RemoteSourceType.navidrome);
    expect(manager.typeOf("nothing"), isNull);
    expect(manager.isLoading(id), isFalse);
    expect(manager.isLoading("nothing"), isFalse);
    expect(manager.hasPodcastSource, isFalse);

    expect(manager.keepsRatings(location("s1")), isTrue);
    expect(manager.keepsRatings("/local.mp3"), isFalse);
    expect(manager.ratingOf(location("s1")), 2);
    expect(manager.ratingOf("/local.mp3"), 0);
    expect(manager.tagsOf(location("s1"))!.title, "One");
    expect(manager.tagsOf("/local.mp3"), isNull);
    expect(manager.isVideo(location("s1")), isFalse);
    expect(manager.isVideo("/local.mp3"), isFalse);
    expect(manager.isBook(location("s1")), isFalse);
    expect(manager.isBook("/local.mp3"), isFalse);

    var changes = 0;
    manager.addListener(() => changes++);
    await manager.setRatings([location("s1"), location("s2"), "/local"], 5);
    expect(remote.rated, [("s1", 5, "r1"), ("s2", 5, null)]);
    expect(manager.ratingOf(location("s2")), 5);
    expect(changes, greaterThan(0));
    await manager.setRatings(const [], 3);
  });

  test("rating an item not loaded yet loads its source first", () async {
    await setUpManager();
    await manager.loadRating(location("s2"));
    expect(manager.tagsOf(location("s2")), isNotNull);
    await manager.loadRating("/local.mp3");
    await manager.setRatings([location("s2")], 4);
    expect(remote.rated.single.$2, 4);
  });

  test("a refused rating is taken back", () async {
    await setUpManager(fail: true);
    await manager.open(id);
    await manager.setRatings([location("s1")], 5);
    expect(manager.ratingOf(location("s1")), 2);
    expect(remote.rated, isEmpty);
  });

  test("a source without its password cannot rate", () async {
    await setUpManager();
    await manager.open(id);
    store.logins.clear();
    await manager.setRatings([location("s1")], 5);
    expect(manager.ratingOf(location("s1")), 2);
  });
}
