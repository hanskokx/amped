import "dart:io";
import "dart:typed_data";

import "package:amped_audio_cd/amped_audio_cd.dart";
import "package:amped_disc/amped_disc.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:path/path.dart" as p;

import "fakes.dart";

void main() {
  late FakeMonitor monitor;
  late FakeReader reader;
  late Directory cache;
  late List<TrackTags> announced;
  final toc = twoTrackToc();
  final l10n = lookupAudioCdLocalizations(const Locale("en"));

  AudioCdService service(FakeHttp http) => AudioCdService(
    monitor: monitor,
    reader: reader,
    lookup: DiscLookupApi(http: http.call, interval: Duration.zero),
    cacheFolder: cache,
    strings: () => l10n,
    onTracks: announced.addAll,
  );

  setUp(() {
    monitor = FakeMonitor();
    reader = FakeReader();
    cache = tempFolder("cdcache");
    announced = [];
  });
  tearDown(() => cache.deleteSync(recursive: true));

  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 50));

  test("a disc nobody knows is numbered, and in the library at once", () async {
    final cd = service(FakeHttp({}));
    addTearDown(cd.dispose);
    expect(cd.section(onRip: (_) {}), isNull, reason: "no disc, no section");

    monitor.insert([disc()]);
    final section = cd.section(onRip: (_) {})!;

    expect(section.kind, LibrarySourceKind.discs);
    final source = section.sources.single;
    expect(source.label, "Audio CD");
    expect(source.icon, Icons.album);
    final tracks = source.library!.tracks;
    expect(tracks.map((t) => t.title), ["Track 1", "Track 2"]);
    expect(tracks.first.duration, const Duration(seconds: 10));
    expect(
      SourceLocation.parse(tracks.first.path)!.sourceId,
      AudioCdService.sourceIdOf(toc),
    );
    expect(section.actions, hasLength(1));
    await settle();
  });

  test(
    "a disc with a title of its own keeps it when MusicBrainz fails",
    () async {
      final cd = service(FakeHttp({}));
      addTearDown(cd.dispose);
      monitor.insert([disc(name: "Blue Train")]);
      await settle();
      expect(cd.discs.single.metadata.source, DiscMetadataSource.volumeName);
      expect(cd.labelOf(cd.discs.single), "Blue Train");
    },
  );

  test(
    "MusicBrainz names the album, its tracks and brings the cover",
    () async {
      final http = FakeHttp({
        "discid/": ok(discAnswer(toc.musicBrainzDiscId)),
        "front-500": DiscHttpResponse(200, Uint8List.fromList([9, 9])),
      });
      final cd = service(http);
      addTearDown(cd.dispose);
      var notified = 0;
      cd.addListener(() => notified++);

      monitor.insert([disc()]);
      await settle();

      final found = cd.discs.single;
      expect(cd.labelOf(found), "Miles Davis – Kind of Blue");
      final tracks = cd.section(onRip: (_) {})!.sources.single.library!.tracks;
      expect(tracks.map((t) => t.title), ["So What", "Freddie Freeloader"]);
      expect(tracks.first.album, "Kind of Blue");
      expect(tracks.first.year, 1959);
      expect(found.cover, [9, 9]);
      expect(await cd.artwork(tracks.first.path), [9, 9]);
      expect(announced.last.title, "Freddie Freeloader");
      expect(notified, greaterThan(1));
    },
  );

  test("a track plays from a WAV read off the disc, once", () async {
    final cd = service(FakeHttp({}));
    addTearDown(cd.dispose);
    monitor.insert([disc()]);
    final location = AudioCdService.locationOf(
      AudioCdService.sourceIdOf(toc),
      2,
    );
    expect(cd.owns(location), isTrue);
    expect(cd.owns(SourceLocation.build("plex-1", "2")), isFalse);

    final path = await cd.resolve(location);

    final wav = File(path).readAsBytesSync();
    expect(String.fromCharCodes(wav, 0, 4), "RIFF");
    expect(wav.length, 44 + 4000);
    expect(File("$path.part").existsSync(), isFalse);
    expect(await cd.resolve(location), path);
    expect(reader.opened, [2], reason: "read once");
    await settle();
  });

  test("a track that cannot be read fails and leaves nothing behind", () async {
    reader = FakeReader(scratched: {1});
    final cd = service(FakeHttp({}));
    addTearDown(cd.dispose);
    monitor.insert([disc()]);
    final location = AudioCdService.locationOf(
      AudioCdService.sourceIdOf(toc),
      1,
    );

    await expectLater(cd.resolve(location), throwsA(isA<DiscReadException>()));

    final folder = Directory(
      p.join(cache.path, AudioCdService.sourceIdOf(toc)),
    );
    expect(folder.listSync(), isEmpty);
    await settle();
  });

  test("taking the disc out takes its source and its files away", () async {
    final cd = service(FakeHttp({}));
    addTearDown(cd.dispose);
    monitor.insert([disc()]);
    await cd.resolve(
      AudioCdService.locationOf(AudioCdService.sourceIdOf(toc), 1),
    );

    monitor.insert([]);
    await settle();

    expect(cd.discs, isEmpty);
    expect(cd.section(onRip: (_) {}), isNull);
    expect(cache.listSync(), isEmpty);
    await expectLater(
      cd.resolve(AudioCdService.locationOf(AudioCdService.sourceIdOf(toc), 1)),
      throwsA(isA<DiscReadException>()),
    );
  });

  test("the rip row asks for that disc", () async {
    final cd = service(FakeHttp({}));
    addTearDown(cd.dispose);
    monitor.insert([disc(name: "Blue Train")]);
    AudioDisc? asked;
    final row = cd.section(onRip: (d) => asked = d)!.actions.single;
    expect(row.label, contains("Blue Train"));
    row.onTap();
    expect(asked!.disc.volumeName, "Blue Train");
    await settle();
  });
}
