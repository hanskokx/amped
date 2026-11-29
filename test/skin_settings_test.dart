import "package:amped/src/skin/skin_settings.dart";
import "package:flutter_test/flutter_test.dart";
import "package:shared_preferences/shared_preferences.dart";

void main() {
  const mine = [
    "wasabi.private.Mine/ClassicPro.TabOrder_item_0",
    "wasabi.private.Mine/Mine.beatvis",
    "wasabi.private.Color Themes.Mine",
    "wasabi.size.Mine.main.normal",
    "amped.extra_open.Mine/panel",
    "amped.modern_layout.Mine/main",
  ];
  const notMine = [
    // The user's own work, and what skins share.
    "amped.custom_color_themes.Mine",
    "wasabi.private.Color Themes.*",
    "wasabi.private.public.cPro.setting",
    // Other skins, some with names that start the same.
    "wasabi.private.Mine 2/Mine 2.beatvis",
    "wasabi.size.Mine.v2.main.normal",
    "wasabi.private.Color Themes.Mine.v2",
    "amped.modern_layout.Other/main",
    // The app's own.
    "amped.active_skin",
    "amped.window_main_x",
  ];

  test("a reset forgets what one skin saved, and nothing else", () async {
    SharedPreferences.setMockInitialValues({
      for (final key in [...mine, ...notMine]) key: "x",
    });
    const others = ["Mine 2", "Mine.v2", "Other"];
    expect(await SkinSettings.any("Mine", others: others), isTrue);

    await SkinSettings.reset("Mine", others: others);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getKeys(), unorderedEquals(notMine));
    expect(await SkinSettings.any("Mine", others: others), isFalse);
  });
}
