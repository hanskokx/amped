import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "pump.dart";

void main() {
  const phones = TargetPlatformVariant({
    TargetPlatform.iOS,
    TargetPlatform.android,
  });

  testWidgets("glass buttons are a finger's size on a phone", (tester) async {
    await pump(
      tester,
      PlatformLook.drawnGlass,
      Center(
        child: PlatformTextButton(onPressed: () {}, child: const Text("go")),
      ),
    );
    expect(
      tester.getSize(find.byType(PlatformTextButton)).height,
      greaterThanOrEqualTo(44),
    );
    final theme = Theme.of(tester.element(find.byType(PlatformTextButton)));
    expect(theme.visualDensity, VisualDensity.standard);
    expect(theme.listTileTheme.dense, isNot(true));
  }, variant: phones);

  testWidgets("so is the plain glass button", (tester) async {
    await pump(
      tester,
      PlatformLook.drawnGlass,
      Center(
        child: PlatformButton(label: "go", onPressed: () {}),
      ),
    );
    expect(
      tester.getSize(find.byType(PlatformButton)).height,
      greaterThanOrEqualTo(44),
    );
  }, variant: phones);

  testWidgets("and stay tight under a pointer", (tester) async {
    await pump(
      tester,
      PlatformLook.drawnGlass,
      Center(
        child: PlatformTextButton(onPressed: () {}, child: const Text("go")),
      ),
    );
    expect(tester.getSize(find.byType(PlatformTextButton)).height, 30);
    final theme = Theme.of(tester.element(find.byType(PlatformTextButton)));
    expect(theme.visualDensity, VisualDensity.compact);
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

  for (final look in PlatformLook.values) {
    testWidgets("${look.name} keeps the app's limits on a dialog's width", (
      tester,
    ) async {
      const limits = BoxConstraints(maxWidth: 512);
      late BuildContext inside;
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(
            dialogTheme: const DialogThemeData(constraints: limits),
          ),
          home: PlatformLookScope(
            look: look,
            child: Builder(
              builder: (context) {
                inside = context;
                return const SizedBox();
              },
            ),
          ),
        ),
      );
      expect(Theme.of(inside).dialogTheme.constraints, limits);
    });
  }

  // A skinned screen keeps the app's look inside the platform's.
  Widget skinned(PlatformLook platform, void Function(BuildContext) open) =>
      PlatformLookScope(
        look: platform,
        child: PlatformLookScope(
          look: PlatformLook.amped,
          child: Builder(
            builder: (context) => PlatformTextButton(
              onPressed: () => open(context),
              child: const Text("open"),
            ),
          ),
        ),
      );

  for (final look in [PlatformLook.material, PlatformLook.drawnGlass]) {
    testWidgets("a dialog from a skinned screen is ${look.name}", (
      tester,
    ) async {
      PlatformLook? shown;
      String? font;
      await pump(
        tester,
        PlatformLook.amped,
        skinned(
          look,
          (context) => showPlatformDialog<void>(
            context: context,
            builder: (context) {
              shown = PlatformLookScope.of(context);
              font = Theme.of(context).textTheme.bodyMedium?.fontFamily;
              return const PlatformDialog(content: Text("content"));
            },
          ),
        ),
      );
      await press(tester, find.text("open"));
      expect(shown, look);
      expect(font, look.fontFamily);
    });
  }

  testWidgets("a sheet from a skinned screen is in the platform's look", (
    tester,
  ) async {
    PlatformLook? shown;
    String? font;
    await pump(
      tester,
      PlatformLook.amped,
      skinned(
        PlatformLook.material,
        (context) => showPlatformSheet<void>(
          context: context,
          builder: (context) {
            shown = PlatformLookScope.of(context);
            font = Theme.of(context).textTheme.bodyMedium?.fontFamily;
            return const Text("sheet");
          },
        ),
      ),
    );
    await press(tester, find.text("open"));
    expect(shown, PlatformLook.material);
    expect(font, PlatformLook.material.fontFamily);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));
}
