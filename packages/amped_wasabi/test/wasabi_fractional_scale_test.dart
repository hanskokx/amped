import "package:amped_wasabi/amped_wasabi.dart";
import "package:flutter/rendering.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

import "amped_modern_skin.dart";
import "wasabi_view_test.dart" show FakeHost;

void main() {
  testWidgets("Amped Modern's playlist has no see-through line at 150%", (
    tester,
  ) async {
    final skin = (await tester.runAsync(
      () => WasabiSkinData.load(ampedModern),
    ))!;
    final scripts = WasabiScriptRuntime(
      skin: skin,
      host: FakeHost(),
      log: (_) {},
    );
    await tester.runAsync(() async => scripts.start());
    addTearDown(scripts.dispose);
    final container = skin.containers.firstWhere((c) => c.id == "pledit");
    final key = GlobalKey();
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: RepaintBoundary(
            key: key,
            child: WasabiLayoutView(
              skin: skin,
              layout: container.layout("normal")!,
              host: FakeHost(),
              container: container.id,
              scripts: scripts,
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;

    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 1.5);
      final data = (await image.toByteData())!;
      // The menu bar ends and the list's frame starts 35 pixels down, halfway
      // through the screen's row 52. Each covering only its half would leave
      // it about as see-through as one of them alone (128). Impeller, which
      // the app is drawn with on Linux and macOS, makes it opaque; Skia
      // blends the two halves to something in between.
      for (var x = 30; x < image.width - 30; x += 7) {
        final alpha = data.getUint8((52 * image.width + x) * 4 + 3);
        expect(alpha, greaterThan(160), reason: "at $x");
      }
    });
  });
}
