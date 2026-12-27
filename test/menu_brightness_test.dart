import "package:amped/src/app/system_appearance.dart";
import "package:amped_storage/amped_storage.dart";
import "package:amped_theme/amped_theme.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test("native menus are light or dark as the app is set to be", () {
    final appearance = AppearanceService(MemoryKeyValueStore());
    final told = <Brightness?>[];
    followMenuBrightness(appearance, apply: told.add);
    appearance
      ..setMode(ThemeMode.dark)
      ..setMode(ThemeMode.light)
      ..setMode(ThemeMode.system);
    expect(told, [null, Brightness.dark, Brightness.light, null]);
  });
}
