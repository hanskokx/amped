import "package:amped_skin_studio/amped_skin_studio.dart";
import "package:amped_skin_studio/src/screens/nothing_open.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "support.dart";

void main() {
  testWidgets("the pointer at the reference goes once it has been opened", (
    tester,
  ) async {
    final c = SkinStudioController(sampleProject(), unsaved: true);
    addTearDown(c.dispose);
    final host = FakeHost();
    await host.store.remove("amped.skin_studio.layout");
    await pumpStudio(tester, c, host);
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(ReferencePointer), findsOneWidget);
    await tester.tap(find.byIcon(Icons.menu_book_outlined));
    await tester.pumpAndSettle();
    expect(find.byType(ReferencePointer), findsNothing);
    expect(
      host.store.getString("amped.skin_studio.layout"),
      contains("reference seen"),
    );
  });
}
