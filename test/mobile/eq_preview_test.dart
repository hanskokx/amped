import "package:amped/src/mobile/eq_preview.dart";
import "package:amped/src/mobile/mobile_menu_sheet.dart";
import "package:amped/src/player/eq_presets.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:window_dock/window_dock.dart" show NativeMenuItem;

void main() {
  test("only the presets that ship with the app are built in", () {
    expect(EqPresets.isBuiltin("Rock"), isTrue);
    expect(EqPresets.isBuiltin("rock"), isTrue);
    expect(EqPresets.isBuiltin("Spoken Word"), isTrue);
    expect(EqPresets.isBuiltin("My bass"), isFalse);
  });

  test("a band at +12 dB is drawn at the top and -12 dB at the bottom", () {
    const painter = EqPreviewPainter(
      bands: [0, 31, 63],
      curve: Color(0xFF000000),
      baseline: Color(0xFF000000),
    );
    final points = painter.points(const Size(60, 24));
    expect(points.map((p) => p.dx), [0, 30, 60]);
    expect(points[0].dy, lessThan(points[1].dy));
    expect(points[1].dy, 12);
    expect(points[2].dy, greaterThan(points[1].dy));
  });

  testWidgets("a menu entry ends in its preview", (tester) async {
    final rock = NativeMenuItem(label: "Rock", onSelected: () {});
    final mine = NativeMenuItem(label: "Mine", onSelected: () {});
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => showTouchMenu(
              context,
              [rock, mine],
              previews: {
                rock: const EqPreview(bands: [19, 24, 41, 45, 38, 25, 17]),
                mine: const EqPreview(bands: [31, 31, 31]),
              },
              sections: [
                (id: "builtIn", title: "Built-in", items: [rock]),
                (id: "custom", title: "Custom", items: [mine]),
              ],
            ),
            child: const Text("open"),
          ),
        ),
      ),
    );
    await tester.tap(find.text("open"));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey("eq-preview")), findsNWidgets(2));
    expect(find.text("Built-in"), findsOneWidget);
    expect(find.text("Custom"), findsOneWidget);
    expect(
      tester.getTopLeft(find.text("Built-in")).dy,
      lessThan(tester.getTopLeft(find.text("Rock")).dy),
    );
    expect(
      tester.getTopLeft(find.text("Rock")).dy,
      lessThan(tester.getTopLeft(find.text("Custom")).dy),
    );
  });

  testWidgets("a long name is cut short beside its preview", (tester) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final item = NativeMenuItem(
      label: "My very long custom preset name for the car and the garage",
      onSelected: () {},
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => showTouchMenu(
              context,
              [item],
              previews: {
                item: const EqPreview(bands: [31, 31]),
              },
            ),
            child: const Text("open"),
          ),
        ),
      ),
    );
    await tester.tap(find.text("open"));
    await tester.pumpAndSettle();

    final text = tester.widget<Text>(find.textContaining("My very long"));
    expect(text.maxLines, 1);
    expect(text.overflow, TextOverflow.ellipsis);
    expect(tester.getSize(find.byType(ListTile)).height, 48);
  });
}
