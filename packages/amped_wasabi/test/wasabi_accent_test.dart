import "package:amped_wasabi/amped_wasabi.dart";
import "package:flutter_test/flutter_test.dart";

import "amped_modern_skin.dart";

void main() {
  test("Amped Modern's accent follows its color theme", () async {
    final skin = await WasabiSkinData.load(ampedModern);
    var accent = skin.accentColor!;
    expect(accent.b, greaterThan(accent.r));
    await skin.colorThemes.select("Raspberry Club");
    accent = skin.accentColor!;
    expect(accent.r, greaterThan(accent.g));
    expect(accent.b, greaterThan(accent.g));
  });
}
