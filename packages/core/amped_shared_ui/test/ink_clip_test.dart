import "package:amped_shared_ui/amped_shared_ui.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

void main() {
  testWidgets(
    "InkClip puts a clipping, transparent Material around its child",
    (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: InkClip(child: SizedBox(key: Key("child"))),
        ),
      );

      final material = tester.widget<Material>(
        find
            .ancestor(
              of: find.byKey(const Key("child")),
              matching: find.byType(Material),
            )
            .first,
      );
      expect(material.type, MaterialType.transparency);
      expect(material.clipBehavior, Clip.hardEdge);
    },
  );
}
