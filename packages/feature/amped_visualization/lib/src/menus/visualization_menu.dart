import "dart:ui" show Locale;

import "package:amped_l10n/amped_l10n.dart";
import "package:flutter/foundation.dart" show VoidCallback;
import "package:window_dock/window_dock.dart";

import "../generated/visualization_localizations.dart";
import "../services/vis_host.dart";

/// The Visualization menu, and the options menu of a classic skin's
/// visualization window.
abstract final class VisualizationMenu {
  /// Starting or stopping the plugin, and choosing one.
  static List<NativeMenuItem> items({
    required AppLocalizations localizations,
    required VoidCallback onToggle,
    required VoidCallback onSelect,
  }) {
    final l10n = lookupVisualizationLocalizations(
      Locale(localizations.localeName.split("_").first),
    );
    return [
      NativeMenuItem(
        label: l10n.startStopPlugin,
        shortcut: "Ctrl+Shift+K",
        onSelected: onToggle,
      ),
      NativeMenuItem(
        label: l10n.selectPlugin,
        shortcut: "Ctrl+K",
        onSelected: onSelect,
      ),
    ];
  }

  /// The Visualization menu with the module navigation of the classic
  /// player's base skin.
  static List<NativeMenuItem> options({
    required AppLocalizations localizations,
    required VisHost vis,
    required VoidCallback onToggle,
    required VoidCallback onSelect,
  }) => [
    NativeMenuItem(label: localizations.previous, onSelected: vis.previous),
    NativeMenuItem(label: localizations.next, onSelected: vis.next),
    NativeMenuItem(
      label: localizations.random,
      checkable: true,
      checked: vis.random,
      onSelected: () => vis.setRandom(!vis.random),
    ),
    NativeMenuItem(
      label: localizations.fullscreen,
      shortcut: "Alt+Enter",
      onSelected: vis.toggleFullscreen,
    ),
    const NativeMenuItem.separator(),
    ...items(
      localizations: localizations,
      onToggle: onToggle,
      onSelect: onSelect,
    ),
  ];
}
