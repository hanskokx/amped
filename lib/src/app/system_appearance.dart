import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_system_tray/amped_system_tray.dart";
import "package:amped_theme/amped_theme.dart";
import "package:dynamic_yaru/dynamic_yaru.dart";
import "package:flutter/foundation.dart";
import "package:material_ui/material_ui.dart" show Brightness, ThemeMode;
import "package:system_theme/system_theme.dart";
import "package:window_dock/window_dock.dart";

/// Keeps [appearance] told of the system's accent color, where it has one.
Future<void> followSystemAccent(AppearanceService appearance) async {
  if (defaultTargetPlatform == TargetPlatform.iOS) return;
  void colors() {
    final match = appearance.tint == AmpedTint.system;
    if (match) DynamicYaru.refresh();
    platformSystemColors.value = match;
  }

  appearance.addListener(colors);
  colors();
  SystemTheme.fallbackColor = AmpedColors.accent;
  await SystemTheme.accentColor.load();
  appearance.setSystemColor(SystemTheme.accentColor.accent);
  SystemTheme.onChange.listen((color) {
    // The desktop's theme file has likely changed with its accent.
    DynamicYaru.refresh();
    appearance.setSystemColor(color.accent);
  });
}

/// Keeps the system's own menus light or dark as [appearance] is set, or as the
/// system is where it follows that.
void followMenuBrightness(
  AppearanceService appearance, {
  void Function(Brightness?) apply = _setMenuBrightness,
}) {
  ThemeMode? told;
  void brightness() {
    if (appearance.mode == told) return;
    told = appearance.mode;
    apply(switch (appearance.mode) {
      ThemeMode.system => null,
      ThemeMode.light => Brightness.light,
      ThemeMode.dark => Brightness.dark,
    });
  }

  appearance.addListener(brightness);
  brightness();
}

// The tray's menu is the tray library's, which keeps a setting of its own.
void _setMenuBrightness(Brightness? brightness) {
  NativeMenu.setBrightness(brightness);
  setTrayMenuBrightness(brightness);
}
