import "package:amped/src/common/radio_library_page.dart";
import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_core/amped_core.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_library_browser/amped_library_browser.dart";
import "package:amped_radio/amped_radio.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter/gestures.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:window_dock/window_dock.dart";

class _Directory extends RadioBrowserApi {
  AppError? failure;
  final List<String> calls = [];

  @override
  Future<Result<List<String>, AppError>> genres() async =>
      const Result.ok(["Rock", "Jazz"]);

  Result<List<RadioStation>, AppError> _answer(List<RadioStation> found) =>
      failure == null ? Result.ok(found) : Result.error(failure!);

  @override
  Future<Result<List<RadioStation>, AppError>> top() async => _answer(const [
    RadioStation(
      id: "1",
      name: "Zed",
      streamUrl: "http://z",
      genre: "Rock",
      codec: "MP3",
      bitrate: 128,
    ),
    RadioStation(id: "2", name: "Alpha", streamUrl: "http://a"),
  ]);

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
    return _answer(const []);
  }
}

void main() {
  late _Directory directory;
  late MemoryKeyValueStore store;
  late RadioBloc bloc;
  late List<String> played;
  late List<String> added;
  late List<NativeMenuItem> menu;
  late bool headed;
  late Widget heading;
  LibraryViewSettings? saved;

  setUp(() {
    directory = _Directory();
    store = MemoryKeyValueStore();
    played = [];
    added = [];
    menu = [];
    headed = false;
    saved = null;
  });

  Future<void> open(WidgetTester tester, {bool favorites = false}) async {
    bloc = RadioBloc(directory: directory, store: store);
    addTearDown(bloc.close);
    final text = lookupRadioLocalizations(const Locale("en"));
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [
          ...AppLocalizations.localizationsDelegates,
          LibraryBrowserLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: LibraryView(
          library: MediaLibrary(readTags: (files) async => const []),
          sections: [
            LibrarySourceSection(
              id: "radio",
              kind: LibrarySourceKind.radio,
              sources: [
                LibrarySource(
                  id: "r",
                  label: "Stations",
                  page: (_) => RadioLibraryPage(
                    bloc: bloc,
                    favorites: favorites,
                    text: text,
                    onPlay: (station) => played.add(station.name),
                    onAdd: (station) => added.add(station.name),
                    stationItems: (station) => [
                      NativeMenuItem(label: "Mark ${station.name}"),
                    ],
                  ),
                ),
              ],
            ),
          ],
          settings: const LibraryViewSettings(treeWidth: 80, sourceId: "r"),
          onSettingsChanged: (settings) => saved = settings,
          colors: const PlEditConfig(),
          localizations: lookupAppLocalizations(const Locale("en")),
          onShowChoices: (items) => menu = items,
          onShowHeadedChoices: headed
              ? (header, items) {
                  heading = header;
                  menu = items;
                }
              : null,
          onPlay: (_) {},
          onEnqueue: (_) {},
          onAddMedia: () {},
          onContextMenu: (_) {},
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> doubleClick(WidgetTester tester, Finder row) async {
    await tester.tap(row);
    await tester.pump(kDoubleTapMinTime);
    await tester.tap(row);
    await tester.pumpAndSettle();
  }

  double top(WidgetTester tester, String name) =>
      tester.getTopLeft(find.text(name)).dy;

  testWidgets("a click picks a station and a double-click plays it", (
    tester,
  ) async {
    await open(tester);
    await tester.tap(find.text("Alpha"));
    await tester.pumpAndSettle();
    expect(played, isEmpty);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(played, ["Alpha"]);
    await doubleClick(tester, find.text("Zed"));
    expect(played, ["Alpha", "Zed"]);
    expect(find.text("MP3 128 kbps"), findsOneWidget);
  });

  testWidgets("a station's menu can be headed by the station", (tester) async {
    headed = true;
    await open(tester);
    await tester.tap(find.text("Zed"), buttons: kSecondaryButton);
    await tester.pumpAndSettle();
    expect(menu, isNotNull);

    await tester.pumpWidget(MaterialApp(home: Material(child: heading)));
    expect(find.text("Zed"), findsOneWidget);
    expect(find.textContaining("kbps"), findsOneWidget);
  });

  testWidgets("a right click offers to play, add and keep", (tester) async {
    await open(tester);
    await tester.tap(find.text("Alpha"), buttons: kSecondaryButton);
    await tester.pumpAndSettle();
    expect(menu.map((item) => item.label), [
      "Play",
      "Add to playlist",
      "Keep as a favorite",
      "",
      "Mark Alpha",
    ]);
    menu[1].onSelected!();
    menu[2].onSelected!();
    await tester.pumpAndSettle();
    expect(added, ["Alpha"]);
    expect(bloc.state.favorites.map((s) => s.name), ["Alpha"]);
  });

  testWidgets("a heading sorts, then reverses, then lets go", (tester) async {
    await open(tester);
    expect(top(tester, "Zed"), lessThan(top(tester, "Alpha")));
    await tester.tap(find.text("Station"));
    await tester.pumpAndSettle();
    expect(top(tester, "Alpha"), lessThan(top(tester, "Zed")));
    await tester.tap(find.text("Station ↑"));
    await tester.pumpAndSettle();
    expect(top(tester, "Zed"), lessThan(top(tester, "Alpha")));
    await tester.tap(find.text("Station ↓"));
    await tester.pumpAndSettle();
    expect(find.text("Station"), findsOneWidget);
  });

  testWidgets("a genre is picked in the pane and typing searches", (
    tester,
  ) async {
    await open(tester);
    await tester.tap(find.text("Jazz"));
    await tester.pumpAndSettle();
    expect(find.text("Jazz FM"), findsOneWidget);
    await tester.enterText(find.byType(EditableText), "blues");
    await tester.pump(RadioLibraryPage.searchDelay);
    await tester.pumpAndSettle();
    expect(directory.calls, ["genre Jazz", "search blues"]);
    expect(find.text("No stations found."), findsOneWidget);
  });

  testWidgets("a directory that can't be reached can be asked again", (
    tester,
  ) async {
    directory.failure = const NetworkError("down");
    await open(tester);
    expect(find.textContaining("Can't reach"), findsOneWidget);
    directory.failure = null;
    await tester.tap(find.text("Try again"));
    await tester.pumpAndSettle();
    expect(find.text("Alpha"), findsOneWidget);
  });

  testWidgets("the favorites page lists only those and lets one go", (
    tester,
  ) async {
    await store.setStringList("amped.radio_favorites", [
      '{"id":"x:7","name":"Kept","streamUrl":"http://k"}',
    ]);
    await open(tester, favorites: true);
    expect(find.text("Kept"), findsOneWidget);
    expect(find.text("Alpha"), findsNothing);
    expect(find.text("Top stations"), findsNothing);
    await tester.tap(find.byKey(const ValueKey("station-favorite:x:7")));
    await tester.pumpAndSettle();
    expect(find.textContaining("No favorites yet"), findsOneWidget);
  });

  testWidgets("the logos view is remembered", (tester) async {
    await open(tester);
    await tester.tap(find.byKey(const ValueKey("layout-button:covers")));
    await tester.pumpAndSettle();
    expect(find.byType(CoverGrid), findsOneWidget);
    expect(saved?.stationLayout, MusicLayout.covers);
  });
}
