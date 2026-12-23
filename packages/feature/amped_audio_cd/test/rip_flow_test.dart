import "dart:async";
import "dart:io";

import "package:amped_audio_cd/amped_audio_cd.dart";
import "package:amped_disc/amped_disc.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:path/path.dart" as p;

import "fakes.dart";

AudioDisc _album() => AudioDisc(
  disc: disc(),
  sourceId: "disc-1",
  metadata: const DiscMetadata(
    source: DiscMetadataSource.musicBrainz,
    album: "Kind of Blue",
  ),
);

final _settings = RipSettings(MemoryKeyValueStore());

RipBloc _bloc(FakeReader reader) => RipBloc(
  disc: _album(),
  api: RipApi(
    reader: reader,
    encoder: (format, quality) => FakeEncoder(quality),
    settings: _settings,
    trackName: (n) => "Track $n",
    fallbackAlbumName: "Audio CD",
    writeTags: (path, changes, pictures) async {},
  ),
);

Widget _host(RipBloc bloc, {Future<String?> Function()? choose}) => MaterialApp(
  localizationsDelegates: const [
    DefaultMaterialLocalizations.delegate,
    DefaultWidgetsLocalizations.delegate,
  ],
  home: Scaffold(
    body: RipFlow(
      bloc: bloc,
      title: "Kind of Blue",
      options: _settings.options,
      chooseFolder: choose ?? () async => null,
      onClose: () {},
    ),
  ),
);

void main() {
  testWidgets("it says what ripping is for before anything starts", (
    tester,
  ) async {
    final bloc = _bloc(FakeReader());
    addTearDown(bloc.close);
    await tester.pumpWidget(_host(bloc));

    expect(find.textContaining("discs you own"), findsOneWidget);
    expect(find.text("No folder chosen"), findsOneWidget);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
      reason: "a folder first",
    );
  });

  testWidgets("choose a folder, rip, and be told where the tracks are", (
    tester,
  ) async {
    final folder = tempFolder("flowrip");
    addTearDown(() => folder.deleteSync(recursive: true));
    // Made in real time: the rip reads files, which fake time starves.
    final bloc = (await tester.runAsync(() async => _bloc(FakeReader())))!;
    addTearDown(bloc.close);
    await tester.pumpWidget(_host(bloc, choose: () async => folder.path));

    await tester.tap(find.text("Choose folder…"));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump();
    expect(find.text(folder.path), findsOneWidget);

    // The rip reads files, which fake time does not advance.
    await tester.runAsync(() async {
      bloc.add(const RipStarted());
      await bloc.stream.firstWhere((s) => s.phase == RipPhase.done);
    });
    await tester.pump();

    expect(find.textContaining("2 tracks saved to"), findsOneWidget);
  });

  testWidgets("a disc with a scratch says which tracks it could not read", (
    tester,
  ) async {
    final folder = tempFolder("flowrip");
    addTearDown(() => folder.deleteSync(recursive: true));
    final bloc = (await tester.runAsync(
      () async => _bloc(FakeReader(scratched: {2})),
    ))!;
    addTearDown(bloc.close);
    await tester.pumpWidget(_host(bloc, choose: () async => folder.path));
    await tester.tap(find.text("Choose folder…"));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump();
    // The rip reads files, which fake time does not advance.
    await tester.runAsync(() async {
      bloc.add(const RipStarted());
      await bloc.stream.firstWhere((s) => s.phase == RipPhase.done);
    });
    await tester.pump();

    expect(find.textContaining("1 of 2 tracks saved"), findsOneWidget);
    expect(find.textContaining("scratched or dirty: 2"), findsOneWidget);
  });

  testWidgets("stop ends a rip that is running", (tester) async {
    final folder = tempFolder("flowrip");
    addTearDown(() => folder.deleteSync(recursive: true));
    final gate = Completer<void>();
    final bloc = (await tester.runAsync(
      () async => RipBloc(
        disc: _album(),
        api: RipApi(
          reader: _SlowReader(gate.future),
          encoder: (format, quality) => FakeEncoder(quality),
          settings: _settings,
          trackName: (n) => "Track $n",
          fallbackAlbumName: "Audio CD",
          writeTags: (path, changes, pictures) async {},
        ),
      ),
    ))!;
    addTearDown(bloc.close);
    await tester.pumpWidget(_host(bloc, choose: () async => folder.path));
    await tester.tap(find.text("Choose folder…"));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump();
    await tester.runAsync(() async {
      bloc.add(const RipStarted());
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pump();

    expect(find.text("Stop"), findsOneWidget);
    await tester.tap(find.text("Stop"));
    await tester.pump();
    gate.complete();
    await tester.runAsync(
      () => bloc.stream.firstWhere((s) => s.phase == RipPhase.stopped),
    );
    await tester.pump();

    expect(find.textContaining("Stopped."), findsOneWidget);
  });

  test("a rip starts with the folder it was given", () async {
    final bloc = RipBloc(
      disc: _album(),
      api: _bloc(FakeReader()).api,
      folder: "/music",
    );
    addTearDown(bloc.close);
    expect(bloc.state.folder, "/music");
  });

  testWidgets("the paths are previewed, and follow the template typed", (
    tester,
  ) async {
    final bloc = _bloc(FakeReader());
    addTearDown(bloc.close);
    await tester.pumpWidget(_host(bloc));
    expect(
      find.text("Kind of Blue/01 - Track 1.mp3"),
      findsOneWidget,
    );

    await tester.enterText(find.byType(TextField), "{album}/{title}");
    await tester.pumpAndSettle();
    expect(find.text("Kind of Blue/Track 1.mp3"), findsOneWidget);
    expect(find.text("Kind of Blue/Track 2.mp3"), findsOneWidget);
    expect(_settings.template, RipSettings.defaultTemplate);
  });

  testWidgets("the preview keeps clear of files already there", (tester) async {
    final folder = tempFolder("flowrip");
    addTearDown(() => folder.deleteSync(recursive: true));
    File(p.join(folder.path, "Track 1.mp3")).createSync();
    final bloc = _bloc(FakeReader());
    addTearDown(bloc.close);
    await tester.pumpWidget(_host(bloc, choose: () async => folder.path));
    await tester.enterText(find.byType(TextField), "{title}");
    await tester.tap(find.text("Choose folder…"));
    await tester.pumpAndSettle();
    expect(find.text("Track 1 (2).mp3"), findsOneWidget);
  });
}

class _SlowReader extends FakeReader {
  _SlowReader(this.gate);

  final Future<void> gate;

  @override
  Future<TrackPcm> open(InsertedDisc disc, int number) async {
    await gate;
    return super.open(disc, number);
  }
}
