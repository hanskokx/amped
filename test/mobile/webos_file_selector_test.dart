import "dart:io";

import "package:amped/src/mobile/webos_file_selector.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:file_selector_platform_interface/file_selector_platform_interface.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

void main() {
  late Directory root;
  late GlobalKey<NavigatorState> navigator;
  late WebOSFileSelector selector;

  void file(String name) => File("${root.path}/$name")
    ..createSync(recursive: true)
    ..writeAsStringSync("x");

  setUp(() {
    root = Directory.systemTemp.createTempSync("webos_files");
    navigator = GlobalKey();
    selector = WebOSFileSelector(
      context: () => navigator.currentContext,
      root: root.path,
    );
    file("music/one.mp3");
    file("music/two.flac");
    file("music/notes.txt");
    file(".hidden/secret.mp3");
  });

  tearDown(() => root.deleteSync(recursive: true));

  Future<void> pump(WidgetTester tester) => tester.pumpWidget(
    MaterialApp(
      navigatorKey: navigator,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const SizedBox(),
    ),
  );

  const audio = [
    XTypeGroup(label: "audio", mimeTypes: ["audio/*"]),
  ];

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  test("starts where webOS says the user's files are", () {
    expect(webOSMediaFolder(const {}), "/media/internal");
    expect(
      webOSMediaFolder(const {"FLUTTER_WEBOS_MEDIA": "/elsewhere"}),
      "/elsewhere",
    );
  });

  testWidgets("picks sounds out of the folders, in name order", (tester) async {
    await pump(tester);
    final picked = selector.openFiles(acceptedTypeGroups: audio);
    await tester.pumpAndSettle();

    expect(find.text(".hidden"), findsNothing);
    await tap(tester, "music");
    expect(find.text("notes.txt"), findsNothing);
    await tap(tester, "two.flac");
    await tap(tester, "one.mp3");
    await tap(tester, "OK");

    expect((await picked).map((f) => f.name), ["one.mp3", "two.flac"]);
  });

  testWidgets("one file is picked by tapping it", (tester) async {
    await pump(tester);
    final picked = selector.openFile();
    await tester.pumpAndSettle();

    await tap(tester, "music");
    await tap(tester, "notes.txt");

    expect((await picked)?.path, "${root.path}/music/notes.txt");
  });

  testWidgets("picks the folder that is open", (tester) async {
    await pump(tester);
    final picked = selector.getDirectoryPath();
    await tester.pumpAndSettle();

    await tap(tester, "music");
    await tap(tester, "Add folder");

    expect(await picked, "${root.path}/music");
  });

  testWidgets("goes back up, but not above where it starts", (tester) async {
    await pump(tester);
    final picked = selector.getDirectoryPath();
    await tester.pumpAndSettle();

    expect(find.byTooltip("Back"), findsNothing);
    await tap(tester, "music");
    await tester.tap(find.byTooltip("Back"));
    await tester.pumpAndSettle();
    expect(find.text("music"), findsOneWidget);
    await tap(tester, "Cancel");

    expect(await picked, isNull);
  });

  testWidgets("the back gesture goes up a folder, then closes", (tester) async {
    await pump(tester);
    final picked = selector.getDirectoryPath();
    await tester.pumpAndSettle();
    await tap(tester, "music");

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text("music"), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(await picked, isNull);
  });

  testWidgets("a folder that can't be read shows as empty", (tester) async {
    await pump(tester);
    final picked = selector.openFiles();
    await tester.pumpAndSettle();
    Directory("${root.path}/music").deleteSync(recursive: true);

    await tap(tester, "music");
    expect(find.byType(CheckboxListTile), findsNothing);
    await tap(tester, "Cancel");

    expect(await picked, isEmpty);
  });

  testWidgets("with no screen to ask on, nothing is picked", (tester) async {
    expect(await selector.openFile(), isNull);
    expect(await selector.openFiles(), isEmpty);
    expect(await selector.getDirectoryPath(), isNull);
  });
}
