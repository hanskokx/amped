import "package:amped_l10n/amped_l10n.dart";
import "package:amped_skin/amped_skin.dart";
import "package:amped_wasabi/amped_wasabi.dart";
import "package:flutter/foundation.dart" show ValueChanged, VoidCallback;
import "package:window_dock/window_dock.dart";

import "../extensions/skin_views.dart";
import "../services/skin_manager.dart";

/// The Skins menu: the skin browsers, the installed skins to choose from,
/// and the color themes of the modern skin that is on. The skin studio's
/// entry is there when [onOpenStudio] is given: the studio is for the desktop.
abstract final class SkinsMenu {
  static List<NativeMenuItem> items({
    required AppLocalizations localizations,
    required SkinManager skins,
    required Skin skin,
    required WasabiHost wasabi,
    required VoidCallback onOpenBrowser,
    required VoidCallback onOpenOnlineBrowser,
    VoidCallback? onOpenStudio,
    ValueChanged<String>? onLoadFailed,
  }) {
    final active = skins.active.name;
    return [
      NativeMenuItem(
        label: localizations.skinBrowser,
        shortcut: "Alt+S",
        onSelected: onOpenBrowser,
      ),
      NativeMenuItem(
        label: localizations.onlineSkinBrowser,
        symbol: "globe",
        onSelected: onOpenOnlineBrowser,
      ),
      if (onOpenStudio != null)
        NativeMenuItem(
          label: localizations.skinStudioMenu,
          onSelected: onOpenStudio,
        ),
      const NativeMenuItem.separator(),
      for (final info in skins.sortedSkins)
        NativeMenuItem(
          label: info.name,
          checked: info.name == active,
          onSelected: () async {
            if (!await skins.apply(info)) onLoadFailed?.call(info.name);
          },
        ),
      ...colorThemes(localizations: localizations, skin: skin, wasabi: wasabi),
    ];
  }

  /// The active modern skin's color themes, to choose from, below a
  /// separator (the classic player's Color Themes menu); empty when the skin
  /// has fewer than two.
  static List<NativeMenuItem> colorThemes({
    required AppLocalizations localizations,
    required Skin skin,
    required WasabiHost wasabi,
  }) {
    final modern = skin.wasabi;
    if (modern == null || modern.colorThemes.sets.length < 2) return const [];
    final themes = modern.colorThemes;
    final current = themes.current?.name;
    return [
      const NativeMenuItem.separator(),
      NativeMenuItem(
        label: localizations.colorThemes,
        children: [
          for (final name in themes.names)
            NativeMenuItem(
              label: name,
              checked: name == current,
              onSelected: () => wasabiSelectColorTheme(modern, wasabi, name),
            ),
          const NativeMenuItem.separator(),
          NativeMenuItem(
            label: localizations.shareColorThemes,
            checkable: true,
            checked: wasabiSharesColorTheme(wasabi),
            onSelected: () => wasabiShareColorTheme(
              wasabi,
              share: !wasabiSharesColorTheme(wasabi),
            ),
          ),
        ],
      ),
    ];
  }
}
