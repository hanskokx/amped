import "package:flutter/foundation.dart";

import "../generated/skin_studio_localizations.dart";
import "../graphics/bitmap_document.dart";
import "../graphics/layer_panel.dart";
import "../graphics/layer_style.dart";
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
  required VoidCallback onStyle,
}) {
  final layers = document.layers;
  final active = document.active;
  final layer = layers[active];
  final free = !layer.locked;
  // Commands on layers as a whole take all those picked.
  final chosen = document.picks.chosen(document);
  final several = chosen.length > 1;
  final allFree = chosen.every((i) => !layers[i].locked);
  void change(BitmapLayer Function(BitmapLayer) each) => document.changeLayers(
    document.picks.chosen(document).where((i) => !document.layers[i].locked),
    each,
  );
  CommandState run(VoidCallback change, {bool when = true, bool? checked}) =>
      CommandState(when ? () => onChange(change) : null, checked: checked);

  // Mask commands go to the group picked in the list, else to the layer.
  final picked = document.picks.groupOf(document)?.id;
  final target = picked == document.picks.group ? picked : null;
  final mask = document.maskOf(target);
  final vector = document.vectorOf(target);
  final canAdd = free && mask == null;
  final selected = document.picks.selection != null;
  CommandState blend(LayerBlend blend) => run(
    () => several
        ? change((l) => l.copyWith(blend: blend))
        : document.setBlend(blend),
    when: free,
    checked: layer.blend == blend,
  );

  return {
    StudioCommandId.addLayer: run(
      () => document.addLayer(
        l10n.skinStudioLayerName(document.layers.length + 1),
      ),
    ),
    StudioCommandId.duplicateLayer: run(() {
      String named(BitmapLayer l) =>
          l10n.skinStudioLayerCopy(layerName(l10n, l));
      final picked = document.picks.chosen(document);
      if (picked.length > 1) {
        document.duplicateLayers(picked, named);
      } else {
        document.duplicateLayer(named(_activeLayer(document)));
      }
    }),
    StudioCommandId.removeLayer: run(
      () {
        final picked = document.picks.chosen(document);
        picked.length > 1
            ? document.removeLayers(picked)
            : document.removeLayer();
      },
      when: allFree && layers.length > chosen.length,
    ),
    StudioCommandId.renameLayer: CommandState(
      free
          ? () {
              onRename();
              document.picks.renaming = _activeLayer(document).pixels;
            }
          : null,
    ),
    StudioCommandId.group: run(() => groupPicked(document, l10n)),
    StudioCommandId.ungroup: run(
      () {
        final group = document.picks.groupOf(document);
        if (group != null) document.dissolveGroup(group.id);
      },
      when: layer.group != null,
    ),
    StudioCommandId.addMask: run(
      () => document.addMask(group: target),
      when: canAdd,
    ),
    StudioCommandId.hideAllMask: run(
      () => document.addMask(hide: true, group: target),
      when: canAdd,
    ),
    StudioCommandId.revealSelectionMask: run(
      () => document.addMask(from: document.picks.selection, group: target),
      when: canAdd && selected,
    ),
    StudioCommandId.hideSelectionMask: run(
      () => document.addMask(
        from: document.picks.selection,
        hide: true,
        group: target,
      ),
      when: canAdd && selected,
    ),
    StudioCommandId.maskFromTransparency: run(
      document.addMaskFromTransparency,
      when: canAdd && target == null,
    ),
    StudioCommandId.editMask: run(
      () {
        if (document.editingMask) {
          document.editingMask = false;
        } else if (target != null) {
          document.editGroupMask(target);
        } else {
          document.editingMask = true;
        }
      },
      when: mask != null,
      checked: document.editingMask,
    ),
    StudioCommandId.enableMask: run(
      () => document.setMask(
        enabled: !document.maskOf(target)!.enabled,
        group: target,
      ),
      when: free && mask != null,
      checked: mask?.enabled ?? false,
    ),
    StudioCommandId.linkMask: run(
      () => document.setMask(
        linked: !document.maskOf(target)!.linked,
        group: target,
      ),
      when: free && mask != null,
      checked: mask?.linked ?? false,
    ),
    StudioCommandId.invertMask: run(
      () => document.invertMask(group: document.editingGroupMask),
      when: free && document.editingMask,
    ),
    StudioCommandId.applyMask: run(
      document.applyMask,
      when: free && mask != null && target == null,
    ),
    StudioCommandId.removeMask: run(
      () => document.removeMask(group: target),
      when: free && mask != null,
    ),
    StudioCommandId.addVectorMask: run(
      () => document.addVectorMask(group: target),
      when: free && document.workPath != null && vector == null,
    ),
    StudioCommandId.revealAllVectorMask: run(
      () => document.addEmptyVectorMask(group: target),
      when: free && (vector == null || vector.blank && vector.hides),
    ),
    StudioCommandId.hideAllVectorMask: run(
      () => document.addEmptyVectorMask(hide: true, group: target),
      when: free && (vector == null || vector.blank && !vector.hides),
    ),
    StudioCommandId.rasterizeVectorMask: run(
      () => document.rasterizeVectorMask(group: target),
      when: free && vector != null,
    ),
    StudioCommandId.editVectorMask: run(
      () => document.editingVector
          ? document.leaveVector()
          : document.editVector(group: target),
      when: vector != null,
      checked: document.editingVector,
    ),
    StudioCommandId.enableVectorMask: run(
      () => document.setVectorMask(
        enabled: !document.vectorOf(target)!.enabled,
        group: target,
      ),
      when: free && vector != null,
      checked: vector?.enabled ?? false,
    ),
    StudioCommandId.linkVectorMask: run(
      () => document.setVectorMask(
        linked: !document.vectorOf(target)!.linked,
        group: target,
      ),
      when: free && vector != null,
      checked: vector?.linked ?? false,
    ),
    StudioCommandId.removeVectorMask: run(
      () => document.removeVectorMask(group: target),
      when: free && vector != null,
    ),
    StudioCommandId.clippingMask: CommandState(
      layer.clipped || document.canClip(active)
          ? () => onChange(
              () => document.setClipped(
                document.active,
                clipped: !_activeLayer(document).clipped,
              ),
            )
          : null,
      label: layer.clipped
          ? l10n.skinStudioReleaseClipping
          : l10n.skinStudioCreateClipping,
    ),
    StudioCommandId.layerStyle: CommandState(free ? onStyle : null),
    // Run as a change, so that the menus then offer to paste it.
    StudioCommandId.copyLayerStyle: run(
      () => LayerStyle.copied = _activeLayer(document).style,
      when: layer.style != null,
    ),
    StudioCommandId.pasteLayerStyle: run(
      () => document.setStyle(LayerStyle.copied),
      when: free && LayerStyle.copied != null,
    ),
    StudioCommandId.clearLayerStyle: run(
      () => document.setStyle(null),
      when: free && layer.style != null,
    ),
    StudioCommandId.blendNormal: blend(LayerBlend.normal),
    StudioCommandId.blendMultiply: blend(LayerBlend.multiply),
    StudioCommandId.blendScreen: blend(LayerBlend.screen),
    StudioCommandId.blendOverlay: blend(LayerBlend.overlay),
    StudioCommandId.blendDarken: blend(LayerBlend.darken),
    StudioCommandId.blendLighten: blend(LayerBlend.lighten),
    StudioCommandId.showLayer: run(
      () {
        final visible = !_activeLayer(document).visible;
        document.changeLayers(
          document.picks.chosen(document),
          (l) => l.copyWith(visible: visible),
        );
      },
      checked: layer.visible,
    ),
    StudioCommandId.lockLayer: run(
      () {
        final locked = !_activeLayer(document).locked;
        document.changeLayers(
          document.picks.chosen(document),
          (l) => l.copyWith(locked: locked),
        );
      },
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
    StudioCommandId.flatten: run(document.flatten, when: document.canFlatten),
  };
}
