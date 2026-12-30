import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:flutter/foundation.dart";

import "../generated/skin_studio_localizations.dart";
import "command_state.dart";
import "studio_command_id.dart";

/// What the active pane shows, which the Document menu follows.
enum DocumentKind { none, picture, cursor, code }

/// A skin opened lately, for File > Open recent.
typedef RecentEntry = ({String name, VoidCallback open});

/// The studio's menus, with each command as [states] has it.
List<MenuStripMenu> studioMenus(
  SkinStudioLocalizations l10n,
  CommandStates states, {
  required DocumentKind document,
  required TargetPlatform platform,
  List<RecentEntry> recent = const [],
}) {
  MenuStripItem item(StudioCommandId id, [String? short]) {
    final state = states[id];
    // Two commands share a key, and only the one that applies shows it.
    final shared =
        id == StudioCommandId.transform || id == StudioCommandId.goToSymbol;
    return MenuStripItem(
      id: id.name,
      label: state?.label ?? short ?? id.label(l10n),
      onSelected: state?.run,
      checked: state?.checked,
      shortcut: (shared && state?.run == null) || keyTaken(id, states)
          ? null
          : id.shownKey(platform),
    );
  }

  List<MenuStripEntry> lines(List<StudioCommandId?> ids) => [
    for (final id in ids) id == null ? const MenuStripDivider() : item(id),
  ];

  MenuStripMenu menu(String id, String label, List<MenuStripEntry> entries) =>
      MenuStripMenu(id: id, label: label, entries: entries);

  final goTo = MenuStripSubmenu(
    id: "goTo",
    label: l10n.skinStudioGoTo,
    entries: [
      item(StudioCommandId.goToFile, l10n.skinStudioGoToFileItem),
      item(StudioCommandId.goToSymbol, l10n.skinStudioGoToSymbolItem),
      item(StudioCommandId.goToLine, l10n.skinStudioGoToLineItem),
      item(StudioCommandId.goToDefinition, l10n.skinStudioGoToDefinitionItem),
      item(StudioCommandId.findReferences, l10n.skinStudioGoToReferencesItem),
    ],
  );

  final about = switch (document) {
    DocumentKind.picture => const [
      StudioCommandId.placeImage,
      StudioCommandId.canvasSize,
      StudioCommandId.hueSaturation,
      StudioCommandId.replaceColor,
      StudioCommandId.showInXml,
    ],
    DocumentKind.cursor => const [
      StudioCommandId.hueSaturation,
      StudioCommandId.replaceColor,
      StudioCommandId.importImages,
      StudioCommandId.importStrip,
      StudioCommandId.makeAnimated,
    ],
    DocumentKind.code => const [
      StudioCommandId.run,
      StudioCommandId.compile,
      StudioCommandId.format,
      StudioCommandId.compareSaved,
    ],
    DocumentKind.none => const <StudioCommandId>[],
  };

  return [
    menu("file", l10n.skinStudioMenuFile, [
      MenuStripSubmenu(
        id: "new",
        label: l10n.skinStudioNew,
        entries: [
          item(StudioCommandId.newClassic, l10n.skinStudioMenuNewClassic),
          item(StudioCommandId.newModern, l10n.skinStudioMenuNewModern),
        ],
      ),
      item(StudioCommandId.open),
      item(StudioCommandId.openFolder),
      MenuStripSubmenu(
        id: "openRecent",
        label: l10n.skinStudioOpenRecent,
        entries: [
          for (final (i, skin) in recent.indexed)
            MenuStripItem(
              id: "recent/$i",
              label: skin.name,
              onSelected: skin.open,
            ),
        ],
      ),
      const MenuStripDivider(),
      ...lines(const [
        StudioCommandId.closeTab,
        StudioCommandId.closeSkin,
        null,
        StudioCommandId.save,
        StudioCommandId.saveAll,
        null,
        StudioCommandId.convert,
        null,
        StudioCommandId.export,
      ]),
    ]),
    menu(
      "edit",
      l10n.skinStudioMenuEdit,
      lines(const [
        StudioCommandId.undo,
        StudioCommandId.redo,
        null,
        StudioCommandId.cut,
        StudioCommandId.copy,
        StudioCommandId.paste,
        StudioCommandId.delete,
        null,
        StudioCommandId.transform,
        null,
        StudioCommandId.find,
        StudioCommandId.findInFiles,
        null,
        StudioCommandId.toggleComment,
        StudioCommandId.rename,
      ]),
    ),
    menu("document", l10n.skinStudioMenuDocument, [
      ...lines(about),
      if (about.isNotEmpty) const MenuStripDivider(),
      goTo,
    ]),
    menu("layer", l10n.skinStudioMenuLayer, [
      ...lines(const [
        StudioCommandId.addLayer,
        StudioCommandId.duplicateLayer,
        StudioCommandId.removeLayer,
        StudioCommandId.renameLayer,
        null,
        StudioCommandId.group,
        StudioCommandId.ungroup,
        null,
      ]),
      MenuStripSubmenu(
        id: "mask",
        label: l10n.skinStudioLayerMask,
        entries: lines(const [
          StudioCommandId.addMask,
          StudioCommandId.hideAllMask,
          StudioCommandId.revealSelectionMask,
          StudioCommandId.hideSelectionMask,
          StudioCommandId.maskFromTransparency,
          null,
          StudioCommandId.editMask,
          StudioCommandId.enableMask,
          StudioCommandId.linkMask,
          StudioCommandId.invertMask,
          null,
          StudioCommandId.applyMask,
          StudioCommandId.removeMask,
        ]),
      ),
      MenuStripSubmenu(
        id: "vectorMask",
        label: l10n.skinStudioVectorMask,
        entries: [
          item(StudioCommandId.revealAllVectorMask, l10n.skinStudioRevealAll),
          item(StudioCommandId.hideAllVectorMask, l10n.skinStudioHideAll),
          ...lines(const [
            StudioCommandId.addVectorMask,
            null,
            StudioCommandId.editVectorMask,
            StudioCommandId.enableVectorMask,
            StudioCommandId.linkVectorMask,
            null,
            StudioCommandId.rasterizeVectorMask,
            StudioCommandId.removeVectorMask,
          ]),
        ],
      ),
      ...lines(const [StudioCommandId.clippingMask]),
      MenuStripSubmenu(
        id: "layerStyle",
        label: l10n.skinStudioLayerStyle,
        entries: lines(const [
          StudioCommandId.layerStyle,
          null,
          StudioCommandId.copyLayerStyle,
          StudioCommandId.pasteLayerStyle,
          StudioCommandId.clearLayerStyle,
        ]),
      ),
      MenuStripSubmenu(
        id: "blend",
        label: l10n.skinStudioBlend,
        entries: [
          item(StudioCommandId.blendNormal, l10n.skinStudioBlendNormal),
          item(StudioCommandId.blendMultiply, l10n.skinStudioBlendMultiply),
          item(StudioCommandId.blendScreen, l10n.skinStudioBlendScreen),
          item(StudioCommandId.blendOverlay, l10n.skinStudioBlendOverlay),
          item(StudioCommandId.blendDarken, l10n.skinStudioBlendDarken),
          item(StudioCommandId.blendLighten, l10n.skinStudioBlendLighten),
        ],
      ),
      const MenuStripDivider(),
      ...lines(const [
        StudioCommandId.showLayer,
        StudioCommandId.lockLayer,
        null,
        StudioCommandId.layerUp,
        StudioCommandId.layerDown,
        null,
        StudioCommandId.mergeDown,
        StudioCommandId.flatten,
      ]),
    ]),
    menu(
      "select",
      l10n.skinStudioMenuSelect,
      lines(const [
        StudioCommandId.selectAll,
        StudioCommandId.deselect,
        StudioCommandId.invert,
        null,
        StudioCommandId.feather,
      ]),
    ),
    menu(
      "view",
      l10n.skinStudioMenuView,
      lines(const [
        StudioCommandId.zoomIn,
        StudioCommandId.zoomOut,
        StudioCommandId.zoomFit,
        null,
        StudioCommandId.grid,
        StudioCommandId.partMap,
        StudioCommandId.rulers,
        StudioCommandId.guides,
        StudioCommandId.snap,
        StudioCommandId.clearGuides,
        null,
        StudioCommandId.wrapLines,
        StudioCommandId.toggleGraphics,
        null,
        StudioCommandId.palette,
      ]),
    ),
    menu(
      "window",
      l10n.skinStudioMenuWindow,
      lines(const [
        StudioCommandId.files,
        StudioCommandId.problems,
        StudioCommandId.console,
        StudioCommandId.search,
        null,
        StudioCommandId.colorPanel,
        StudioCommandId.propertiesPanel,
        StudioCommandId.layersPanel,
        StudioCommandId.picturePanel,
        null,
        StudioCommandId.reference,
        StudioCommandId.outline,
        StudioCommandId.debugger,
        StudioCommandId.cursors,
        StudioCommandId.previewPane,
        StudioCommandId.editWindows,
        null,
        StudioCommandId.splitRight,
        StudioCommandId.splitDown,
        StudioCommandId.unsplit,
      ]),
    ),
    menu(
      "help",
      l10n.skinStudioMenuHelp,
      lines(const [StudioCommandId.guide]),
    ),
  ];
}

/// The commands that can run, in the order of the menus, for the command
/// palette.
List<(StudioCommandId, CommandState)> paletteCommands(CommandStates states) => [
  for (final id in StudioCommandId.values)
    if (states[id] case final state? when state.run != null) (id, state),
];
