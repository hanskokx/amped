import "package:amped_storage/amped_storage.dart";
import "package:amped_theme/amped_theme.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

void main() {
  test("the system tint takes the system's color, when it has one", () {
    final appearance = AppearanceService(MemoryKeyValueStore())
      ..setTint(AmpedTint.system);
    expect(appearance.color, AmpedColors.accent);
    appearance.setSystemColor(const Color(0x8000AA55));
    expect(appearance.color, const Color(0xFF00AA55));
  });

  test("your own tint is what it was before matching another", () {
    final store = MemoryKeyValueStore();
    final appearance = AppearanceService(store)
      ..setTint(AmpedTint.teal)
      ..setSource(TintSource.skin)
      ..setSource(TintSource.system);
    expect(appearance.source, TintSource.system);
    AppearanceService(store).setSource(TintSource.own);
    expect(AppearanceService(store).tint, AmpedTint.teal);
  });
}
