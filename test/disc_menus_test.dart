import "dart:io";

import "package:amped/src/app/disc_menus.dart";
import "package:amped_audio_cd/amped_audio_cd.dart";
import "package:amped_disc/amped_disc.dart";
import "package:flutter/foundation.dart";
import "package:flutter/widgets.dart" show Locale;
import "package:flutter_test/flutter_test.dart";

class _Monitor extends ChangeNotifier implements DiscMonitor {
  @override
  List<InsertedDisc> value = const [];

  void put(List<InsertedDisc> discs) {
    value = discs;
    notifyListeners();
  }

  @override
  Future<void> refresh() async {}

  @override
  void start() {}
}

class _NoReader implements DiscAudioReader {
  @override
  Future<TrackPcm> open(InsertedDisc disc, int number) =>
      Future.error(const DiscReadException("no reader"));
}

InsertedDisc _cd(String mountPath) => InsertedDisc(
  mountPath: mountPath,
  volumeName: "Audio CD",
  audio: AudioToc(
    tracks: const [
      AudioTocTrack(number: 1, startFrame: 0),
      AudioTocTrack(number: 2, startFrame: 750),
    ],
    leadOutFrame: 2250,
  ),
);

void main() {
  late _Monitor monitor;
  late Directory cache;
  late AudioCdService audio;

  setUp(() {
    monitor = _Monitor();
    cache = Directory.systemTemp.createTempSync("disc_menus");
    audio = AudioCdService(
      monitor: monitor,
      reader: _NoReader(),
      lookup: DiscLookupApi(
        http: (_) async => DiscHttpResponse(404, Uint8List(0)),
        interval: Duration.zero,
      ),
      cacheFolder: cache,
      strings: () => lookupAudioCdLocalizations(const Locale("en")),
    );
  });

  tearDown(() {
    audio.dispose();
    cache.deleteSync(recursive: true);
  });

  group("the disc the system hands over", () {
    test("is all the tracks of the CD, whether named by device, cdda address, folder or drive letter", () {
      for (final (mount, requested) in [
        ("/dev/sr0", "/dev/sr0"),
        ("/dev/sr0", "cdda://sr0/"),
        ("/Volumes/Kind of Blue", "/Volumes/Kind of Blue/"),
        (r"\\.\E:", r"E:\"),
      ]) {
        // Each is a disc put in on its own.
        monitor.put(const []);
        monitor.put([_cd(mount)]);
        final tracks = DiscMenus.tracksAt(requested, audioCd: audio);
        expect(tracks, hasLength(2), reason: requested);
        expect(tracks!.first, startsWith("amped-source://disc-"));
        expect(tracks.first, endsWith("/1"));
        expect(tracks.last, endsWith("/2"));
      }
    });

    test("is no disc when nothing in the drives is there", () {
      expect(DiscMenus.tracksAt("/dev/sr0", audioCd: audio), isNull);
      monitor.put([_cd("/dev/sr0")]);
      expect(DiscMenus.tracksAt("/dev/sr1", audioCd: audio), isNull);
      expect(DiscMenus.tracksAt("/home/me/music", audioCd: audio), isNull);
      expect(DiscMenus.tracksAt("/dev/sr0", audioCd: null), isNull);
    });
  });
}
