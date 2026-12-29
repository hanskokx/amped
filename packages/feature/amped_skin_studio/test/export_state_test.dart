import "package:amped_skin_project/amped_skin_project.dart";
import "package:amped_skin_studio/amped_skin_studio.dart";
import "package:flutter_test/flutter_test.dart";

import "support.dart";

void main() {
  SkinStudioController open({bool unsaved = true}) {
    final c = SkinStudioController(sampleProject(), unsaved: unsaved);
    addTearDown(c.dispose);
    return c;
  }

  test("changes since the export are told apart", () {
    final c = open();
    expect(c.exportState, ExportState.never);
    c.markExported();
    expect(c.exportState, ExportState.current);
    final before = c.textOf("notes.txt");
    c.setText("notes.txt", "$before more");
    expect(c.exportState, ExportState.changed);
    c.setText("notes.txt", before);
    expect(c.exportState, ExportState.current);
    c
      ..createFile("art.png", size: (4, 4))
      ..markExported()
      ..setMarks("art.png", const SkinMarks(columns: [1]))
      ..open("art.png");
    expect(c.exportState, ExportState.current);
  });

  test("a skin that was opened from a finished one is current", () {
    final project = sampleProject();
    final c = SkinStudioController(project, exported: project.fingerprint);
    addTearDown(c.dispose);
    expect(c.exportState, ExportState.current);
    final saved = SkinStudioFile.decode(c.snapshot().encode())!;
    final again = SkinStudioController(saved.project, restore: saved);
    addTearDown(again.dispose);
    expect(again.exportState, ExportState.current);
  });

  testWidgets("an export says what it left out", (tester) async {
    final c = open(unsaved: false);
    await pumpStudio(tester, c, FakeHost());
    await tester.tap(find.text("Export as skin"));
    await tester.pumpAndSettle();
    final line = c.consoleLines
        .map((l) => l.text)
        .singleWhere(
          (text) => text.startsWith("Left out"),
        );
    expect(line, contains("notes.txt"));
    expect(c.project.files.exists("notes.txt"), isTrue);
  });

  testWidgets("a canceled export changes nothing", (tester) async {
    final c = open(unsaved: false);
    final host = FakeHost()..cancelExport = true;
    await pumpStudio(tester, c, host);
    await tester.tap(find.text("Export as skin"));
    await tester.pumpAndSettle();
    expect(c.exportState, ExportState.never);
    expect(host.keeps, isEmpty);
  });

  testWidgets("an export is kept at once when nothing is unsaved", (
    tester,
  ) async {
    final c = open(unsaved: false);
    final host = FakeHost();
    await pumpStudio(tester, c, host);
    await tester.tap(find.text("Export as skin"));
    await tester.pumpAndSettle();
    expect(host.keeps.single.exported, c.project.fingerprint);
  });

  testWidgets("with changes unsaved, the next save carries it", (tester) async {
    final c = open();
    final host = FakeHost();
    await pumpStudio(tester, c, host);
    await tester.tap(find.text("Export as skin"));
    await tester.pumpAndSettle();
    expect(host.keeps, isEmpty);
    await pickMenu(tester, "File", ["Save"]);
    expect(host.saved!.exported, c.project.fingerprint);
  });
}
