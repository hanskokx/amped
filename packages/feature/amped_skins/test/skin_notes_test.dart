import "dart:io";

import "package:amped_skins/src/screens/skin_notes.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

void main() {
  late Directory folder;

  setUp(() => folder = Directory.systemTemp.createTempSync("skin-notes"));
  tearDown(() => folder.deleteSync(recursive: true));

  void write(String name, String text) =>
      File("${folder.path}/$name").writeAsStringSync(text);

  testWidgets("shows a skin's license and readme, folded", (tester) async {
    write("readme.txt", "About the skin");
    write("LICENSE", "Free to use");
    write("pledit.txt", "Normal=#00FF00");
    write("readme.png", "not text");
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: SkinNotes(directory: folder)),
      ),
    );
    expect(find.text("readme.txt"), findsOneWidget);
    expect(find.text("LICENSE"), findsOneWidget);
    expect(find.text("pledit.txt"), findsNothing);
    expect(find.text("readme.png"), findsNothing);
    expect(find.text("About the skin"), findsNothing);
    await tester.tap(find.text("readme.txt"));
    await tester.pump();
    expect(find.text("About the skin"), findsOneWidget);
  });

  testWidgets("follows the skin shown, and reads old text files", (
    tester,
  ) async {
    write("readme.txt", "first");
    final other = Directory("${folder.path}/other")..createSync();
    File("${other.path}/license.txt").writeAsBytesSync([0xA9, 0x20, 0x41]);
    Widget app(Directory directory) => MaterialApp(
      home: Scaffold(body: SkinNotes(directory: directory)),
    );
    await tester.pumpWidget(app(folder));
    expect(find.text("readme.txt"), findsOneWidget);
    await tester.pumpWidget(app(other));
    expect(find.text("readme.txt"), findsNothing);
    await tester.tap(find.text("license.txt"));
    await tester.pump();
    expect(find.text("© A"), findsOneWidget);
    expect(readSkinNotes(Directory("${folder.path}/gone")), isEmpty);
  });

  test("a skin with no folder has none", () {
    expect(readSkinNotes(null), isEmpty);
  });
}
