import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:fluent_ui/fluent_ui.dart" as fluent;
import "package:flutter_test/flutter_test.dart";
import "package:liquid_glass_widgets/liquid_glass_widgets.dart";
import "package:material_ui/material_ui.dart";
import "package:yaru/yaru.dart";

import "pump.dart";

void main() {
  Widget sidebar({bool windowGlass = false}) => SizedBox(
    width: 220,
    height: 400,
    child: PlatformSidebar(
      windowGlass: windowGlass,
      entries: [
        PlatformSidebarEntry(label: "page", selected: true, onTap: () {}),
      ],
    ),
  );

  testWidgets("over the window's glass the sidebar draws none", (tester) async {
    await pump(tester, PlatformLook.drawnGlass, sidebar(windowGlass: true));
    expect(find.byType(GlassContainer), findsNothing);
    await pump(tester, PlatformLook.drawnGlass, sidebar());
    expect(find.byType(GlassContainer), findsOneWidget);
  });

  testWidgets("the chosen page is well colored", (tester) async {
    await pump(tester, PlatformLook.drawnGlass, sidebar(windowGlass: true));
    final tile = tester.widget<ListTile>(find.byType(ListTile));
    expect(tile.selectedTileColor!.a, closeTo(0.36, 0.01));

    await pump(tester, PlatformLook.fluent, sidebar(windowGlass: true));
    final win = tester.widget<fluent.ListTile>(find.byType(fluent.ListTile));
    expect(win.tileColor!.resolve({}).a, closeTo(0.36, 0.01));

    await pump(tester, PlatformLook.yaru, sidebar());
    final theme = Theme.of(tester.element(find.byType(YaruMasterTile)));
    expect(theme.listTileTheme.selectedTileColor!.a, closeTo(0.36, 0.01));
  });

  testWidgets("over the window's glass Windows' sidebar is inset", (
    tester,
  ) async {
    await pump(tester, PlatformLook.fluent, sidebar(windowGlass: true));
    expect(tester.getTopLeft(find.byType(ListView)).dy, greaterThan(0));
    final top = tester.getTopLeft(find.byType(ListView));
    await pump(tester, PlatformLook.fluent, sidebar());
    expect(
      top - tester.getTopLeft(find.byType(ListView)),
      const Offset(platformSidebarInset, platformSidebarInset),
    );
  });

  testWidgets("the backdrop leaves a hole where the glass is", (tester) async {
    await pump(
      tester,
      PlatformLook.drawnGlass,
      const SizedBox(
        width: 600,
        height: 400,
        child: PlatformGlassBackdrop(width: 220, child: SizedBox.expand()),
      ),
    );
    expect(
      find.byType(PlatformGlassBackdrop),
      paints..path(
        includes: const [Offset(4, 200), Offset(216, 200), Offset(500, 200)],
        excludes: const [Offset(12, 200), Offset(200, 200)],
      ),
    );
  });

  testWidgets("the hole's corners fit the platform's other corners", (
    tester,
  ) async {
    for (final (look, hole) in [
      (PlatformLook.fluent, true),
      (PlatformLook.drawnGlass, false),
    ]) {
      await pump(
        tester,
        look,
        const SizedBox(
          width: 600,
          height: 400,
          child: PlatformGlassBackdrop(width: 220, child: SizedBox.expand()),
        ),
      );
      // Just inside the glass's top left corner: see-through only where the
      // corner is tight.
      const corner = [Offset(10, 10)];
      expect(
        find.byType(PlatformGlassBackdrop),
        paints..path(
          includes: hole ? null : corner,
          excludes: hole ? corner : null,
        ),
        reason: look.name,
      );
    }
  });
}
