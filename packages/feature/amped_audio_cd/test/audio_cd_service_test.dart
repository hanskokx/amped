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

/// Plays [location] of [cd] until its start is read; the file's path.
Future<String> _started(
  AudioCdService cd,
  GatedReader gated,
  String location,
) {
  final path = cd.resolve(location);
  gated.release(100);
  return path;
}

void main() {
  late FakeMonitor monitor;
  late DiscAudioReader reader;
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
    "a disc that names its own tracks (CD-TEXT) is shown with them",
    () async {
      final cd = service(FakeHttp({}));
      addTearDown(cd.dispose);
      final withText = InsertedDisc(
        mountPath: "/dev/sr0",
        volumeName: "Audio CD",
        audio: twoTrackToc(),
        text: const CdText(
          album: "Synthetic",
          artist: "Tester",
          tracks: {
            1: (title: "Tone 1", artist: "A"),
            2: (title: "Tone 2", artist: null),
          },
        ),
      );
      monitor.insert([withText]);
      await settle();
      final shown = cd.discs.single.metadata;
      expect(shown.source, DiscMetadataSource.cdText);
      expect(cd.labelOf(cd.discs.single), "Tester – Synthetic");
      expect(shown.track(1)!.title, "Tone 1");
      expect(shown.track(1)!.artist, "A");
      expect(shown.track(2)!.title, "Tone 2");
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
    expect(await cd.resolve(location), path);
    expect((reader as FakeReader).opened, [2], reason: "read once");
    await settle();
  });

  group("streamed playback", () {
    late GatedReader gated;
    late AudioCdService cd;
    late String location;

    setUp(() {
      gated = GatedReader();
      reader = gated;
      cd = AudioCdService(
        monitor: monitor,
        reader: gated,
        lookup: DiscLookupApi(http: FakeHttp({}).call, interval: Duration.zero),
        cacheFolder: cache,
        strings: () => l10n,
        primeBytes: 100,
      );
      addTearDown(cd.dispose);
      monitor.insert([disc()]);
      location = AudioCdService.locationOf(AudioCdService.sourceIdOf(toc), 1);
    });

    test("returns once the start is read, with the whole length", () async {
      final path = cd.resolve(location);
      gated.release(100);
      final file = File(await path);

      // The rest is not read yet, but the file has its full length and a
      // header that says so.
      await settle();
      expect(file.lengthSync(), 44 + 1000);
      final header = ByteData.sublistView(file.readAsBytesSync(), 0, 44);
      expect(header.getUint32(40, Endian.little), 1000);
      expect(file.readAsBytesSync()[44 + 99], 99);
      expect(file.readAsBytesSync()[44 + 100], 0);
      expect(File("${file.path}.done").existsSync(), isFalse);

      gated.release(900);
      await gated.finished;
      await settle();
      expect(File("${file.path}.done").existsSync(), isTrue);
      expect(file.readAsBytesSync().sublist(44), gated.bytes);
    });

    test("a read that is still going when the service is closed is stopped, and its file goes", () async {
      final own = FakeMonitor();
      final closing = AudioCdService(
        monitor: own,
        reader: gated,
        lookup: DiscLookupApi(http: FakeHttp({}).call, interval: Duration.zero),
        cacheFolder: cache,
        strings: () => l10n,
        primeBytes: 100,
      );
      own.insert([disc()]);
      final file = File(await _started(closing, gated, location));
      expect(file.existsSync(), isTrue);

      closing.dispose();
      gated.release(900);
      await settle();

      expect(gated.cancelled, isTrue);
      expect(file.parent.existsSync(), isFalse);
    });

    test("a second play while reading shares the read", () async {
      final first = cd.resolve(location);
      final second = cd.resolve(location);
      gated.release(100);
      expect(await second, await first);
      expect(gated.opened, 1);
      gated.release(900);
      await gated.finished;
    });

    test("a track read before plays from its file without the disc", () async {
      final first = cd.resolve(location);
      gated.release(1000);
      await first;
      await gated.finished;
      await settle();

      final again = await cd.resolve(location);

      expect(File(again).lengthSync(), 44 + 1000);
      expect(gated.opened, 1);
    });

    test("a read error after the start ends the file there", () async {
      final path = cd.resolve(location);
      gated.release(300);
      final file = File(await path);

      gated.fail();
      await settle();

      expect(file.lengthSync(), 44 + 300);
      expect(File("${file.path}.done").existsSync(), isFalse);
      // The next play reads the track again.
      final again = cd.resolve(location);
      gated.release(1000);
      await again;
      expect(gated.opened, 2);
    });

    test("a track that ends short is cut where it ended", () async {
      final path = cd.resolve(location);
      gated.release(100);
      final file = File(await path);

      gated.endShort();
      await gated.finished;
      await settle();

      expect(file.lengthSync(), 44 + 100);
      expect(File("${file.path}.done").existsSync(), isFalse);
    });

    test("an error before the start fails the play", () async {
      final path = cd.resolve(location);
      final failure = expectLater(path, throwsA(isA<DiscReadException>()));
      gated.fail();
      await failure;
    });

    test(
      "taking the disc out stops the reading and empties the cache",
      () async {
        final path = cd.resolve(location);
        gated.release(100);
        await path;

        monitor.insert([]);
        gated.release(100);
        await settle();
        await settle();

        expect(gated.cancelled, isTrue);
        expect(cache.listSync(), isEmpty);
      },
    );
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

  group("what is kept between times in the drive", () {
    late MemoryDiscMetadataStore store;

    AudioCdService keeping(FakeHttp http) => AudioCdService(
      monitor: monitor,
      reader: reader,
      lookup: DiscLookupApi(http: http.call, interval: Duration.zero),
      cacheFolder: cache,
      strings: () => l10n,
      store: store,
      onTracks: announced.addAll,
    );

    setUp(() => store = MemoryDiscMetadataStore());

    test(
      "a disc that is put back is known without asking the network",
      () async {
        final answers = {
          "discid/": ok(discAnswer(toc.musicBrainzDiscId)),
          "front-500": DiscHttpResponse(200, Uint8List.fromList([9, 9])),
        };
        final first = FakeHttp(answers);
        final cd = keeping(first);
        addTearDown(cd.dispose);
        monitor.insert([disc()]);
        await settle();
        expect(first.asked, isNotEmpty);

        monitor.insert([]);
        await settle();
        expect(cd.discs, isEmpty);

        final second = FakeHttp({});
        final again = keeping(second);
        addTearDown(again.dispose);
        monitor.insert([disc()]);
        await settle();
        expect(second.asked, isEmpty, reason: "known from the store");
        expect(again.labelOf(again.discs.single), "Miles Davis – Kind of Blue");
        expect(again.discs.single.cover, [9, 9]);
      },
    );

    test("what was typed is kept, shown, and wins over a new lookup", () async {
      final http = FakeHttp({"discid/": ok(discAnswer(toc.musicBrainzDiscId))});
      final cd = keeping(http);
      addTearDown(cd.dispose);
      monitor.insert([disc()]);
      await settle();

      await cd.editMetadata(
        cd.discs.single,
        const DiscEdits(
          album: "Kind of Blue (Mono)",
          tracks: {1: TrackEdit(title: "So What?")},
        ),
      );
      expect(cd.isEdited(cd.discs.single), isTrue);
      var tracks = cd.section(onRip: (_) {})!.sources.single.library!.tracks;
      expect(tracks.first.title, "So What?");
      expect(tracks.first.album, "Kind of Blue (Mono)");
      expect(announced.last.album, "Kind of Blue (Mono)");

      expect(await cd.fetchMetadata(cd.discs.single), isTrue);
      tracks = cd.section(onRip: (_) {})!.sources.single.library!.tracks;
      expect(
        tracks.first.title,
        "So What?",
        reason: "a lookup does not undo it",
      );
      expect(tracks.last.title, "Freddie Freeloader");

      // Ejected and put back: the edits are there, with no network.
      monitor.insert([]);
      await settle();
      final again = keeping(FakeHttp({}));
      addTearDown(again.dispose);
      monitor.insert([disc()]);
      await settle();
      expect(again.discs.single.metadata.album, "Kind of Blue (Mono)");

      await again.resetEdits(again.discs.single);
      expect(again.isEdited(again.discs.single), isFalse);
      expect(again.discs.single.metadata.album, "Kind of Blue");
    });

    test(
      "a disc nothing knows can be named by hand and is remembered",
      () async {
        final cd = keeping(FakeHttp({}));
        addTearDown(cd.dispose);
        monitor.insert([disc()]);
        await settle();
        await cd.editMetadata(
          cd.discs.single,
          const DiscEdits(album: "Mixtape", artist: "Me"),
        );
        expect(cd.labelOf(cd.discs.single), "Me – Mixtape");

        monitor.insert([]);
        await settle();
        final again = keeping(FakeHttp({}));
        addTearDown(again.dispose);
        monitor.insert([disc()]);
        await settle();
        expect(again.labelOf(again.discs.single), "Me – Mixtape");
      },
    );

    test("the disc of some tracks is found from their locations", () async {
      final cd = keeping(FakeHttp({}));
      addTearDown(cd.dispose);
      monitor.insert([disc()]);
      await settle();
      final id = AudioCdService.sourceIdOf(toc);
      final selection = cd.selectionOf([
        AudioCdService.locationOf(id, 2),
        AudioCdService.locationOf(id, 1),
      ])!;
      expect(selection.tracks, {1, 2});
      expect(selection.disc.sourceId, id);
      expect(cd.selectionOf(["/music/a.mp3"]), isNull);
      expect(
        cd.selectionOf([
          AudioCdService.locationOf(id, 1),
          AudioCdService.locationOf("disc-other", 1),
        ]),
        isNull,
      );
      expect(cd.selectionOf([]), isNull);
    });
  });

  group("the marks of a rip in the library", () {
    late AudioCdService cd;
    late AudioDisc ripped;

    setUp(() async {
      cd = AudioCdService(
        monitor: monitor,
        reader: reader,
        lookup: DiscLookupApi(
          http: FakeHttp({"discid/": ok(discAnswer(toc.musicBrainzDiscId))})
              .call,
          interval: Duration.zero,
        ),
        cacheFolder: cache,
        strings: () => l10n,
      );
      monitor.insert([disc()]);
      await settle();
      ripped = cd.discs.single;
    });
    tearDown(() => cd.dispose());

    String? label(int number) => cd
        .trackWork
        .value[AudioCdService.locationOf(ripped.sourceId, number)]
        ?.label;

    test("each track says where it is, and the disc says how far", () {
      cd.showRip(
        ripped,
        const RipState(
          phase: RipPhase.ripping,
          track: 1,
          total: 2,
          fraction: 0.43,
        ),
      );
      expect(label(1), l10n.ripWorkRipping(43));
      expect(label(2), l10n.ripWaiting);
      final row = cd.section(onRip: (_) {})!.sources.single.work!;
      expect(row.label, l10n.ripWorkDisc(1, 2));
      expect(row.fraction, closeTo(0.215, 0.001));

      cd.showRip(
        ripped,
        const RipState(
          phase: RipPhase.ripping,
          track: 1,
          total: 2,
          fraction: 1,
          step: RipStep.tagging,
        ),
      );
      expect(label(1), l10n.ripWorkTagging);

      cd.showRip(
        ripped,
        const RipState(
          phase: RipPhase.ripping,
          track: 2,
          total: 2,
          fraction: 0.1,
        ),
      );
      expect(label(1), l10n.ripWorkDone);
      expect(label(2), l10n.ripWorkRipping(10));
    });

    test("a finished rip marks the failed track, and the marks go", () {
      cd.showRip(
        ripped,
        const RipState(phase: RipPhase.done, total: 2, written: 1, failed: [2]),
      );
      expect(label(1), l10n.ripWorkDone);
      expect(label(2), l10n.ripWorkFailed);
      expect(
        cd.section(onRip: (_) {})!.sources.single.work!.label,
        l10n.ripWorkDiscDone,
      );
      cd.clearRip(ripped);
      expect(cd.trackWork.value, isEmpty);
      expect(cd.section(onRip: (_) {})!.sources.single.work, isNull);
    });

    test("a rip the user stopped marks the tracks it did not reach", () {
      cd.showRip(
        ripped,
        const RipState(phase: RipPhase.stopped, track: 2, total: 2, written: 1),
      );
      expect(label(1), l10n.ripWorkDone);
      expect(label(2), l10n.ripWorkStopped);
      expect(
        cd.section(onRip: (_) {})!.sources.single.work!.label,
        l10n.ripWorkDiscStopped,
      );
    });

    test("a window that waits to rip marks nothing", () {
      cd.showRip(
        ripped,
        const RipState(phase: RipPhase.ripping, track: 1, total: 2),
      );
      cd.showRip(ripped, const RipState());
      expect(cd.trackWork.value, isEmpty);
      expect(cd.section(onRip: (_) {})!.sources.single.work, isNull);
    });

    test("a disc is found by its source, and a source of no disc is none", () {
      expect(cd.discOf(ripped.sourceId)?.sourceId, ripped.sourceId);
      expect(cd.discOf("disc-nothing"), isNull);
    });

    test("the marks of a disc leave those of another alone", () {
      final other = AudioCdService.locationOf("disc-other", 1);
      cd.trackWork.value = {other: const SourceWork(label: "x")};
      cd.showRip(
        ripped,
        const RipState(phase: RipPhase.ripping, track: 1, total: 2),
      );
      cd.clearRip(ripped);
      expect(cd.trackWork.value.keys, [other]);
    });

    test("the user is told how a rip ended, not while it goes on", () {
      expect(
        cd.noticeFor(ripped, const RipState(phase: RipPhase.ripping)),
        isNull,
      );
      final done = cd.noticeFor(
        ripped,
        const RipState(
          phase: RipPhase.done,
          written: 1,
          failed: [2],
          outputFolder: "/music/Kind of Blue",
        ),
      )!;
      expect(done.title, contains("Kind of Blue"));
      expect(done.body, contains("/music/Kind of Blue"));
      expect(done.body, contains(l10n.ripNoticeFailedTracks(1)));
      expect(
        cd
            .noticeFor(
              ripped,
              const RipState(phase: RipPhase.stopped, written: 3),
            )!
            .body,
        l10n.ripNoticeStoppedBody(3),
      );
      expect(
        cd
            .noticeFor(ripped, const RipState(phase: RipPhase.folderFailed))!
            .body,
        l10n.ripNoticeFolderBody,
      );
    });
  });
}
