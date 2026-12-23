import "dart:io";

import "package:amped_core/amped_core.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_radio/amped_radio.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter/gestures.dart" show kSecondaryButton;
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:window_dock/window_dock.dart";

void main() {
  setUpAll(() => HttpOverrides.global = null);
  late HttpServer server;
  late List<Uri> requests;
  late int status;
  late String Function(Uri url) answer;

  setUp(() async {
    requests = [];
    status = 200;
    answer = (_) => "[]";
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      requests.add(request.uri);
      request.response
        ..statusCode = status
        ..write(answer(request.uri));
      await request.response.close();
    });
  });
  tearDown(() => server.close(force: true));

  group("RadioBrowserApi", () {
    RadioBrowserApi api() =>
        RadioBrowserApi(base: Uri.parse("http://127.0.0.1:${server.port}"));

    const stations =
        '[{"stationuuid":"u1","name":" Jazz One ","url":"http://x/pls", '
        '"url_resolved":"http://x/stream","favicon":"http://x/i.png",'
        '"tags":"jazz, smooth ,,lounge","codec":"mp3","bitrate":192,"hls":0}, '
        '{"stationuuid":"u2","name":"Live","url":"http://y/a.m3u8","hls":1}, '
        '{"stationuuid":"u3","name":"Plain","url":"http://z/s","url_resolved":"",'
        '"favicon":"","codec":"","bitrate":"x","hls":0}, '
        '{"name":"No id","url":"http://n"}, '
        '{"stationuuid":"u4","name":"Odd","url":"ftp://n"}]';

    test("reads the stations and what they say of themselves", () async {
      answer = (_) => stations;
      final list = (await api().top()).value;
      expect(list.map((s) => s.name), ["Jazz One", "Plain"]);
      final jazz = list.first;
      expect(jazz.id, "radiobrowser:u1");
      expect(jazz.streamUrl, "http://x/stream");
      expect(jazz.genre, "jazz, smooth");
      expect(jazz.codec, "MP3");
      expect(jazz.bitrate, 192);
      expect(jazz.logo, "http://x/i.png");
      expect(list.last.streamUrl, "http://z/s");
      expect(list.last.logo, isNull);
      expect(list.last.bitrate, 0);
      expect(requests.single.queryParameters["hidebroken"], "true");
      expect(requests.single.queryParameters["order"], "clickcount");
    });

    test("asks for a genre and a search by their names", () async {
      answer = (_) => "[]";
      await api().byGenre("hip hop");
      await api().search("jazz");
      expect(requests[0].queryParameters["tag"], "hip hop");
      expect(requests[0].queryParameters["tagExact"], "true");
      expect(requests[1].queryParameters["name"], "jazz");
    });

    test("names a stream by its address, keeping offline stations", () async {
      answer = (_) => stations;
      final list = (await api().byUrl("http://x/stream")).value;
      expect(list.map((s) => s.name), ["Jazz One", "Plain"]);
      expect(requests.single.path, "/json/stations/byurl");
      expect(requests.single.queryParameters["url"], "http://x/stream");
      expect(
        requests.single.queryParameters.containsKey("hidebroken"),
        isFalse,
      );
    });

    test("lists the genres that are words", () async {
      answer = (_) => '[{"name":"jazz"},{"name":"90"},{"name":"x"},{"x":1}]';
      expect((await api().genres()).value, ["jazz"]);
    });

    test("a station is told apart by its id", () {
      const a = RadioStation(id: "a", name: "A", streamUrl: "http://a");
      const renamed = RadioStation(id: "a", name: "B", streamUrl: "http://b");
      expect(a, renamed);
      expect({a, renamed}, hasLength(1));
      expect(
        a == const RadioStation(id: "b", name: "A", streamUrl: "http://a"),
        isFalse,
      );
    });

    test("leaves out a station with no id and reads a saved one", () {
      const aac = RadioStation(id: "a", name: "A", streamUrl: "http://a");
      expect(RadioStation.fromJson({"id": "x"}), isNull);
      expect(RadioStation.fromJson(aac.toJson()), aac);
    });

    test(
      "a server error, an unreachable server and a body that is no list fail",
      () async {
        status = 503;
        expect((await api().top()).error, isA<NetworkError>());
        status = 200;
        answer = (_) => "{}";
        expect((await api().top()).isFailure, isTrue);
        final port = server.port;
        await server.close(force: true);
        final offline = RadioBrowserApi(
          base: Uri.parse("http://127.0.0.1:$port"),
        );
        expect((await offline.top()).error, isA<NetworkError>());
      },
    );
  });

  group("keeping streams", () {
    late KeyValueStore store;
    late RadioBloc bloc;

    setUp(() {
      store = MemoryKeyValueStore();
      bloc = RadioBloc(directory: RadioBrowserApi(), store: store);
    });

    tearDown(() => bloc.close());

    test("knows a stream by the station that plays it, else makes one", () {
      expect(RadioStation.isStream("http://a.test/live"), isTrue);
      expect(RadioStation.isStream("source:plex/1"), isFalse);
      expect(RadioStation.isStream("/music/a.mp3"), isFalse);
      final made = bloc.stationFor("http://a.test/live", title: " Jazz FM ");
      expect(made.name, "Jazz FM");
      expect(made.id, "stream:http://a.test/live");
      expect(bloc.stationFor("http://a.test/live").name, "a.test");
    });

    test("knows the streams it keeps, and none it does not", () async {
      expect(bloc.knownStationFor("http://a.test/live"), isNull);
      final jazz = bloc.stationFor("http://a.test/live", title: "Jazz FM");
      bloc.add(RadioStationsKept([jazz]));
      await bloc.stream.firstWhere((s) => s.favorites.isNotEmpty);
      expect(bloc.knownStationFor("http://a.test/live"), jazz);
      expect(bloc.knownStationFor("http://b.test/live"), isNull);
    });

    test("keeps and drops streams, each once, and remembers them", () async {
      final jazz = bloc.stationFor("http://a.test/live", title: "Jazz FM");
      bloc
        ..add(RadioStationsKept([jazz, jazz]))
        ..add(RadioStationsKept([jazz]));
      await bloc.stream.firstWhere((s) => s.favorites.isNotEmpty);
      await pumpEventQueue();
      expect(bloc.state.favorites, [jazz]);
      expect(store.getStringList("amped.radio_favorites"), hasLength(1));
      // A station of the directory with the same stream is the same favorite.
      const same = RadioStation(
        id: "radiobrowser:9",
        name: "Jazz FM",
        streamUrl: "http://a.test/live",
      );
      expect(bloc.state.isFavorite(same), isTrue);
      expect(bloc.stationFor("http://a.test/live"), jazz);
      bloc.add(const RadioStationsDropped([same]));
      await bloc.stream.firstWhere((s) => s.favorites.isEmpty);
      expect(store.getStringList("amped.radio_favorites"), isEmpty);
    });

    test("a new bloc starts with the favorites already read", () async {
      await store.setStringList("amped.radio_favorites", [
        '{"id":"x:7","name":"Kept","streamUrl":"http://k"}',
      ]);
      final again = RadioBloc(directory: RadioBrowserApi(), store: store);
      addTearDown(again.close);
      expect(again.state.favorites.single.name, "Kept");
      expect(again.state.ready, isFalse);
    });
  });

  group("the explorer", () {
    late FakeDirectory fake;
    late KeyValueStore store;
    late RadioBloc bloc;
    late List<String> played;
    late List<String> added;

    setUp(() {
      store = MemoryKeyValueStore();
      played = [];
      added = [];
      fake = FakeDirectory();
    });

    Future<void> open(WidgetTester tester) async {
      bloc = RadioBloc(directory: fake, store: store);
      addTearDown(bloc.close);
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: RadioFlow(
              bloc: bloc,
              onPlay: (station) => played.add(station.name),
              onAdd: (station) => added.add(station.name),
            ),
          ),
        ),
      );
      await tester.pump();
    }

    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 5; i++) {
        await tester.pump();
      }
    }

    testWidgets("lists the top stations and genres", (tester) async {
      await open(tester);
      await settle(tester);
      expect(find.text("Alpha"), findsOneWidget);
      expect(find.text("Beta"), findsOneWidget);
      expect(find.text("Rock"), findsWidgets);
      expect(find.text("Rock · MP3 128 kbps"), findsOneWidget);
    });

    testWidgets("picks a genre and searches", (tester) async {
      await open(tester);
      await settle(tester);
      await tester.tap(find.text("Jazz"));
      await settle(tester);
      expect(find.text("Jazz FM"), findsOneWidget);
      expect(fake.calls.last, "genre Jazz");
      await tester.enterText(find.byType(TextField), "blues");
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await settle(tester);
      expect(find.text("Found"), findsOneWidget);
      expect(fake.calls.last, "search blues");
      await tester.enterText(find.byType(TextField), " ");
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await settle(tester);
      expect(find.text("Alpha"), findsOneWidget);
    });

    testWidgets("typing filters the list once the typing pauses", (
      tester,
    ) async {
      await open(tester);
      await settle(tester);
      await tester.enterText(find.byType(TextField), "blues");
      await tester.pump(const Duration(milliseconds: 200));
      // The typing has not paused long enough to search yet.
      expect(fake.calls, isEmpty);
      await tester.pump(const Duration(milliseconds: 400));
      await settle(tester);
      expect(find.text("Found"), findsOneWidget);
      expect(find.text("Alpha"), findsNothing);
      expect(fake.calls.last, "search blues");
    });

    testWidgets("a list picked while the typing still waits wins", (
      tester,
    ) async {
      await open(tester);
      await settle(tester);
      await tester.enterText(find.byType(TextField), "blu");
      await tester.tap(find.text("Jazz"));
      await settle(tester);
      await tester.pump(const Duration(milliseconds: 400));
      await settle(tester);
      expect(bloc.state.list, RadioList.genre);
      expect(find.text("Jazz FM"), findsOneWidget);
      expect(fake.calls.last, "genre Jazz");
    });

    testWidgets("says when nothing was found", (tester) async {
      fake.stations = [];
      await open(tester);
      await settle(tester);
      expect(find.text("No stations found."), findsOneWidget);
    });

    testWidgets("says when the directory can't be reached and retries", (
      tester,
    ) async {
      fake.failure = const NetworkError("down");
      await open(tester);
      await settle(tester);
      expect(find.textContaining("Can't reach"), findsOneWidget);
      fake.failure = null;
      await tester.tap(find.text("Try again"));
      await settle(tester);
      expect(find.text("Alpha"), findsOneWidget);
    });

    testWidgets("plays, adds and keeps a station as a favorite", (
      tester,
    ) async {
      await open(tester);
      await settle(tester);
      await tester.tap(find.byTooltip("Add to playlist").first);
      await tester.tap(find.byTooltip("Play").last);
      await tester.tap(find.byTooltip("Keep as a favorite").first);
      await tester.pump();
      expect(added, ["Alpha"]);
      expect(played, ["Beta"]);
      expect(store.getStringList("amped.radio_favorites"), hasLength(1));

      await tester.tap(find.text("Favorites"));
      await tester.pump();
      expect(find.text("Alpha"), findsOneWidget);
      expect(find.text("Beta"), findsNothing);
      await tester.tap(find.byTooltip("Remove from favorites"));
      await tester.pump();
      expect(find.textContaining("No favorites yet"), findsOneWidget);
      expect(store.getStringList("amped.radio_favorites"), isEmpty);
    });

    testWidgets("goes back to the top stations and plays a tapped station", (
      tester,
    ) async {
      fake.stations = const [
        RadioStation(
          id: "radiobrowser:1",
          name: "Alpha",
          streamUrl: "http://a",
          logo: "http://127.0.0.1:1/logo.png",
        ),
      ];
      await open(tester);
      await settle(tester);
      await tester.tap(find.text("Jazz"));
      await settle(tester);
      expect(find.text("Alpha"), findsNothing);
      await tester.tap(find.text("Top stations"));
      await settle(tester);
      await tester.tap(find.text("Alpha"));
      await tester.pump();
      expect(played, ["Alpha"]);
    });

    Future<void> openPage(
      WidgetTester tester, {
      required bool favorites,
    }) async {
      bloc = RadioBloc(directory: fake, store: store);
      addTearDown(bloc.close);
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: RadioLibraryFlow(
              bloc: bloc,
              favorites: favorites,
              onPlay: (station) => played.add(station.name),
              onAdd: (station) => added.add(station.name),
              foreground: const Color(0xFFEEEEEE),
              background: const Color(0xFF111111),
              accent: const Color(0xFF00AAFF),
            ),
          ),
        ),
      );
      await tester.pump();
    }

    testWidgets("the library's browser page lists the directory, with the "
        "favorites left to their own page", (tester) async {
      await store.setStringList("amped.radio_favorites", [
        '{"id":"x:7","name":"Kept","streamUrl":"http://k"}',
      ]);
      await openPage(tester, favorites: false);
      await settle(tester);
      expect(find.text("Alpha"), findsOneWidget);
      expect(find.text("Top stations"), findsOneWidget);
      expect(find.text("Favorites"), findsNothing);
      expect(find.text("Kept"), findsNothing);
    });

    testWidgets("the library's favorites page lists the kept stations, and "
        "lets one go", (tester) async {
      await store.setStringList("amped.radio_favorites", [
        '{"id":"x:7","name":"Kept","streamUrl":"http://k"}',
      ]);
      await openPage(tester, favorites: true);
      await settle(tester);
      expect(find.text("Kept"), findsOneWidget);
      expect(find.text("Alpha"), findsNothing);
      await tester.tap(find.byTooltip("Play"));
      expect(played, ["Kept"]);
      await tester.tap(find.byTooltip("Remove from favorites"));
      await tester.pump();
      expect(find.textContaining("No favorites yet"), findsOneWidget);
    });

    testWidgets("a right click hands a station's menu to a host with no "
        "Navigator, as the desktop's library has none", (tester) async {
      var menu = <NativeMenuItem>[];
      bloc = RadioBloc(directory: fake, store: store);
      addTearDown(bloc.close);
      final entry = OverlayEntry(
        builder: (context) => RadioLibraryFlow(
          bloc: bloc,
          favorites: false,
          onPlay: (station) => played.add(station.name),
          onAdd: (station) => added.add(station.name),
          onShowChoices: (choices) => menu = choices,
          foreground: const Color(0xFFEEEEEE),
          background: const Color(0xFF111111),
          accent: const Color(0xFF00AAFF),
        ),
      );
      addTearDown(entry.dispose);
      addTearDown(entry.remove);
      await tester.pumpWidget(
        Localizations(
          locale: const Locale("en"),
          delegates: const [
            DefaultWidgetsLocalizations.delegate,
            DefaultMaterialLocalizations.delegate,
          ],
          child: MediaQuery(
            data: const MediaQueryData(size: Size(800, 600)),
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Overlay(initialEntries: [entry]),
            ),
          ),
        ),
      );
      await settle(tester);
      await tester.tap(find.text("Alpha"), buttons: kSecondaryButton);
      await tester.pump();
      expect(menu.map((item) => item.label), [
        "Play",
        "Add to playlist",
        "Keep as a favorite",
      ]);
      for (final item in menu) {
        item.onSelected!();
      }
      await tester.pump();
      expect(played, ["Alpha"]);
      expect(added, ["Alpha"]);
      expect(bloc.state.favorites.single.name, "Alpha");
    });

    testWidgets("a browser page left on the favorites goes back to the top "
        "stations", (tester) async {
      bloc = RadioBloc(directory: fake, store: store)
        ..add(const RadioStarted())
        ..add(const RadioFavoritesChosen());
      addTearDown(bloc.close);
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: RadioLibraryFlow(
              bloc: bloc,
              favorites: false,
              onPlay: (_) {},
              onAdd: (_) {},
              foreground: const Color(0xFFEEEEEE),
              background: const Color(0xFF111111),
              accent: const Color(0xFF00AAFF),
            ),
          ),
        ),
      );
      await settle(tester);
      expect(bloc.state.list, RadioList.top);
      expect(find.text("Alpha"), findsOneWidget);
    });

    testWidgets("a right click on a station offers to keep it, and a click on "
        "the choice keeps it", (tester) async {
      await openPage(tester, favorites: false);
      await settle(tester);
      await tester.tap(find.text("Alpha"), buttons: kSecondaryButton);
      await tester.pumpAndSettle();
      expect(find.text("Keep as a favorite"), findsWidgets);
      await tester.tap(find.text("Keep as a favorite").last);
      await tester.pumpAndSettle();
      expect(bloc.state.favorites.map((s) => s.name), ["Alpha"]);
      expect(store.getStringList("amped.radio_favorites"), hasLength(1));
      // The menu now offers to let it go.
      await tester.tap(find.text("Alpha"), buttons: kSecondaryButton);
      await tester.pumpAndSettle();
      expect(find.text("Remove from favorites"), findsWidgets);
    });

    testWidgets("a long press on a station opens the menu, which can add it "
        "to the playlist", (tester) async {
      await openPage(tester, favorites: false);
      await settle(tester);
      await tester.longPress(find.text("Beta"));
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.text("Add to playlist").last);
      await tester.pump(const Duration(seconds: 1));
      expect(added, ["Beta"]);
    });

    testWidgets("the menu plays a station too", (tester) async {
      await openPage(tester, favorites: false);
      await settle(tester);
      await tester.longPress(find.text("Alpha"));
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.text("Play").last);
      await tester.pump(const Duration(seconds: 1));
      expect(played, ["Alpha"]);
    });

    testWidgets("keeps favorites between visits", (tester) async {
      await store.setStringList("amped.radio_favorites", [
        '{"id":"x:7","name":"Kept","streamUrl":"http://k"}',
        "not json",
      ]);
      await open(tester);
      await settle(tester);
      expect(bloc.state.favorites.map((s) => s.name), ["Kept"]);
    });
  });
}

