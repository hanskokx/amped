import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_theme/amped_theme.dart";
import "package:dynamic_yaru/dynamic_yaru.dart";
import "package:flutter/foundation.dart";
import "package:system_theme/system_theme.dart";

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
