import "package:amped_theme/amped_theme.dart";
import "package:flutter/foundation.dart";
import "package:system_theme/system_theme.dart";

/// Keeps [appearance] told of the system's accent color, where it has one.
Future<void> followSystemAccent(AppearanceService appearance) async {
  if (defaultTargetPlatform == TargetPlatform.iOS) return;
  SystemTheme.fallbackColor = AmpedColors.accent;
  await SystemTheme.accentColor.load();
  appearance.setSystemColor(SystemTheme.accentColor.accent);
  SystemTheme.onChange.listen(
    (color) => appearance.setSystemColor(color.accent),
  );
}
