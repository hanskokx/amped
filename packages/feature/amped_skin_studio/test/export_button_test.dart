import "dart:async";

import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_shared_ui/design.dart" hide StudioPanel;
import "package:amped_skin_project/amped_skin_project.dart";
import "package:amped_skin_studio/amped_skin_studio.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "support.dart";

const _hint =
    "Saving keeps your project. Export makes the skin file that Amped and "
    "other players can use.";

Finder get _button => find.widgetWithText(StudioButton, "Export as skin").first;

Future<(SkinStudioController, FakeHost)> _open(
  WidgetTester tester, {
  bool exported = false,
  String? name,
}) async {
  final project = sampleProject();
  final c = SkinStudioController(
    name == null
        ? project
        : SkinProject(kind: project.kind, name: name, files: project.files),
    exported: exported ? project.fingerprint : null,
    unsaved: true,
  );
  addTearDown(c.dispose);
  final host = FakeHost();
  await pumpStudio(tester, c, host);
  return (c, host);
}

void main() {
  testWidgets("the button says when the skin still has to be exported", (
    tester,
  ) async {
    final (c, _) = await _open(tester);
    expect(find.text("Not exported yet"), findsOneWidget);
    expect(tester.widget<StudioButton>(_button).primary, isTrue);
    expect(find.byTooltip(_hint), findsOneWidget);
    final semantics = tester.ensureSemantics();
    expect(
      find.bySemanticsLabel(RegExp("Export as skin.*Not exported yet")),
      findsOneWidget,
    );
    semantics.dispose();

    c.markExported();
    await tester.pumpAndSettle();
    expect(find.text("Not exported yet"), findsNothing);
    expect(tester.widget<StudioButton>(_button).primary, isFalse);
    expect(find.byTooltip(_hint), findsOneWidget);

    c.setText("notes.txt", "changed");
    await tester.pumpAndSettle();
    expect(find.text("Changed since export"), findsOneWidget);
    expect(tester.widget<StudioButton>(_button).primary, isTrue);
    expect(find.byTooltip(_hint), findsOneWidget);
  });

  testWidgets("a change made while exporting is not marked as exported", (
    tester,
  ) async {
    final (c, host) = await _open(tester);
    host.onExport = () => c.setText("notes.txt", "later");
    await tester.tap(_button);
    await tester.pumpAndSettle();
    expect(c.exportState, ExportState.changed);
  });

  testWidgets("another project opened while exporting is not written over", (
    tester,
  ) async {
    // Saved, so that the export mark would be written at once.
    final c = SkinStudioController(sampleProject());
    addTearDown(c.dispose);
    final host = FakeHost();
    await pumpStudio(tester, c, host);
    final dialog = Completer<void>();
    host.exporting = dialog.future;
    await tester.tap(_button);
    await tester.pump();
    final other = SkinStudioController(sampleProject());
    addTearDown(other.dispose);
    await pumpStudio(tester, other, host);
    dialog.complete();
    await tester.pumpAndSettle();
    expect(host.keeps, isEmpty);
  });

  testWidgets("the note leaves Preview and Export where they are", (
    tester,
  ) async {
    final (c, _) = await _open(tester);
    Rect preview() => tester.getRect(
      find.widgetWithText(StudioButton, "Preview").first,
    );
    final before = preview();
    final note = tester.getRect(find.text("Not exported yet"));
    expect(note.right, lessThan(before.left));
    expect(tester.getRect(_button).left - before.right, 8);

    c.markExported();
    await tester.pumpAndSettle();
    expect(preview(), before);
    c.setText("notes.txt", "changed");
    await tester.pumpAndSettle();
    expect(preview(), before);
  });

  testWidgets("a long name is cut short, not the note", (tester) async {
    final name = "A" * 60;
    await _open(tester, name: name);
    tester.view.physicalSize = const Size(900, 900);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final note = tester.renderObject<RenderBox>(find.text("Not exported yet"));
    expect(
      note.size.width,
      greaterThanOrEqualTo(note.getMaxIntrinsicWidth(double.infinity)),
    );
  });

  testWidgets("the first save says that saving does not export", (
    tester,
  ) async {
    final (c, host) = await _open(tester);
    host.cancelSave = true;
    await pickMenu(tester, "File", ["Save"]);
    expect(find.text(_hint), findsNothing);
    expect(c.saveExplained, isFalse);

    host.cancelSave = false;
    await pickMenu(tester, "File", ["Save"]);
    expect(find.text(_hint), findsOneWidget);
    expect(host.saved!.saveExplained, isTrue);

    await tester.tap(find.byTooltip("Close").last);
    await tester.pumpAndSettle();
    expect(find.text(_hint), findsNothing);
    c.setText("notes.txt", "again");
    await pickMenu(tester, "File", ["Save"]);
    expect(find.text(_hint), findsNothing);
  });

  testWidgets("its button exports and puts the bar away", (tester) async {
    final (_, host) = await _open(tester);
    await pickMenu(tester, "File", ["Save"]);
    await tester.tap(find.widgetWithText(StudioButton, "Export as skin").last);
    await tester.pumpAndSettle();
    expect(host.exports, hasLength(1));
    expect(find.text(_hint), findsNothing);
  });

  testWidgets("a skin already exported gets no explaining", (tester) async {
    await _open(tester, exported: true);
    await pickMenu(tester, "File", ["Save"]);
    expect(find.text(_hint), findsNothing);
  });

  for (final brightness in Brightness.values) {
    testWidgets("the filled button reads in ${brightness.name}", (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(brightness: brightness),
          home: PlatformMaterial(
            child: StudioTheme(
              child: StudioButton(
                label: "Export",
                primary: true,
                onPressed: () {},
              ),
            ),
          ),
        ),
      );
      final box = tester.widget<Container>(
        find.descendant(
          of: find.byType(StudioBox),
          matching: find.byType(Container),
        ),
      );
      final fill = (box.decoration! as BoxDecoration).color!;
      final ink = DefaultTextStyle.of(
        tester.element(find.text("Export")),
      ).style.color!;
      final light = fill.computeLuminance() + 0.05;
      final dark = ink.computeLuminance() + 0.05;
      final contrast = light > dark ? light / dark : dark / light;
      expect(contrast, greaterThanOrEqualTo(4.5));
    });
  }
}
