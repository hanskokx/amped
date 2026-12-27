import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:flutter_test/flutter_test.dart";
import "package:liquid_glass_widgets/liquid_glass_widgets.dart";
import "package:material_ui/material_ui.dart";

import "pump.dart";

void main() {
  void expectGlassShows(WidgetTester tester) {
    final glass = tester.widget<GlassContainer>(find.byType(GlassContainer));
    expect(glass.quality, GlassQuality.premium);
    final panel = tester.widget<Material>(
      find
          .descendant(
            of: find.byType(GlassContainer),
            matching: find.byType(Material),
          )
          .first,
    );
    // Nothing of its own over the glass.
    expect(panel.type, MaterialType.transparency);
  }

  testWidgets("a dialog lets its glass show", (tester) async {
    await pump(
      tester,
      PlatformLook.drawnGlass,
      const PlatformDialog(content: Text("content")),
    );
    expectGlassShows(tester);
  });

  testWidgets("a sheet lets its glass show", (tester) async {
    platformLookOverride.value = PlatformLook.drawnGlass;
    addTearDown(() => platformLookOverride.value = null);
    await pump(
      tester,
      PlatformLook.drawnGlass,
      Builder(
        builder: (context) => PlatformTextButton(
          onPressed: () => showPlatformSheet<void>(
            context: context,
            builder: (context) => const Text("sheet"),
          ),
          child: const Text("open"),
        ),
      ),
    );
    await press(tester, find.text("open"));
    expectGlassShows(tester);
  });

  testWidgets("every answer to a dialog is a glass button", (tester) async {
    await pump(
      tester,
      PlatformLook.drawnGlass,
      Column(
        children: [
          PlatformDialogButton(onPressed: () {}, child: const Text("cancel")),
          PlatformDialogButton(
            onPressed: () {},
            primary: true,
            child: const Text("ok"),
          ),
          PlatformDialogButton(
            onPressed: () {},
            primary: true,
            destructive: true,
            child: const Text("remove"),
          ),
          PlatformDialogButton(
            onPressed: () {},
            destructive: true,
            child: const Text("forget"),
          ),
        ],
      ),
    );
    GlassButton glass(String label) => tester.widget<GlassButton>(
      find.ancestor(of: find.text(label), matching: find.byType(GlassButton)),
    );
    final error = Theme.of(
      tester.element(find.text("ok")),
    ).colorScheme.error;
    expect(glass("cancel").style, GlassButtonStyle.filled);
    expect(glass("ok").style, GlassButtonStyle.prominent);
    expect(glass("remove").style, GlassButtonStyle.prominent);
    expect(glass("remove").tintColor, error);
    expect(glass("forget").tintColor, error);
  });
}
