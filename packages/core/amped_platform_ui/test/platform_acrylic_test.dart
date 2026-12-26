import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:fluent_ui/fluent_ui.dart" as fluent;
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "pump.dart";

void main() {
  testWidgets("a Windows dialog is Acrylic, and only as big as it needs", (
    tester,
  ) async {
    var closed = false;
    await pump(
      tester,
      PlatformLook.fluent,
      SizedBox(
        height: 700,
        child: PlatformDialog(
          title: const Text("title"),
          content: const Text("content"),
          actions: [
            PlatformDialogButton(
              onPressed: () => closed = true,
              child: const Text("close"),
            ),
          ],
        ),
      ),
    );
    final acrylic = find.byType(fluent.Acrylic);
    expect(acrylic, findsOneWidget);
    expect(tester.getSize(acrylic).width, lessThanOrEqualTo(368));
    expect(tester.getSize(acrylic).height, lessThan(300));
    for (final text in ["title", "content", "close"]) {
      expect(
        find.descendant(of: acrylic, matching: find.text(text)),
        findsOneWidget,
      );
    }
    await press(tester, find.text("close"));
    expect(closed, isTrue);
  });

  testWidgets("so is a dialog that draws all of itself", (tester) async {
    await pump(
      tester,
      PlatformLook.fluent,
      const SizedBox(
        height: 700,
        child: PlatformDialog(child: SizedBox.square(dimension: 100)),
      ),
    );
    expect(
      tester.getSize(find.byType(fluent.Acrylic)),
      // As wide as a dialog is at least.
      const Size(280, 100),
    );
  });

  testWidgets("and a sheet", (tester) async {
    platformLookOverride.value = PlatformLook.fluent;
    addTearDown(() => platformLookOverride.value = null);
    PlatformLook? inside;
    await pump(
      tester,
      PlatformLook.fluent,
      Builder(
        builder: (context) => PlatformTextButton(
          onPressed: () => showPlatformSheet<void>(
            context: context,
            showDragHandle: true,
            builder: (context) {
              inside = PlatformLookScope.of(context);
              return const Text("sheet");
            },
          ),
          child: const Text("open"),
        ),
      ),
    );
    await press(tester, find.text("open"));
    expect(inside, PlatformLook.fluent);
    expect(
      find.descendant(
        of: find.byType(fluent.Acrylic),
        matching: find.text("sheet"),
      ),
      findsOneWidget,
    );
  });
}
