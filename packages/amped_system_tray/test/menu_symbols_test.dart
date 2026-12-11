import "dart:ui";

import "package:amped_system_tray/src/classes/menu_symbols.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const pngSignature = [0x89, 0x50, 0x4E, 0x47];

  testWidgets("every symbol the menus use is drawn as a PNG", (tester) async {
    await tester.runAsync(() async {
      await MenuSymbols.prepare();
      await MenuSymbols.prepareText(const ["text:2×"]);
    });
    final platform = tester.platformDispatcher;
    for (final brightness in Brightness.values) {
      platform.platformBrightnessTestValue = brightness;
      for (final symbol in const [
        "eye",
        "eye.slash",
        "macwindow.on.rectangle",
        "paintpalette",
        "gearshape",
        "pin",
        "bell",
        "bell.badge",
        "rectangle.compress.vertical",
        "power",
        "globe",
        "text:2×",
      ]) {
        final bytes = MenuSymbols.of(symbol);
        expect(bytes, isNotNull, reason: "$symbol, $brightness");
        expect(bytes!.sublist(0, 4), pngSignature);
      }
    }
    addTearDown(platform.clearPlatformBrightnessTestValue);
  });

  test("a symbol with no picture is not known", () {
    expect(MenuSymbols.knows("gearshape"), isTrue);
    expect(MenuSymbols.knows("text:2×"), isTrue);
    expect(MenuSymbols.knows("nonexistent"), isFalse);
    expect(MenuSymbols.of("nonexistent"), isNull);
  });
}
