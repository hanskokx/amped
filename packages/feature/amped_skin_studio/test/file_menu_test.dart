import "dart:typed_data";

import "package:amped_skin_project/amped_skin_project.dart";
import "package:amped_skin_studio/amped_skin_studio.dart";
import "package:amped_skin_studio/src/screens/nothing_open.dart";
import "package:flutter/gestures.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "support.dart";

Future<void> _menu(WidgetTester tester, String file, String entry) async {
  await tester.tap(find.text(file).first, buttons: kSecondaryButton);
  await tester.pumpAndSettle();
  await tester.tap(find.text(entry));
  await tester.pumpAndSettle();
}

Future<void> _type(WidgetTester tester, String name, String confirm) async {
  await tester.enterText(find.byType(EditableText).last, name);
  await tester.tap(find.text(confirm).last);
  await tester.pumpAndSettle();
}

void main() {
  test("a new script compiles, and XML is well formed", () {
    final c = SkinStudioController(sampleProject());
    addTearDown(c.dispose);
    expect(c.createFile("scripts/new.m"), "scripts/new.m");
    expect(c.compileActive(), isA<Compiled>());
    expect(c.createFile("extra.xml"), "extra.xml");
    expect(c.textOf("extra.xml"), contains("</WasabiXML>"));
    expect(c.createFile("extra.xml"), isNull);
    expect(c.createFile("../out.m"), isNull);
  });

  test("files are duplicated, pasted, renamed and deleted", () {
    final c = SkinStudioController(sampleProject());
    addTearDown(c.dispose);
    expect(c.hasUnsavedChanges, isFalse);
    c.duplicateFile("notes.txt");
    c.duplicateFile("notes.txt");
    expect(c.textOf("notes copy.txt"), "hello");
    expect(c.textOf("notes copy 2.txt"), "hello");
    c.copyFile("notes.txt");
    c.pasteFile("scripts");
    expect(c.textOf("scripts/notes.txt"), "hello");
    c.debug.toggleBreakpoint("scripts/main.m", 2);
    c.open("scripts/main.m");
    expect(c.renameFile("scripts/main.m", "notes.txt"), isFalse);
    expect(c.renameFile("scripts/main.m", "scripts/other.m"), isTrue);
    expect(c.activePath, "scripts/other.m");
    expect(c.debug.breakpoints.single.file, "scripts/other.m");
    c.markSaved();
    c.deleteFile("scripts/other.m");
    expect(c.project.files.exists("scripts/other.m"), isFalse);
    expect(c.openPaths, isNot(contains("scripts/other.m")));
    expect(c.hasUnsavedChanges, isTrue);
    expect(c.unsavedCount, 1);
  });

  testWidgets("the file menu makes, renames and deletes files", (tester) async {
    final c = SkinStudioController(sampleProject());
    addTearDown(c.dispose);
    await pumpStudio(tester, c, FakeHost());
    await tester.tap(find.byTooltip("New file"));
    await tester.pumpAndSettle();
    await tester.tap(find.text("New Maki script"));
    await tester.pumpAndSettle();
    await _type(tester, "scripts/extra.m", "Create");
    expect(c.activePath, "scripts/extra.m");
    await _menu(tester, "notes.txt", "Rename");
    await _type(tester, "readme.txt", "Rename");
    expect(c.project.files.exists("readme.txt"), isTrue);
    await _menu(tester, "readme.txt", "Delete");
    await tester.tap(find.text("Cancel"));
    await tester.pumpAndSettle();
    expect(c.project.files.exists("readme.txt"), isTrue);
    await _menu(tester, "readme.txt", "Delete");
    await tester.tap(find.text("Delete").last);
    await tester.pumpAndSettle();
    expect(c.project.files.exists("readme.txt"), isFalse);
  });

  testWidgets("a classic skin makes only the files it can have", (
    tester,
  ) async {
    final c = SkinStudioController(SkinProject.blank(SkinKind.classic, "S"));
    addTearDown(c.dispose);
    await pumpStudio(tester, c, FakeHost());
    await tester.tap(find.byTooltip("New file"));
    await tester.pumpAndSettle();
    expect(find.text("New file"), findsNothing);
    final made = c.project.files.exists("main.bmp");
    final name = made ? "nums_ex.bmp" : "main.bmp";
    await tester.ensureVisible(find.text("New $name"));
    await tester.tap(find.text("New $name"));
    await tester.pumpAndSettle();
    expect(c.project.files.exists(name), isTrue);
    for (final sheet in classicSheets) {
      c.createFile("${sheet.name}.bmp", size: (1, 1));
    }
    for (final text in ["pledit.txt", "viscolor.txt", "region.txt"]) {
      c.createFile(text);
    }
    await tester.pumpAndSettle();
    // Only the files of its own kind: a classic skin takes no fonts.
    await tester.tap(find.byTooltip("New file"));
    await tester.pumpAndSettle();
    expect(find.text("Add font…"), findsNothing);
    expect(find.text("New readme"), findsOneWidget);
  });

  Future<void> pick(WidgetTester tester, String entry) async {
    await tester.tap(find.byTooltip("New file"));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text(entry));
    await tester.tap(find.text(entry));
    await tester.pumpAndSettle();
  }

  testWidgets("the file menu adds fonts, a readme and a license", (
    tester,
  ) async {
    final c = SkinStudioController(sampleProject());
    addTearDown(c.dispose);
    final host = FakeHost()
      ..fonts = [
        ("Pixel.ttf", Uint8List.fromList([0, 1, 0, 0, 0])),
        ("broken.otf", Uint8List.fromList([1, 2, 3, 4])),
      ];
    await pumpStudio(tester, c, host);
    await pick(tester, "Add font…");
    expect(c.project.files.exists("fonts/Pixel.ttf"), isTrue);
    expect(c.project.files.exists("fonts/broken.otf"), isFalse);
    expect(
      c.consoleLines.map((line) => line.text),
      containsAll([
        "Added fonts/Pixel.ttf and declared it in skin.xml.",
        "broken.otf is not a TrueType or OpenType font.",
      ]),
    );
    await pick(tester, "New readme");
    expect(c.activePath, "readme.txt");
    await pick(tester, "New license");
    expect(c.activePath, "license.txt");
    expect(c.textOf("license.txt"), contains("Copyright (c)"));
  });

  test("fonts given to a classic skin are refused aloud", () {
    final c = SkinStudioController(SkinProject.blank(SkinKind.classic, "S"));
    addTearDown(c.dispose);
    final l10n = lookupSkinStudioLocalizations(const Locale("en"));
    addSkinFonts(c, l10n, const []);
    expect(c.consoleLines, isEmpty);
    addSkinFonts(c, l10n, [("a.ttf", Uint8List(4))]);
    expect(
      c.consoleLines.single.text,
      "Only a modern skin can have its own fonts.",
    );
  });

  testWidgets("an empty pane leads to the reference", (tester) async {
    final c = SkinStudioController(sampleProject());
    addTearDown(c.dispose);
    await pumpStudio(tester, c, FakeHost());
    expect(find.byType(NothingOpen), findsOneWidget);
    await tester.tap(find.byIcon(Icons.menu_book_outlined));
    await tester.pumpAndSettle();
    expect(find.textContaining("New to the studio?"), findsNothing);
  });
}
