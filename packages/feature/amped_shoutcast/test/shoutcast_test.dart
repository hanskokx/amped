import "dart:io";

import "package:amped_core/amped_core.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_shoutcast/amped_shoutcast.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

const _genres =
    '<response><statusCode>200</statusCode><data><genrelist>'
    '<genre name="Rock"/><genre name="Jazz"/></genrelist></data></response>';

String _stations(List<String> names) =>
    '<response><statusCode>200</statusCode><data><stationlist>'
    '<tunein base="/sbin/tunein-station.pls"/>'
    '${[for (var i = 0; i < names.length; i++) '<station name="${names[i]}" mt="audio/mpeg" id="${i + 1}" br="128" genre="Rock" ct="Artist - Song ${i + 1}" lc="${(i + 1) * 100}" logo=""/>'].join()}'
    '</stationlist></data></response>';

void main() {
  setUpAll(() => HttpOverrides.global = null);
  late HttpServer server;
  late List<Uri> requests;
  late int status;
  late String Function(Uri url) answer;

  setUp(() async {
    requests = [];
    status = 200;
    answer = (url) => switch (url.path) {
      "/legacy/genrelist" => _genres,
      "/legacy/genresearch" => _stations(["Jazz FM"]),
      "/legacy/stationsearch" => _stations(["Found"]),
      _ => _stations(["Alpha", "Beta"]),
    };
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

  ShoutcastApi api() =>
      ShoutcastApi(base: Uri.parse("http://127.0.0.1:${server.port}"));

  group("ShoutcastApi", () {
    test("reads the genres", () async {
      final result = await api().genres("KEY");
      expect(result.value, ["Rock", "Jazz"]);
      expect(requests.single.queryParameters["k"], "KEY");
    });

    test("reads a station's facts", () async {
      final stations = (await api().top("KEY")).value;
      expect(stations.map((s) => s.name), ["Alpha", "Beta"]);
      final beta = stations.last;
      expect(beta.id, 2);
      expect(beta.codec, "MP3");
      expect(beta.bitrate, 128);
      expect(beta.listeners, 200);
      expect(beta.nowPlaying, "Artist - Song 2");
      expect(beta.logo, isNull);
      expect(
        "${beta.tuneInUrl}",
        "https://yp.shoutcast.com/sbin/tunein-station.pls?id=2",
      );
    });

    test("asks for a genre and a search by their names", () async {
      await api().byGenre("KEY", "Hip Hop");
      await api().search("KEY", "jazz");
      expect(requests[0].queryParameters["genre"], "Hip Hop");
      expect(requests[1].queryParameters["search"], "jazz");
    });

    test("a refused key is an AuthError", () async {
      status = 403;
      expect((await api().top("KEY")).error, isA<AuthError>());
      status = 200;
      answer = (_) => "<response><statusCode>401</statusCode></response>";
      expect((await api().top("KEY")).error, isA<AuthError>());
    });

    test("a server error, an unreachable server and a bad body", () async {
      status = 500;
      expect((await api().top("KEY")).error, isA<NetworkError>());
      status = 200;
      answer = (_) => "not xml";
      expect((await api().top("KEY")).isFailure, isTrue);
      final port = server.port;
      await server.close(force: true);
      final offline = ShoutcastApi(base: Uri.parse("http://127.0.0.1:$port"));
      expect((await offline.top("KEY")).error, isA<NetworkError>());
    });

    test("names other formats and leaves out a station with no id", () {
      const aac = ShoutcastStation(id: 1, name: "A", mimeType: "audio/aacp");
      const ogg = ShoutcastStation(id: 2, name: "O", mimeType: "audio/ogg");
      const none = ShoutcastStation(id: 3, name: "N");
      expect([aac.codec, ogg.codec, none.codec], ["AAC", "OGG", ""]);
      expect(ShoutcastStation.fromJson({"id": "x"}), isNull);
      expect(ShoutcastStation.fromJson(aac.toJson()), aac);
    });
  });

  group("the explorer", () {
    late FakeApi fake;
    late KeyValueStore store;
    late MemorySecureStore secrets;
    late ShoutcastBloc bloc;
    late List<String> played;
    late List<String> added;

    setUp(() {
      store = MemoryKeyValueStore();
      secrets = MemorySecureStore();
      played = [];
      added = [];
      fake = FakeApi();
    });

    Future<void> open(WidgetTester tester) async {
      bloc = ShoutcastBloc(api: fake, store: store, secrets: secrets);
      addTearDown(bloc.close);
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: ShoutcastFlow(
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

    testWidgets("asks for a key, then lists the top stations and genres", (
      tester,
    ) async {
      await open(tester);
      expect(find.text("A Shoutcast developer key is needed"), findsOneWidget);
      await tester.enterText(find.byType(TextField), " KEY ");
      await tester.tap(find.text("Use this key"));
      await settle(tester);
      expect(find.text("Alpha"), findsOneWidget);
      expect(find.text("Rock"), findsOneWidget);
      expect(
        find.textContaining("Rock · MP3 128 kbps · 100 listeners"),
        findsOneWidget,
      );
      expect(
        find.textContaining("Now playing: Artist - Song 1"),
        findsOneWidget,
      );
      expect(await secrets.read("amped.shoutcast_key"), "KEY");
    });

    testWidgets("goes straight to the stations when a key is saved", (
      tester,
    ) async {
      await secrets.write("amped.shoutcast_key", "KEY");
      await open(tester);
      await settle(tester);
      expect(find.text("Beta"), findsOneWidget);
      expect(find.text("1 listener"), findsOneWidget);
    });

    testWidgets("picks a genre and searches", (tester) async {
      await secrets.write("amped.shoutcast_key", "KEY");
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

    testWidgets("says when nothing was found", (tester) async {
      await secrets.write("amped.shoutcast_key", "KEY");
      fake.stations = [];
      await open(tester);
      await settle(tester);
      expect(find.text("No stations found."), findsOneWidget);
    });

    testWidgets("says when the directory can't be reached and retries", (
      tester,
    ) async {
      await secrets.write("amped.shoutcast_key", "KEY");
      fake.failure = const NetworkError("down");
      await open(tester);
      await settle(tester);
      expect(find.textContaining("Can't reach"), findsOneWidget);
      fake.failure = null;
      await tester.tap(find.text("Try again"));
      await settle(tester);
      expect(find.text("Alpha"), findsOneWidget);
    });

    testWidgets("asks again for a key the directory refused", (tester) async {
      await secrets.write("amped.shoutcast_key", "BAD");
      fake.failure = const AuthError("no");
      await open(tester);
      await settle(tester);
      expect(find.textContaining("did not accept this key"), findsOneWidget);
    });

    testWidgets("plays, adds and keeps a station as a favorite", (
      tester,
    ) async {
      await secrets.write("amped.shoutcast_key", "KEY");
      await open(tester);
      await settle(tester);
      await tester.tap(find.byTooltip("Add to playlist").first);
      await tester.tap(find.byTooltip("Play").last);
      await tester.tap(find.byTooltip("Keep as a favorite").first);
      await tester.pump();
      expect(added, ["Alpha"]);
      expect(played, ["Beta"]);
      expect(store.getStringList("amped.shoutcast_favorites"), hasLength(1));

      await tester.tap(find.text("Favorites"));
      await tester.pump();
      expect(find.text("Alpha"), findsOneWidget);
      expect(find.text("Beta"), findsNothing);
      await tester.tap(find.byTooltip("Remove from favorites"));
      await tester.pump();
      expect(find.textContaining("No favorites yet"), findsOneWidget);
      expect(store.getStringList("amped.shoutcast_favorites"), isEmpty);
    });

    testWidgets("keeps favorites between visits and forgets the key", (
      tester,
    ) async {
      await secrets.write("amped.shoutcast_key", "KEY");
      await store.setStringList("amped.shoutcast_favorites", [
        '{"id":7,"name":"Kept"}',
        "not json",
      ]);
      await open(tester);
      await settle(tester);
      expect(bloc.state.favorites.map((s) => s.name), ["Kept"]);
      await tester.tap(find.text("Remove key"));
      await tester.pump();
      expect(find.text("A Shoutcast developer key is needed"), findsOneWidget);
      expect(await secrets.read("amped.shoutcast_key"), isNull);
    });
  });
}

/// The directory, answering from memory.
class FakeApi extends ShoutcastApi {
  List<ShoutcastStation> stations = const [
    ShoutcastStation(
      id: 1,
      name: "Alpha",
      genre: "Rock",
      mimeType: "audio/mpeg",
      bitrate: 128,
      listeners: 100,
      nowPlaying: "Artist - Song 1",
    ),
    ShoutcastStation(id: 2, name: "Beta", listeners: 1),
  ];
  AppError? failure;
  final List<String> calls = [];

  Result<List<ShoutcastStation>, AppError> _answer(
    List<ShoutcastStation> found,
  ) => failure == null ? Result.ok(found) : Result.error(failure!);

  @override
  Future<Result<List<String>, AppError>> genres(String key) async =>
      Result.ok(const ["Rock", "Jazz"]);

  @override
  Future<Result<List<ShoutcastStation>, AppError>> top(String key) async =>
      _answer(stations);

  @override
  Future<Result<List<ShoutcastStation>, AppError>> byGenre(
    String key,
    String genre,
  ) async {
    calls.add("genre $genre");
    return _answer(const [ShoutcastStation(id: 3, name: "Jazz FM")]);
  }

  @override
  Future<Result<List<ShoutcastStation>, AppError>> search(
    String key,
    String query,
  ) async {
    calls.add("search $query");
    return _answer(const [ShoutcastStation(id: 4, name: "Found")]);
  }
}
