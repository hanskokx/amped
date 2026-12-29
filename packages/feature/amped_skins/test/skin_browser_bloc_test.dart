import "dart:typed_data";

import "package:amped_core/amped_core.dart";
import "package:amped_skins/src/api/archive_skin_library.dart";
import "package:amped_skins/src/api/skin_archive_api.dart";
import "package:amped_skins/src/bloc/skin_browser_bloc.dart";
import "package:flutter_test/flutter_test.dart";

class _Library extends ArchiveSkinLibrary {
  _Library(this.skins);

  final List<ArchiveSkin> skins;
  final List<String> queries = [];
  final List<SkinKind> kinds = [];
  bool online = true;
  Set<SkinKind> down = const {};

  @override
  Future<bool> isOnline() async => online;
  bool failBrowse = false;
  bool failDownload = false;

  /// How many preview fetches fail before one works.
  int failShots = 0;
  int shots = 0;

  @override
  Future<Uint8List> screenshot(ArchiveSkin skin) async {
    shots++;
    if (failShots-- > 0) throw const ArchiveLibraryException("Timed out");
    return Uint8List.fromList([2]);
  }

  @override
  Future<ArchiveSkinPage> browse({
    String query = "",
    SkinSort sort = SkinSort.popular,
    SkinKind kind = SkinKind.all,
    int offset = 0,
  }) async {
    kinds.add(kind);
    queries.add(query);
    if (failBrowse) throw const ArchiveLibraryException("Archive is down");
    if (kind != SkinKind.all && down.contains(kind)) {
      throw const ArchiveLibraryException("Gone");
    }
    return ArchiveSkinPage(skins, skins.length, down: down);
  }

  @override
  Future<Uint8List> download(ArchiveSkin skin) async {
    if (failDownload) throw const ArchiveLibraryException("No file");
    return Uint8List.fromList([1]);
  }
}

