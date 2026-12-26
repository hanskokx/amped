import "dart:async";

import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:cupertino_ui/cupertino_ui.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "pump.dart";

void main() {
  for (final look in [PlatformLook.material, PlatformLook.drawnGlass]) {
    testWidgets("pulling shows ${look.name}'s spinner", (tester) async {
      var refreshes = 0;
      // Held open, so the spinner stays to be looked at.
      final reloaded = Completer<void>();
      await tester.pumpWidget(
        MaterialApp(
          home: PlatformLookScope(
            look: look,
            child: Scaffold(
              body: PlatformRefreshIndicator(
                onRefresh: () {
                  refreshes++;
                  return reloaded.future;
                },
                child: ListView(children: const [Text("row")]),
              ),
            ),
          ),
        ),
      );
      await tester.drag(find.text("row"), const Offset(0, 300));
      await settle(tester);
      expect(
        find.byType(CupertinoActivityIndicator),
        look == PlatformLook.drawnGlass ? findsOneWidget : findsNothing,
      );
      expect(refreshes, 1);
      reloaded.complete();
      await settle(tester);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
  }
}
