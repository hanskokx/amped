import "package:amped/src/player/unplayable_tracks.dart";
import "package:amped_downloads/amped_downloads.dart";
import "package:amped_playlist/amped_playlist.dart";
import "package:flutter/foundation.dart";
import "package:flutter_test/flutter_test.dart";

/// Downloads that hold a copy of one track.
class _OneDownload extends ChangeNotifier implements DownloadService {
  _OneDownload(this._location);

  final String _location;

  @override
  String? localPathOf(String location) =>
      location == _location ? "/copy.mp3" : null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  const String song = "http://radio.test/a.mp3";
  const String other = "http://radio.test/b.mp3";

  late Playlist playlist;
  late UnplayableTracks unplayable;

  setUp(() async {
    playlist = Playlist();
    addTearDown(playlist.dispose);
    await playlist.add([song, other]);
    unplayable = UnplayableTracks(playlist: playlist);
  });

  test("the download is offered once, and again after a start", () {
    final PlaylistEntry entry = playlist.entryAt(0);
    unplayable.downloads = _OneDownload(song);
    expect(unplayable.shouldPlayDownload(entry), isTrue);
    expect(unplayable.shouldPlayDownload(entry), isFalse);
    unplayable.forget();
    expect(unplayable.shouldPlayDownload(entry), isTrue);
  });

  test("a track with no copy, or no downloads at all, has none offered", () {
    expect(unplayable.shouldPlayDownload(playlist.entryAt(0)), isFalse);
    unplayable.downloads = _OneDownload(song);
    expect(unplayable.shouldPlayDownload(playlist.entryAt(1)), isFalse);
  });

  test("the hook says whether it dealt with the track", () async {
    final PlaylistEntry entry = playlist.entryAt(1);
    expect(await unplayable.handled(entry, 1), isFalse);
    final List<(PlaylistEntry, int)> asked = [];
    unplayable.onUnreadable = (entry, index) async {
      asked.add((entry, index));
      return true;
    };
    expect(await unplayable.handled(entry, 1), isTrue);
    expect(asked, [(entry, 1)]);
  });

  test("an entry's place follows it, until it is taken out", () {
    final PlaylistEntry entry = playlist.entryAt(1);
    expect(unplayable.placeOf(entry), 1);
    playlist.removeAt({0});
    expect(unplayable.placeOf(entry), 0);
    playlist.clear();
    expect(unplayable.placeOf(entry), -1);
  });
}
