import "dart:ui" as ui;

import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_fallback_fonts/amped_fallback_fonts.dart";
import "package:flutter/services.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

/// How many pixels of [text] drawn into a 40 x 6 area are not the paper.
Future<int> _inkOf(WidgetTester tester, String text) async {
  final blank = () {
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder).drawRect(
      const ui.Rect.fromLTWH(0, 0, 155, 18),
      ui.Paint()..color = const ui.Color(0xFF000000),
    );
    return recorder.endRecording().toImageSync(155, 18);
  }();
  final font = TextFont(blank);
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  canvas.drawRect(
    const ui.Rect.fromLTWH(0, 0, 40, 6),
    ui.Paint()..color = const ui.Color(0xFF000000),
  );
  var x = 0.0;
  for (final char in text.characters) {
    font.paintGlyph(canvas, char, ui.Rect.fromLTWH(x, 0, 5, 6), ui.Paint());
    x += 5 * TextFont.cellsOf(char);
  }
  final image = recorder.endRecording().toImageSync(40, 6);
  final data = (await tester.runAsync(
    () => image.toByteData(format: ui.ImageByteFormat.rawRgba),
  ))!;
  var ink = 0;
  for (var i = 0; i < data.lengthInBytes; i += 4) {
    if (data.getUint8(i + 1) > 0) ink++;
  }
  return ink;
}

void main() {
  testWidgets("runic and emoji are drawn, not left blank", (tester) async {
    expect(await _inkOf(tester, "ᚱᚢᚾᛁᚲ"), greaterThan(0));
    expect(await _inkOf(tester, "🎸"), greaterThan(0));
    expect(await _inkOf(tester, "     "), 0);
  });

  testWidgets("the app bundles every fallback font", (tester) async {
    final manifest = await rootBundle.loadString("FontManifest.json");
    for (final family in FallbackFonts.families) {
      expect(manifest, contains(family));
    }
  });
}
