import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

Widget _yaru(Widget child) => MaterialApp(
  home: PlatformLookScope(
    look: PlatformLook.yaru,
    child: Scaffold(
      body: Center(child: SizedBox(width: 400, child: child)),
    ),
  ),
);

void main() {
  testWidgets("Yaru's collapsible row keeps its content off the edges", (
    tester,
  ) async {
    await tester.pumpWidget(
      _yaru(
        const PlatformExpansionTile(
          leading: Icon(Icons.sync, key: Key("leading")),
          title: Text("Refresh settings"),
          children: [],
        ),
      ),
    );
    final row = tester.getRect(find.byType(PlatformExpansionTile));
    final leading = tester.getRect(find.byKey(const Key("leading")));
    expect(leading.left - row.left, greaterThanOrEqualTo(12));
  });

  testWidgets("Yaru's main button is filled with the accent", (tester) async {
    await tester.pumpWidget(
      _yaru(
        PlatformFilledButton(onPressed: () {}, child: const Text("Next")),
      ),
    );
    final context = tester.element(find.text("Next"));
    final accent = Theme.of(context).colorScheme.primary;
    final fill = tester.widget<Material>(
      find
          .ancestor(of: find.text("Next"), matching: find.byType(Material))
          .first,
    );
    expect(fill.color, accent);
  });
}
