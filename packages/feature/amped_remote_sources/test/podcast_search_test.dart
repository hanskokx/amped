import "dart:io";

import "package:amped_library/amped_library.dart";
import "package:amped_podcast/amped_podcast.dart";
import "package:amped_remote_sources/amped_remote_sources.dart";
import "package:amped_remote_sources/src/api/remote_sources_api.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter_test/flutter_test.dart";

/// Plain tests only, on purpose: they reach a feed over a real socket, which
/// a widget test's binding would not allow.
void main() {
  test("a podcast search hides what the user is subscribed to", () async {
    final http = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(http.close);
    http.listen((request) {
      request.response
        ..write(
          '<?xml version="1.0"?><rss version="2.0"> '
          "<channel><title>Quiet Hours</title></channel></rss>",
        )
        ..close();
    });
    final sources = LibrarySourceManager(
      store: MemoryKeyValueStore(),
      local: MediaLibrary(readTags: (files) async => const []),
      credentials: _Credentials(),
    );
    addTearDown(sources.dispose);
    await sources.addPodcast(
      name: "Quiet Hours",
      feed: "http://127.0.0.1:${http.port}/feed.xml",
    );
    final api = RemoteSourcesApi(
      sources,
      search: () => _Directory([
        // The one subscribed to, spelled differently than the source has
        // it.
        PodcastSearchResult(
          name: "Quiet Hours",
          feed: "feed://127.0.0.1:${http.port}/feed.xml",
        ),
        const PodcastSearchResult(name: "Loud Minds", feed: "http://loud/f"),
      ]),
    );
    final result = await api.searchPodcasts("podcast");
    expect(result.value, hasLength(1));
    expect(result.value.single.name, "Loud Minds");
  });
}

class _Credentials implements RemoteCredentialStore {
  @override
  Future<RemoteLogin?> read(String server) async => null;

  @override
  Future<void> write(String server, RemoteLogin login) async {}

  @override
  Future<void> delete(String server) async {}
}

/// The iTunes directory, answered from a list.
class _Directory extends ItunesSearch {
  _Directory(this.results) : super(base: "http://itunes.invalid");

  final List<PodcastSearchResult> results;

  @override
  Future<List<PodcastSearchResult>> search(String term) async => results;

  @override
  void close() {}
}
