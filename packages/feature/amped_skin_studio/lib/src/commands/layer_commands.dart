import "package:flutter/foundation.dart";

import "../generated/skin_studio_localizations.dart";
import "../graphics/bitmap_document.dart";
import "../graphics/layer_panel.dart";
import "command_state.dart";
import "studio_command_id.dart";

// Looked up when a command runs: the active layer can have changed since the
// menus were built.
BitmapLayer _activeLayer(BitmapDocument document) =>
    document.layers[document.active];

/// The states of the Layer menu for [document]. A change goes through
/// [onChange], which shows and writes it; [onRename] brings up the layer list,
/// which the name is typed in.
CommandStates layerCommands(
  BitmapDocument document,
  SkinStudioLocalizations l10n, {
  required ValueChanged<VoidCallback> onChange,
  required VoidCallback onRename,
}) {
  final layers = document.layers;
  final active = document.active;
  final layer = layers[active];
  final free = !layer.locked;
  CommandState run(VoidCallback change, {bool when = true, bool? checked}) =>
      CommandState(when ? () => onChange(change) : null, checked: checked);

  final chosen = document.picks.chosen(document);
  CommandState blend(LayerBlend blend) => run(
    () => document.setBlend(blend),
    when: free,
    checked: layer.blend == blend,
  );

  return {
    StudioCommandId.addLayer: run(
      () => document.addLayer(
        l10n.skinStudioLayerName(document.layers.length + 1),
      ),
    ),
    StudioCommandId.duplicateLayer: run(
      () => document.duplicateLayer(
        l10n.skinStudioLayerCopy(layerName(l10n, _activeLayer(document))),
      ),
    ),
    StudioCommandId.removeLayer: run(
      document.removeLayer,
      when: free && layers.length > 1,
    ),
    StudioCommandId.renameLayer: CommandState(
      free
          ? () {
              onRename();
              document.picks.renaming = _activeLayer(document).pixels;
            }
          : null,
    ),
    StudioCommandId.group: run(
      () => groupPicked(document, l10n),
      when: chosen.length > 1 || layer.group == null,
    ),
    StudioCommandId.ungroup: run(
      () {
        final group = _activeLayer(document).group;
        if (group != null) document.dissolveGroup(group.id);
      },
      when: layer.group != null,
    ),
    StudioCommandId.addMask: run(
      document.addMask,
      when: free && layer.mask == null,
    ),
    StudioCommandId.editMask: run(
      () => document.editingMask = !document.editingMask,
      when: layer.mask != null,
      checked: document.editingMask,
    ),
    StudioCommandId.applyMask: run(
      document.applyMask,
      when: free && layer.mask != null,
    ),
    StudioCommandId.removeMask: run(
      document.removeMask,
      when: free && layer.mask != null,
    ),
    StudioCommandId.blendNormal: blend(LayerBlend.normal),
    StudioCommandId.blendMultiply: blend(LayerBlend.multiply),
    StudioCommandId.blendScreen: blend(LayerBlend.screen),
    StudioCommandId.blendOverlay: blend(LayerBlend.overlay),
    StudioCommandId.blendDarken: blend(LayerBlend.darken),
    StudioCommandId.blendLighten: blend(LayerBlend.lighten),
    StudioCommandId.showLayer: run(
      () => document.showLayer(
        document.active,
        visible: !_activeLayer(document).visible,
      ),
      checked: layer.visible,
    ),
    StudioCommandId.lockLayer: run(
      () => document.lockLayer(
        document.active,
        locked: !_activeLayer(document).locked,
      ),
      checked: layer.locked,
    ),
    StudioCommandId.layerUp: run(
      () => document.moveLayer(1),
      when: free && active < layers.length - 1,
    ),
    StudioCommandId.layerDown: run(
      () => document.moveLayer(-1),
      when: free && active > 0,
    ),
    StudioCommandId.mergeDown: run(
      document.mergeDown,
      when: document.canMergeDown,
    ),
    StudioCommandId.flatten: run(document.flatten, when: document.layered),
  };
}
