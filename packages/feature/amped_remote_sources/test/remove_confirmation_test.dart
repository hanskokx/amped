import "dart:ui" show Locale;

import "package:amped_downloads/amped_downloads.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_remote_sources/amped_remote_sources.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter_test/flutter_test.dart";

class _Credentials implements RemoteCredentialStore {
  @override
  Future<RemoteLogin?> read(String server) async => null;

  @override
  Future<void> write(String server, RemoteLogin login) async {}

  @override
  Future<void> delete(String server) async {}
}

/// Only [records] is read when a removal is asked about; the rest of the
/// service is not touched here.
class _Downloads implements DownloadService {
  _Downloads(this.records);

  @override
  final List<DownloadRecord> records;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

DownloadRecord _episode(String group, String title, DownloadStatus status) =>
    DownloadRecord(
      location: "amped-source://$group/$title",
      title: title,
      group: group,
      fileName: "$title.mp3",
      status: status,
      added: DateTime(2026),
      podcast: true,
      bytes: status == DownloadStatus.done ? 2048 : 0,
    );

void main() {
  final text = lookupAppLocalizations(const Locale("en"));
  final l10n = lookupRemoteSourcesLocalizations(const Locale("en"));
  late LibrarySourceManager sources;

  setUp(() {
    sources = LibrarySourceManager(
      store: MemoryKeyValueStore(),
      local: MediaLibrary(readTags: (files) async => const []),
      credentials: _Credentials(),
    );
  });

  tearDown(() => sources.dispose());

  RemoteSourceConfig podcast({String id = "pod-1", String name = "Quiet"}) =>
      RemoteSourceConfig(
        id: id,
        type: RemoteSourceType.podcast,
        name: name,
        server: "http://feed",
        user: "amped",
      );

  test("a server's removal says its sign-in is forgotten", () {
    final source = RemoteSourceConfig(
      id: "nav-1",
      type: RemoteSourceType.navidrome,
      name: "Home",
      server: "http://music.example.com",
      user: "ann",
    );
    expect(
      removeConfirmation(text, sources, source),
      l10n.libraryRemoveConfirm("Home"),
    );
  });

  test("a podcast with nothing downloaded is just removed", () {
    expect(
      removeConfirmation(text, sources, podcast()),
      l10n.libraryRemovePodcastConfirm("Quiet"),
    );
  });

  test("a podcast with downloads says what goes with them", () {
    sources.downloads = _Downloads([
      _episode("pod-1", "One", DownloadStatus.done),
      _episode("pod-1", "Two", DownloadStatus.done),
      // Not finished: it does not count.
      _episode("pod-1", "Three", DownloadStatus.queued),
      // Another source's: it does not count.
      _episode("pod-2", "Four", DownloadStatus.done),
    ]);
    expect(
      removeConfirmation(text, sources, podcast()),
      l10n.libraryRemovePodcastDownloadsConfirm("Quiet", 2, "4.0 KB"),
    );
  });
}
