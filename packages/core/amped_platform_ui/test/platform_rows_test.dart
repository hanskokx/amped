import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

/// Draws [child] in [look].
Future<void> pump(WidgetTester tester, PlatformLook look, Widget child) =>
    tester.pumpWidget(
      MaterialApp(
        builder: (context, app) => PlatformLookScope(look: look, child: app!),
        home: Scaffold(body: Column(children: [child])),
      ),
    );

void main() {
  for (final look in PlatformLook.values) {
    group(look.name, () {
      testWidgets("a list tile shows its parts and presses", (tester) async {
        final done = <String>[];
        await pump(
          tester,
          look,
          PlatformListTile(
            leading: const Text("lead"),
            title: const Text("title"),
            subtitle: const Text("sub"),
            trailing: const Text("trail"),
            onTap: () => done.add("tap"),
            onLongPress: () => done.add("hold"),
          ),
        );
        for (final part in ["lead", "title", "sub", "trail"]) {
          expect(find.text(part), findsOneWidget);
        }
        await tester.tap(find.text("title"));
        await tester.pumpAndSettle();
        await tester.longPress(find.text("title"));
        await tester.pumpAndSettle();
        expect(done, ["tap", "hold"]);
      });

      testWidgets("a disabled list tile does not press", (tester) async {
        var taps = 0;
        await pump(
          tester,
          look,
          PlatformListTile(
            enabled: false,
            title: const Text("title"),
            onTap: () => taps++,
          ),
        );
        await tester.tap(find.text("title"));
        await tester.pumpAndSettle();
        expect(taps, 0);
      });

      testWidgets("a selected list tile says so", (tester) async {
        final semantics = tester.ensureSemantics();
        await pump(
          tester,
          look,
          const PlatformListTile(selected: true, title: Text("title")),
        );
        expect(
          tester.getSemantics(find.text("title")),
          isSemantics(isSelected: true),
        );
        semantics.dispose();
      });

      testWidgets("a divider takes its height and indents", (tester) async {
        await pump(
          tester,
          look,
          const PlatformDivider(height: 24, indent: 16, endIndent: 8),
        );
        expect(tester.getSize(find.byType(PlatformDivider)).height, 24);
        final line = tester.widget<Divider>(find.byType(Divider));
        expect((line.indent, line.endIndent), (16, 8));
        // Apple's separators are one pixel of the screen.
        expect(line.thickness, look == PlatformLook.drawnGlass ? 0 : null);
      });
    });
  }
}