/// The directory, answering from memory.
class FakeDirectory extends RadioBrowserApi {
  List<RadioStation> stations = const [
    RadioStation(
      id: "radiobrowser:1",
      streamUrl: "http://a",
      name: "Alpha",
      genre: "Rock",
      codec: "MP3",
      bitrate: 128,
    ),
    RadioStation(id: "radiobrowser:2", name: "Beta", streamUrl: "http://b"),
  ];
  AppError? failure;
  final List<String> calls = [];

  Result<List<RadioStation>, AppError> _answer(List<RadioStation> found) =>
      failure == null ? Result.ok(found) : Result.error(failure!);

  @override
  Future<Result<List<String>, AppError>> genres() async =>
      const Result.ok(["Rock", "Jazz"]);

  @override
  Future<Result<List<RadioStation>, AppError>> top() async => _answer(stations);

  @override
  Future<Result<List<RadioStation>, AppError>> byGenre(String genre) async {
    calls.add("genre $genre");
    return _answer(const [
      RadioStation(id: "j", name: "Jazz FM", streamUrl: "http://j"),
    ]);
  }

  @override
  Future<Result<List<RadioStation>, AppError>> search(String query) async {
    calls.add("search $query");
    return _answer(const [
      RadioStation(id: "f", name: "Found", streamUrl: "http://f"),
    ]);
  }
}
