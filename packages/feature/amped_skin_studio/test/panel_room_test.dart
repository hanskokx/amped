import "package:amped_skin_studio/amped_skin_studio.dart";
import "package:amped_skin_studio/src/graphics/layer_panel.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "support.dart";

void main() {
  for (final size in const [Size(900, 560), Size(1100, 720)]) {
    testWidgets("layers and their buttons show in a window of $size", (
      tester,
    ) async {
      final c = SkinStudioController(sampleProject(), unsaved: true);
      addTearDown(c.dispose);
      await pumpStudio(tester, c, FakeHost());
      tester.view.physicalSize = size;
      c
        ..createFile("art.png", size: (16, 16))
        ..open("art.png");
      final doc = c.bitmapFor("art.png")!;
      for (var i = 2; i <= 6; i++) {
        doc.addLayer("layer $i");
      }
      c.commit("art.png");
      await tester.pumpAndSettle();
      final panel = tester.getRect(find.byType(LayerPanel));
      final buttons = tester.getRect(find.byTooltip("Add layer"));
      var shown = 0;
      for (var i = 2; i <= 6; i++) {
        final row = find.text("layer $i");
        if (row.evaluate().isNotEmpty &&
            tester.getRect(row).bottom <= buttons.top) {
          shown++;
        }
      }
      debugPrint("$size panel $panel buttons $buttons rows $shown");
      expect(buttons.bottom, lessThanOrEqualTo(size.height));
      expect(shown, greaterThanOrEqualTo(3));
    });
  }
}
