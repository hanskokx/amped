import "package:amped_dvd/amped_dvd.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter/widgets.dart" show Locale;
import "package:flutter_test/flutter_test.dart";

import "fakes.dart";

const _matrix = ("The Matrix", "1999 science fiction action film");

void main() {
  late FakeMonitor monitor;
  late FakeHttp http;
  late KeyValueStore keys;
  late DvdService service;
  final notices = <(String, String)>[];

  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 20));

  DvdService make() => DvdService(
    monitor: monitor,
    lookup: MovieLookupApi(http: http.call),
    store: DvdChoiceStore(keys),
    strings: () => lookupDvdLocalizations(const Locale("en")),
    onUnplayable: (disc, title, body) => notices.add((title, body)),
  );

  setUp(() {
    monitor = FakeMonitor();
    http = FakeHttp({
      "The Matrix film": wikipediaAnswer([_matrix]),
      "Dune film": wikipediaAnswer([
        ("Dune (1984 film)", "1984 film"),
        ("Dune (2021 film)", "2021 film"),
      ]),
    });
    keys = MemoryKeyValueStore();
    notices.clear();
    service = make();
  });

  tearDown(() => service.dispose());

  test("a disc whose title is the only film of that name is named after it, with its poster", () async {
    monitor.value = [dvdDisc()];
    await settle();

    final disc = service.discs.single;
    expect(disc.title, "The Matrix");
    expect(disc.known, DvdFilmKnown.found);
    expect(disc.film?.year, 1999);
    expect(disc.cover, isNotNull);
    expect(service.labelOf(disc), "The Matrix (1999)");
  });

  test("several films of the title: nothing is guessed, the label shows and the films wait for the user", () async {
    monitor.value = [dvdDisc(label: "DUNE")];
    await settle();

    final disc = service.discs.single;
    expect(disc.known, DvdFilmKnown.no);
    expect(disc.film, isNull);
    expect(disc.title, "Dune");
    expect(disc.candidates, hasLength(2));
    expect(keys.keys, isEmpty);
  });

  test("a label that says nothing is not searched for", () async {
    monitor.value = [dvdDisc(label: "DVD_VIDEO")];
    await settle();

    expect(http.asked, isEmpty);
    expect(service.discs.single.title, "DVD_VIDEO");
  });

  test("the network being down leaves the label", () async {
    http.offline = true;
    monitor.value = [dvdDisc()];
    await settle();

    expect(service.discs.single.known, DvdFilmKnown.no);
    expect(service.discs.single.title, "The Matrix");
  });

  test("what was found is kept, and not asked for again", () async {
    monitor.value = [dvdDisc()];
    await settle();
    monitor.value = const [];
    http.asked.clear();
    monitor.value = [dvdDisc()];
    await settle();

    expect(service.discs.single.known, DvdFilmKnown.found);
    expect(http.asked.where((u) => u.host == "en.wikipedia.org"), isEmpty);
  });

  test("the user's choice wins and is kept as theirs", () async {
    monitor.value = [dvdDisc(label: "DUNE")];
    await settle();
    final candidates = service.discs.single.candidates;

    await service.choose(service.discs.single, candidates.last);

    expect(service.discs.single.known, DvdFilmKnown.chosen);
    expect(service.discs.single.film?.year, 2021);
    expect(DvdChoiceStore(keys).load("abc123")?.byUser, isTrue);
  });

  test("a name typed by the user is kept without a film", () async {
    monitor.value = [dvdDisc(label: "DVD_VIDEO")];
    await settle();

    await service.rename(service.discs.single, "Home Movies 1998");

    expect(service.discs.single.title, "Home Movies 1998");
    expect(service.discs.single.known, DvdFilmKnown.chosen);
    expect(service.labelOf(service.discs.single), "Home Movies 1998");
  });

  test("looking up again forgets the choice and searches", () async {
    monitor.value = [dvdDisc()];
    await settle();
    await service.rename(service.discs.single, "Something Else");

    await service.lookUpAgain(service.discs.single);

    expect(service.discs.single.title, "The Matrix");
    expect(service.discs.single.known, DvdFilmKnown.found);
  });

  test("the library lists the titles: the film's name on the main one, short clips left out", () async {
    monitor.value = [dvdDisc()];
    await settle();

    final tracks = service.tracksOf(service.discs.single);
    expect([for (final t in tracks) t.title], ["Title 1", "The Matrix"]);
    expect(tracks.last.duration, const Duration(hours: 2, minutes: 16));
    // The extension marks it as video for the player.
    expect(tracks.last.path, endsWith("/2.mpg"));
    expect(service.owns(tracks.last.path), isTrue);
    expect(service.owns("amped-source://disc-1/1"), isFalse);
  });

  test("a disc goes from the section when it is taken out", () async {
    expect(service.section(), isNull);
    monitor.value = [dvdDisc()];
    await settle();
    final section = service.section()!;
    expect(section.kind, LibrarySourceKind.discs);
    expect(section.sources.single.label, "The Matrix (1999)");
    expect(section.sources.single.work, isNull);

    monitor.value = const [];
    expect(service.section(), isNull);
  });

  test(
    "a title plays as its video files joined, with the length of every name",
    () async {
      monitor.value = [
        dvdDisc(vob: "/Volumes/THE_MATRIX/VIDEO_TS/VTS_02_1.VOB"),
      ];
      await settle();
      final id = service.discs.single.sourceId;

      expect(
        DvdService.edlOf(["/a;b/1.VOB", "/c/2.VOB"]),
        "edl://%10%/a;b/1.VOB;%8%/c/2.VOB",
      );
      // The first file is not on this machine.
      await expectLater(
        service.resolve(DvdService.locationOf(id, 2)),
        throwsA(isA<DvdUnplayableException>()),
      );
      expect(notices, isEmpty);
    },
  );

  test(
    "a scrambled disc is marked, refused, and the user is told why",
    () async {
      monitor.value = [dvdDisc(encrypted: true)];
      await settle();
      final disc = service.discs.single;

      expect(disc.protected, isTrue);
      expect(service.section()!.sources.single.work?.label, "Copy-protected");
      await expectLater(
        service.resolve(DvdService.locationOf(disc.sourceId, 2)),
        throwsA(isA<DvdUnplayableException>()),
      );
      expect(notices.single.$1, "Can’t play “The Matrix”");
      expect(notices.single.$2, contains("copy-protected"));
    },
  );

  test("a title of a disc that was taken out is refused", () async {
    await expectLater(
      service.resolve(DvdService.locationOf("dvd-gone", 1)),
      throwsA(isA<DvdUnplayableException>()),
    );
  });
}