void main() {
  const classic = ArchiveSkin(id: "a", name: "Alpha", modern: false);
  const modern = ArchiveSkin(id: "m", name: "Modern", modern: true);

  late _Library library;
  late List<String?> installed;

  SkinBrowserBloc make({bool classicOnly = false}) {
    installed = [];
    final bloc = SkinBrowserBloc(
      api: SkinArchiveApi(library),
      install: (bytes, {name, fileName, source}) async {
        installed.add(fileName);
        throw const FormatException("not a skin");
      },
      classicOnly: classicOnly,
    );
    addTearDown(bloc.close);
    return bloc;
  }

  setUp(() => library = _Library([classic, modern]));

  test("a failing page stops the spinner and keeps what was loaded", () async {
    final bloc = make();
    await bloc.loadPage(reset: true);
    library.failBrowse = true;
    await bloc.loadPage(reset: true);
    expect(bloc.state.loading, isFalse);
    expect(bloc.state.error, isNotNull);
  });

  test("the last page ends the listing and stops the spinner", () async {
    final bloc = make();
    await bloc.loadPage(reset: true);
    expect(bloc.state.loading, isFalse);
    expect(bloc.state.hasMore, isFalse);
    await bloc.loadPage(reset: false);
    expect(library.queries, hasLength(1));
  });

  test("a preview that fails to arrive is asked for again", () async {
    final bloc = make();
    library.failShots = 1;
    expect(await bloc.screenshot(classic), [2]);
    expect(library.shots, 2);
    await bloc.screenshot(classic);
    expect(library.shots, 2);
  });

  test("a failed preview is not kept", () async {
    final bloc = make();
    library.failShots = 2;
    await expectLater(
      bloc.screenshot(classic),
      throwsA(isA<ArchiveLibraryException>()),
    );
    expect(await bloc.screenshot(classic), [2]);
  });

  test("loads the first page", () async {
    final bloc = make();
    await bloc.loadPage(reset: true);
    expect(bloc.state.skins.map((s) => s.id), ["a", "m"]);
    expect(bloc.state.hasMore, isFalse);
    expect(bloc.state.error, isNull);
  });

  test("a handheld leaves modern skins out", () async {
    final bloc = make(classicOnly: true);
    await bloc.loadPage(reset: true);
    expect(bloc.state.skins.map((s) => s.id), ["a"]);
  });

  test("a handheld asks the archive for classic skins only", () async {
    final bloc = make(classicOnly: true);
    await bloc.loadPage(reset: true);
    expect(library.kinds, [SkinKind.classic]);
  });

  test("filtering by kind starts the listing over", () async {
    final bloc = make();
    await bloc.loadPage(reset: true);
    final done = bloc.stream.firstWhere((s) => !s.loading);
    bloc.add(const SkinBrowserFiltered(SkinKind.modern));
    await done;
    expect(bloc.state.kind, SkinKind.modern);
    expect(library.kinds, [SkinKind.all, SkinKind.modern]);
    // The same kind again is not a new listing.
    bloc.add(const SkinBrowserFiltered(SkinKind.modern));
    await Future<void>.delayed(Duration.zero);
    expect(library.kinds, hasLength(2));
  });

  test(
    "a source that is down is no longer offered, until it answers",
    () async {
      final bloc = make();
      library.down = {SkinKind.audacious};
      await bloc.loadPage(reset: true);
      expect(bloc.state.available, [SkinKind.classic, SkinKind.modern]);
      library.down = const {};
      await bloc.loadPage(reset: true);
      expect(bloc.state.available, hasLength(3));
    },
  );

  test("picking a kind whose source went away falls back to all", () async {
    final bloc = make();
    await bloc.loadPage(reset: true);
    library.down = {SkinKind.modern};
    final done = bloc.stream.firstWhere((s) => !s.loading);
    bloc.add(const SkinBrowserFiltered(SkinKind.modern));
    await done;
    expect(bloc.state.kind, SkinKind.all);
    expect(bloc.state.error, isNull);
    expect(bloc.state.available, isNot(contains(SkinKind.modern)));
  });

  test("with every source down, none is offered", () async {
    final bloc = make();
    library.failBrowse = true;
    await bloc.loadPage(reset: true);
    expect(bloc.state.offline, isFalse);
    expect(bloc.state.available, isEmpty);
  });

  test("being offline is told apart from the sources being down", () async {
    final bloc = make();
    library
      ..failBrowse = true
      ..online = false;
    await bloc.loadPage(reset: true);
    expect(bloc.state.offline, isTrue);
    expect(bloc.state.available, hasLength(3));
  });

  test("a listing that can't be fetched is an error", () async {
    library.failBrowse = true;
    final bloc = make();
    await bloc.loadPage(reset: true);
    expect(bloc.state.error, isA<NetworkError>());
    expect(bloc.state.error!.message, "Archive is down");
    expect(bloc.state.loading, isFalse);
  });

  test("a search starts the listing over with the trimmed text", () async {
    final bloc = make();
    await bloc.loadPage(reset: true);
    final done = bloc.stream.firstWhere((s) => !s.loading && s.query == "dark");
    bloc.add(const SkinBrowserSearched("  dark "));
    await done;
    expect(library.queries.last, "dark");
  });

  test("a failed download is kept for its skin, and can be retried", () async {
    library.failDownload = true;
    final bloc = make();
    await bloc.loadPage(reset: true);
    final failed = bloc.stream.firstWhere((s) => s.failed.containsKey("a"));
    bloc.add(const SkinBrowserDownloaded(classic));
    expect((await failed).failed["a"], isA<NetworkError>());
    expect(bloc.state.installing, isEmpty);
    expect(installed, isEmpty);
  });

  test("an install that throws is a failure, not a crash", () async {
    final bloc = make();
    await bloc.loadPage(reset: true);
    final failed = bloc.stream.firstWhere((s) => s.failed.containsKey("a"));
    bloc.add(const SkinBrowserDownloaded(classic));
    expect((await failed).failed["a"], isA<UnexpectedError>());
    expect(installed, ["Alpha.wsz"]);
    expect(bloc.state.installed, isEmpty);
  });

  test("more is not loaded when the listing is complete", () async {
    final bloc = make();
    await bloc.loadPage(reset: true);
    await bloc.loadPage(reset: false);
    expect(library.queries, hasLength(1));
    bloc.add(const SkinBrowserLoaded(reset: false));
    await pumpEventQueue();
    expect(library.queries, hasLength(1));
  });
}
