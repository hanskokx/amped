import "dart:ui";

import "package:flutter_test/flutter_test.dart";

import "synthetic_skin.dart";
import "wasabi_view_test.dart" show FakeHost;

void main() {
  testWidgets("a script cannot size a window below its minimum", (
    tester,
  ) async {
    final run = await runMaki(
      tester,
      host: FakeHost()..viewport = const Rect.fromLTWH(0, 0, 640, 480),
      onLoaded: '''
  lay.setXmlParam("minimum_w", "800");
  lay.setXmlParam("minimum_h", "600");
  lay.resize(0, 0, getviewportwidth(), getviewportheight());
''',
    );

    expect((run.layout.root["w"], run.layout.root["h"]), ("800", "600"));
  });
}
