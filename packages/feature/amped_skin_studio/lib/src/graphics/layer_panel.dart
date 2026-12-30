import "dart:async";
import "dart:math";
import "dart:typed_data";

import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_shared_ui/design.dart" hide StudioPanel;
import "package:amped_theme/amped_theme.dart";
import "package:flutter/gestures.dart";
import "package:flutter/services.dart";
import "package:material_ui/material_ui.dart";

import "../generated/skin_studio_localizations.dart";
import "bitmap_document.dart";
import "layer_art.dart";
import "layer_picks.dart";
import "layer_style.dart";
import "layer_style_dialog.dart";
import "paint_state.dart";
import "selection.dart";

/// The layers of a picture, the top one first, to draw on one, hide, order,
/// name, lock, group, add and remove them. Ctrl or Cmd and Shift pick several;
/// Ctrl or Cmd+G groups them, and with Shift takes a group apart.
class LayerPanel extends StatefulWidget {
  const LayerPanel({
    required this.document,
    required this.onChange,
    this.onPreview,
    super.key,
  });

  /// Shows a change being tried, without writing it; [onChange] where null.
  final ValueChanged<VoidCallback>? onPreview;

  final BitmapDocument document;

  /// Runs a change to the layers, for it to be shown and written.
  final ValueChanged<VoidCallback> onChange;

  @override
  State<LayerPanel> createState() => _LayerPanelState();
}

class _LayerPanelState extends State<LayerPanel> {
  // The groups whose layers are not listed.
  final Set<int> _closed = {};
  // The layers whose effects are not listed, by their pixels.
  final Set<Uint32List> _folded = Set.identity();

  BitmapDocument get document => widget.document;

  LayerPicks get _picks => document.picks;
  Set<Uint32List> get _picked => _picks.picked;
  Object? get _renaming => _picks.renaming;
  // What was clicked a moment ago, so a second click renames it.
  Object? _clicked;
  Timer? _clickedFor;
  final FocusNode _focus = FocusNode();
  final ScrollController _scroll = ScrollController();
  // Where what is dragged would go, to be marked there.
  ({Object row, _Drop drop})? _over;
  EdgeDraggingAutoScroller? _scroller;

  void _renamed() => setState(() {
    // A layer being named has to be in the list.
    for (final layer in document.layers) {
      if (identical(layer.pixels, _renaming)) {
        _closed.removeAll(groupsOf(layer).map((g) => g.id));
      }
    }
  });

  @override
  void initState() {
    super.initState();
    _picks.addListener(_renamed);
  }

  @override
  void didUpdateWidget(LayerPanel old) {
    super.didUpdateWidget(old);
    if (old.document == document) return;
    old.document.picks
      ..removeListener(_renamed)
      ..forgetRenaming();
    _picks.addListener(_renamed);
  }

  @override
  void dispose() {
    _picks
      ..removeListener(_renamed)
      ..forgetRenaming();
    _clickedFor?.cancel();
    _scroller?.stopAutoScroll();
    _scroll.dispose();
    _focus.dispose();
    super.dispose();
  }

  // A click on a mask's thumbnail: of the layer at [i], or of the group
  // [group].
  void _tapMask(int i, {int? group}) {
    final keys = HardwareKeyboard.instance;
    _focus.requestFocus();
    final command = keys.isControlPressed || keys.isMetaPressed;
    if (command) {
      _picks.load(
        SelectionRequest(
          group == null
              ? document.maskSelection(layer: i)
              : document.maskSelection(group: group),
          add: keys.isShiftPressed,
          remove: keys.isAltPressed,
        ),
      );
      return;
    }
    final (shift, alt) = (keys.isShiftPressed, keys.isAltPressed);
    if (group == null) _picks.group = null;
    widget.onChange(() {
      document.active = i;
      if (shift) {
        document.setMask(
          enabled: !document.maskOf(group)!.enabled,
          group: group,
        );
        return;
      }
      if (group != null) {
        _picks.group = group;
        document.editGroupMask(group);
      } else {
        document.editingMask = true;
      }
      if (alt) {
        document.maskView = document.picks.view == MaskView.mask
            ? MaskView.picture
            : MaskView.mask;
      }
    });
  }

  // A click on a vector mask's thumbnail: of the layer at [i], or of the
  // group [group].
  void _tapVector(int i, {int? group}) {
    final shift = HardwareKeyboard.instance.isShiftPressed;
    _focus.requestFocus();
    if (group == null) _picks.group = null;
    widget.onChange(() {
      document.active = i;
      if (shift) {
        document.setVectorMask(
          enabled: !document.vectorOf(group)!.enabled,
          group: group,
        );
        return;
      }
      if (group != null) _picks.group = group;
      document
        ..maskView = MaskView.picture
        ..editVector(group: group);
    });
  }

  // A click on a layer's own thumbnail.
  void _tapPixels(int i) {
    final keys = HardwareKeyboard.instance;
    _focus.requestFocus();
    if (keys.isControlPressed || keys.isMetaPressed) {
      final layer = document.layers[i];
      final picked = PixelSelection.masked(
        document.width,
        document.height,
        Uint8List.fromList([for (final p in layer.pixels) p >>> 24]),
      );
      _picks.load(
        SelectionRequest(
          picked.bounds == null ? null : picked,
          add: keys.isShiftPressed,
          remove: keys.isAltPressed,
        ),
      );
      return;
    }
    _picks.group = null;
    widget.onChange(() {
      document
        ..active = i
        ..editingMask = false
        ..maskView = MaskView.picture;
    });
    if (_again(("style", i))) _style(i);
  }

  // Whether this is the second of two quick clicks on [what].
  bool _again(Object what) {
    final again = _clicked == what;
    _clickedFor?.cancel();
    _clicked = again ? null : what;
    if (!again) {
      _clickedFor = Timer(kDoubleTapTimeout, () => _clicked = null);
    }
    return again;
  }

  void _pick(int i) {
    final keys = HardwareKeyboard.instance;
    final layers = document.layers;
    _focus.requestFocus();
    _picks.group = null;
    if (keys.isShiftPressed) {
      final from = document.active;
      setState(() {
        _picked.clear();
        for (var at = min(from, i); at <= max(from, i); at++) {
          _picked.add(layers[at].pixels);
        }
      });
      _picks.changed();
      return;
    }
    if (keys.isControlPressed || keys.isMetaPressed) {
      setState(() {
        if (_picked.isEmpty) _picked.add(layers[document.active].pixels);
        if (!_picked.remove(layers[i].pixels)) _picked.add(layers[i].pixels);
      });
      _picks.changed();
      if (_picked.contains(layers[i].pixels)) {
        widget.onChange(() => document.active = i);
      } else if (i == document.active && _picked.isNotEmpty) {
        // What is edited is one of those picked.
        final next = layers.lastIndexWhere((l) => _picked.contains(l.pixels));
        if (next >= 0) widget.onChange(() => document.active = next);
      }
      return;
    }
    setState(_picked.clear);
    _picks.changed();
    widget.onChange(() {
      document
        ..active = i
        ..editingMask = false;
    });
    if (_again(layers[i].pixels)) _rename(layers[i].pixels);
  }

  void _rename(Object what) => _picks.renaming = what;

  void _style(int i, [EffectKind? kind]) {
    _picks.group = null;
    widget.onChange(
      () => document
        ..active = i
        ..editingMask = false,
    );
    unawaited(
      showLayerStyle(
        context,
        document: document,
        onChange: widget.onChange,
        onPreview: widget.onPreview ?? widget.onChange,
        name: layerName(
          SkinStudioLocalizations.of(context),
          document.layers[i],
        ),
        kind: kind,
      ),
    );
  }

  // Changes the style of the layer at [i].
  void _restyle(int i, LayerStyle? style) => widget.onChange(
    () => document
      ..active = i
      ..setStyle(style),
  );

  // Whether the layers picked can all be deleted.
  bool get _removable {
    final picked = _picks.chosen(document);
    return picked.every((i) => !document.layers[i].locked) &&
        document.layers.length > picked.length;
  }

  // Changes the unlocked layers picked, or the active one.
  void _changePicked(BitmapLayer Function(BitmapLayer) each) =>
      document.changeLayers(
        _picks.chosen(document).where((i) => !document.layers[i].locked),
        each,
      );

  // What dragging the layer at [i] takes with it.
  _Dragged _draggedLayer(int i) {
    final layers = document.layers;
    return (
      layers: _picked.contains(layers[i].pixels)
          ? _picks.chosen(document)
          : [i],
      group: null,
    );
  }

  void _dragging(DragUpdateDetails details) {
    if (!_scroll.hasClients) return;
    final scrolled = _scroll.position.context;
    if (scrolled is! ScrollableState) return;
    _scroller ??= EdgeDraggingAutoScroller(scrolled, velocityScalar: 20);
    _scroller!.startAutoScrollIfNecessary(
      Rect.fromCenter(center: details.globalPosition, width: 1, height: 32),
    );
  }

  void _dragEnded() {
    _scroller?.stopAutoScroll();
    if (_over != null && mounted) setState(() => _over = null);
  }

  void _mark(({Object row, _Drop drop})? over) {
    if (over != _over) setState(() => _over = over);
  }

  // Puts what was dragged where it was dropped on the row of the layer at
  // [i], or of the group [heading] whose top layer that is.
  void _place(_Dragged dragged, _Drop drop, int i, LayerGroup? heading) {
    final layers = document.layers;
    final (at, into) = switch (heading) {
      null => (drop == _Drop.above ? i + 1 : i, groupsOf(layers[i])),
      final group => switch (drop) {
        _Drop.above => (i + 1, group.path.sublist(0, group.path.length - 1)),
        _Drop.into => (i + 1, group.path),
        _Drop.below => (
          document.membersOf(group.id).first,
          group.path.sublist(0, group.path.length - 1),
        ),
      },
    };
    widget.onChange(
      () => document.placeLayers(
        dragged.layers,
        at: at,
        into: into,
        whole: dragged.group,
      ),
    );
  }

  void _delete(Object dragged) {
    if (dragged case (:final int styled, :final EffectKind kind)) {
      _restyle(styled, document.layers[styled].style?.without(kind));
      return;
    }
    widget.onChange(() {
      switch (dragged) {
        case (layers: _, group: final int group):
          document.removeGroup(group);
        case (layers: final List<int> layers, group: null):
          document.removeLayers(layers);
        case (:final int layer, :final int? group, :final bool vector):
          document.active = layer;
          if (vector) {
            document.removeVectorMask(group: group);
          } else {
            document.removeMask(group: group);
          }
      }
    });
    _picks.group = null;
  }

  void _copy(_Dragged dragged, SkinStudioLocalizations l10n) {
    widget.onChange(() {
      if (dragged.group case final id?) {
        final name = document.groupById(id)!.name;
        document.duplicateGroup(id, l10n.skinStudioLayerCopy(name));
      } else {
        document.duplicateLayers(
          dragged.layers,
          (layer) => l10n.skinStudioLayerCopy(layerName(l10n, layer)),
        );
      }
    });
  }

  void _wrap(_Dragged dragged, SkinStudioLocalizations l10n) {
    final name = _newGroupName(document, l10n);
    widget.onChange(() {
      if (dragged.group case final id?) {
        document.wrapGroup(id, name);
      } else if (dragged.layers.length > 1) {
        document.groupLayers(dragged.layers, name);
      } else {
        document
          ..active = dragged.layers.single
          ..group(name);
      }
    });
  }

  // A click on the line between two layers with Alt clips the upper one to
  // the lower, or lets it go.
  void _clipAt(PointerDownEvent event, int i, BuildContext row) {
    if (!HardwareKeyboard.instance.isAltPressed) return;
    final height = row.size!.height;
    final y = event.localPosition.dy;
    final upper = y > height - 6
        ? i
        : y < 6 && i + 1 < document.layers.length
        ? i + 1
        : null;
    if (upper == null) return;
    widget.onChange(
      () => document.setClipped(
        upper,
        clipped: !document.layers[upper].clipped,
      ),
    );
  }

  void _group(SkinStudioLocalizations l10n) =>
      widget.onChange(() => groupPicked(document, l10n));

  void _duplicate(SkinStudioLocalizations l10n) {
    final picked = _picks.chosen(document);
    if (picked.length > 1) {
      _copy((layers: picked, group: null), l10n);
      return;
    }
    final layer = document.layers[document.active];
    widget.onChange(
      () => document.duplicateLayer(
        l10n.skinStudioLayerCopy(layerName(l10n, layer)),
      ),
    );
  }

  void _removePicked() {
    final picked = _picks.chosen(document);
    widget.onChange(
      () => picked.length > 1
          ? document.removeLayers(picked)
          : document.removeLayer(),
    );
  }

  void _dissolve([int? id]) {
    final group = id ?? _picks.groupOf(document)?.id;
    if (group != null) widget.onChange(() => document.dissolveGroup(group));
  }

  Future<void> _layerMenu(
    Offset at,
    int i,
    SkinStudioLocalizations l10n,
  ) async {
    final layer = document.layers[i];
    if (!_picked.contains(layer.pixels)) setState(_picked.clear);
    // The menu is about the row it was opened on, and the others picked.
    widget.onChange(() => document.active = i);
    final chosenLayers = _picks.chosen(document);
    _focus.requestFocus();
    StudioMenuEntry<Symbol> entry(
      Symbol value,
      String label, {
      bool enabled = true,
    }) => StudioMenuEntry(value: value, label: label, enabled: enabled);
    final chosen = await showStudioMenu<Symbol>(
      context: context,
      at: at,
      barrierLabel: l10n.skinStudioClose,
      entries: [
        entry(#rename, l10n.skinStudioRenameLayer, enabled: !layer.locked),
        entry(
          #lock,
          layer.locked ? l10n.skinStudioUnlockLayer : l10n.skinStudioLockLayer,
        ),
        const StudioMenuEntry.separator(),
        entry(#duplicate, l10n.skinStudioDuplicateLayer),
        entry(#merge, l10n.skinStudioMergeDown, enabled: document.canMergeDown),
        entry(#flatten, l10n.skinStudioFlatten, enabled: document.layered),
        const StudioMenuEntry.separator(),
        entry(#group, l10n.skinStudioGroupLayers),
        if (layer.group != null) ...[
          entry(#leave, l10n.skinStudioUngroupLayer),
          entry(#ungroup, l10n.skinStudioUngroup),
        ],
        const StudioMenuEntry.separator(),
        entry(
          #clip,
          layer.clipped
              ? l10n.skinStudioReleaseClipping
              : l10n.skinStudioCreateClipping,
          enabled: layer.clipped || document.canClip(i),
        ),
        const StudioMenuEntry.separator(),
        entry(#style, l10n.skinStudioLayerStyleCommand, enabled: !layer.locked),
        entry(
          #copyStyle,
          l10n.skinStudioCopyStyle,
          enabled: layer.style != null,
        ),
        entry(
          #pasteStyle,
          l10n.skinStudioPasteStyle,
          enabled: !layer.locked && LayerStyle.copied != null,
        ),
        entry(
          #clearStyle,
          l10n.skinStudioClearStyle,
          enabled: !layer.locked && layer.style != null,
        ),
        const StudioMenuEntry.separator(),
        if (layer.mask == null)
          entry(#mask, l10n.skinStudioAddMask, enabled: !layer.locked)
        else ...[
          entry(#apply, l10n.skinStudioApplyMask, enabled: !layer.locked),
          entry(#unmask, l10n.skinStudioRemoveMask, enabled: !layer.locked),
        ],
        entry(
          #remove,
          l10n.skinStudioRemoveLayer,
          enabled:
              chosenLayers.every((i) => !document.layers[i].locked) &&
              document.layers.length > chosenLayers.length,
        ),
      ],
    );
    if (!mounted || chosen == null) return;
    switch (chosen) {
      case #rename:
        _rename(layer.pixels);
      case #lock:
        widget.onChange(
          () => document.changeLayers(
            chosenLayers,
            (l) => l.copyWith(locked: !layer.locked),
          ),
        );
      case #duplicate:
        _duplicate(l10n);
      case #merge:
        widget.onChange(document.mergeDown);
      case #flatten:
        widget.onChange(document.flatten);
      case #group:
        _group(l10n);
      case #leave:
        widget.onChange(document.ungroup);
      case #ungroup:
        _dissolve();
      case #clip:
        widget.onChange(
          () => document.setClipped(i, clipped: !layer.clipped),
        );
      case #style:
        _style(i);
      case #copyStyle:
        // As a change, so that the menus offer to paste it.
        widget.onChange(() => LayerStyle.copied = layer.style);
      case #pasteStyle:
        _restyle(i, LayerStyle.copied);
      case #clearStyle:
        _restyle(i, null);
      case #mask:
        widget.onChange(document.addMask);
      case #apply:
        widget.onChange(
          () => document
            ..active = i
            ..applyMask(),
        );
      case #unmask:
        widget.onChange(document.removeMask);
      case #remove:
        _removePicked();
    }
  }

  // What can be done with the mask of the layer at [i], or of [group].
  Future<void> _maskMenu(
    Offset at,
    int i,
    SkinStudioLocalizations l10n, {
    required bool vector,
    int? group,
  }) async {
    // Read from what was clicked: another layer can be the active one.
    final mask = vector
        ? null
        : group == null
        ? document.layers[i].mask
        : document.maskOf(group);
    final drawn = !vector
        ? null
        : group == null
        ? document.layers[i].vector
        : document.vectorOf(group);
    if (group == null) {
      // The menu acts on the layer it was opened on.
      final layer = document.layers[i];
      if (vector ? layer.vector == null : layer.mask == null) return;
      widget.onChange(() => document.active = i);
    }
    final locked = document.layers[i].locked;
    final enabled = (vector ? drawn?.enabled : mask?.enabled) ?? true;
    final chosen = await showStudioMenu<Symbol>(
      context: context,
      at: at,
      barrierLabel: l10n.skinStudioClose,
      entries: [
        if (vector)
          StudioMenuEntry(value: #edit, label: l10n.skinStudioEditVectorMask)
        else ...[
          StudioMenuEntry(value: #edit, label: l10n.skinStudioEditMask),
          StudioMenuEntry(value: #alone, label: l10n.skinStudioShowMaskOnly),
          StudioMenuEntry(
            value: #overlay,
            label: l10n.skinStudioShowMaskOverlay,
          ),
        ],
        StudioMenuEntry(
          value: #enable,
          label: enabled
              ? l10n.skinStudioDisableMask
              : l10n.skinStudioEnableMask,
        ),
        const StudioMenuEntry.separator(),
        if (vector)
          StudioMenuEntry(
            value: #rasterize,
            label: l10n.skinStudioRasterizeVectorMask,
            enabled: !locked,
          )
        else if (group == null)
          StudioMenuEntry(
            value: #apply,
            label: l10n.skinStudioApplyMask,
            enabled: !locked,
          ),
        StudioMenuEntry(
          value: #delete,
          label: vector
              ? l10n.skinStudioDeleteVectorMask
              : l10n.skinStudioRemoveMask,
          enabled: !locked,
        ),
      ],
    );
    if (!mounted || chosen == null) return;
    if (group != null) _picks.group = group;
    widget.onChange(() {
      document.active = i;
      void edit() => group == null
          ? document.editingMask = true
          : document.editGroupMask(group);
      switch (chosen) {
        case #edit when vector:
          document.editVector(group: group);
        case #edit:
          edit();
          document.maskView = MaskView.picture;
        case #alone:
          edit();
          document.maskView = MaskView.mask;
        case #overlay:
          edit();
          document.maskView = MaskView.overlay;
        case #enable when vector:
          document.setVectorMask(enabled: !enabled, group: group);
        case #enable:
          document.setMask(enabled: !enabled, group: group);
        case #rasterize:
          document.rasterizeVectorMask(group: group);
        case #apply:
          document.applyMask();
        case #delete when vector:
          document.removeVectorMask(group: group);
        case #delete:
          document.removeMask(group: group);
      }
    });
  }

  Future<void> _groupMenu(
    Offset at,
    LayerGroup group,
    SkinStudioLocalizations l10n,
  ) async {
    final chosen = await showStudioMenu<Symbol>(
      context: context,
      at: at,
      barrierLabel: l10n.skinStudioClose,
      entries: [
        StudioMenuEntry(value: #rename, label: l10n.skinStudioRenameLayer),
        StudioMenuEntry(value: #ungroup, label: l10n.skinStudioUngroup),
      ],
    );
    if (!mounted) return;
    if (chosen == #rename) _rename(group.id);
    if (chosen == #ungroup) _dissolve(group.id);
  }

  // The height the panel's parts need, with a row or two of the list.
  static const double _least = 220;

  @override
  Widget build(BuildContext context) {
    final l10n = SkinStudioLocalizations.of(context);
    final layers = document.layers;
    final active = document.active;
    final layer = layers[active];
    // The group the buttons and its opacity act on: the one picked in the
    // list, or else the one the active layer is in most closely.
    final group = _picks.groupOf(document);
    // One list, so that a short panel scrolls. The top layer is listed first
    // and can be dragged to another place; a group's heading is above what is
    // in it.
    final count = layers.length;
    final rows = <(int, LayerGroup?, int, ({EffectKind? kind})?)>[];
    for (var i = count - 1; i >= 0; i--) {
      final own = groupsOf(layers[i]);
      final above = i == count - 1
          ? const <LayerGroup>[]
          : groupsOf(layers[i + 1]);
      var folded = false;
      for (final (depth, g) in own.indexed) {
        if (folded) break;
        if (depth >= sharedGroups(own, above)) {
          rows.add((i, g, depth, null));
        }
        folded = _closed.contains(g.id);
      }
      if (folded) continue;
      rows.add((i, null, own.length, null));
      final style = layers[i].style;
      if (style == null || _folded.contains(layers[i].pixels)) continue;
      // Under a styled layer: all its effects, and each of them.
      rows.add((i, null, own.length, (kind: null)));
      for (final kind in EffectKind.values) {
        if (style.effects.containsKey(kind)) {
          rows.add((i, null, own.length, (kind: kind)));
        }
      }
    }
    void change(VoidCallback run) => widget.onChange(run);
    final apple = switch (Theme.of(context).platform) {
      TargetPlatform.macOS || TargetPlatform.iOS => true,
      _ => false,
    };
    // The group picked in the list, which the opacity and the buttons along
    // the bottom then act on.
    final chosen = _picks.group != null && group?.id == _picks.group
        ? group
        : null;
    final mask = document.maskOf(chosen?.id);
    final vector = document.vectorOf(chosen?.id);
    final header = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
          child: StudioDropdown<LayerBlend>(
            label: _blendName(l10n, layer.blend),
            semanticLabel: l10n.skinStudioBlend,
            enabled: chosen == null && !layer.locked,
            dense: true,
            entries: [
              for (final blend in LayerBlend.values)
                StudioMenuEntry(
                  value: blend,
                  label: _blendName(l10n, blend),
                  radio: true,
                  check: blend == layer.blend
                      ? StudioCheck.checked
                      : StudioCheck.none,
                ),
            ],
            onSelected: (blend) => change(
              () => _changePicked((l) => l.copyWith(blend: blend)),
            ),
          ),
        ),
        _Opacity(
          key: ValueKey((chosen?.id, active, chosen?.opacity ?? layer.opacity)),
          value: chosen?.opacity ?? layer.opacity,
          onChanged: (value) => change(
            () => chosen == null
                ? _changePicked((l) => l.copyWith(opacity: value))
                : document.setGroupOpacity(chosen.id, value),
          ),
        ),
      ],
    );
    // Along the bottom, as Photoshop has them: a mask, a group, a layer and
    // the bin.
    final footer = Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        _LayerButton(
          tooltip: l10n.skinStudioLayerStyle,
          icon: Icons.auto_awesome,
          onPressed: document.locked || chosen != null
              ? null
              : () => _style(active),
        ),
        _LayerButton(
          tooltip: mask == null
              ? l10n.skinStudioAddMask
              : l10n.skinStudioPathMask,
          icon: Icons.filter_b_and_w_outlined,
          onPressed: document.locked || (mask != null && vector != null)
              ? null
              : () {
                  // What is selected shows, or everything; with Alt, is
                  // hidden.
                  final hide = HardwareKeyboard.instance.isAltPressed;
                  change(
                    mask == null
                        ? () => document.addMask(
                            from: _picks.selection,
                            hide: hide,
                            group: chosen?.id,
                          )
                        : () => document.addEmptyVectorMask(
                            hide: hide,
                            group: chosen?.id,
                          ),
                  );
                },
        ),
        _DropButton(
          onDropped: (dragged) => _wrap(dragged, l10n),
          child: _LayerButton(
            tooltip: l10n.skinStudioGroupLayer,
            icon: Icons.create_new_folder_outlined,
            onPressed: () => _group(l10n),
          ),
        ),
        _DropButton(
          onDropped: (dragged) => _copy(dragged, l10n),
          child: _LayerButton(
            tooltip: l10n.skinStudioAddLayer,
            icon: Icons.add,
            onPressed: () {
              _picks.group = null;
              change(
                () => document.addLayer(l10n.skinStudioLayerName(count + 1)),
              );
            },
          ),
        ),
        _BinTarget(
          onDropped: _delete,
          child: _LayerButton(
            // With a mask being edited, the bin takes the mask.
            tooltip: document.editingMask
                ? l10n.skinStudioRemoveMask
                : document.editingVector
                ? l10n.skinStudioDeleteVectorMask
                : chosen != null
                ? l10n.skinStudioRemoveGroup
                : l10n.skinStudioRemoveLayer,
            icon: Icons.delete_outline,
            onPressed: document.editingMask
                ? () => change(
                    () => document.removeMask(
                      group: document.editingGroupMask,
                    ),
                  )
                : document.editingVector
                ? () => change(
                    () => document.removeVectorMask(
                      group: document.editingGroupVector,
                    ),
                  )
                : chosen != null
                ? () => change(() => document.removeGroup(chosen.id))
                : _removable
                ? _removePicked
                : null,
          ),
        ),
      ],
    );
    final listed = ListView.builder(
      controller: _scroll,
      itemCount: rows.length,
      itemBuilder: (context, row) {
        final (i, heading, depth, effect) = rows[row];
        if (effect != null) {
          final style = layers[i].style!;
          final kind = effect.kind;
          final one = kind == null ? null : style.effects[kind]!;
          final name = kind == null
              ? l10n.skinStudioEffects
              : effectName(l10n, kind);
          final shown = one?.enabled ?? style.visible;
          return _Indented(
            key: ValueKey(("effect", i, kind)),
            depth: depth,
            child: _Row(
              dragged: null,
              label: name,
              mark: null,
              onDrag: _dragging,
              onDragEnd: _dragEnded,
              onOver: (drop) => _mark(
                drop == null
                    ? null
                    : (row: layers[i].pixels, drop: _Drop.below),
              ),
              onDropped: (dragged, _) => _place(dragged, _Drop.below, i, null),
              child: _EffectRow(
                dragged: kind == null ? null : (styled: i, kind: kind),
                name: name,
                shown: shown,
                tooltip: kind == null
                    ? shown
                          ? l10n.skinStudioHideAllEffects
                          : l10n.skinStudioShowAllEffects
                    : shown
                    ? l10n.skinStudioHideEffect(name)
                    : l10n.skinStudioShowEffect(name),
                onShow: () => _restyle(
                  i,
                  one == null
                      ? style.copyWith(visible: !shown)
                      : style.withEffect(one.copyWith(enabled: !shown)),
                ),
                onTap: () => _style(i, kind),
              ),
            ),
          );
        }
        if (heading != null) {
          final id = "layer group ${heading.id}";
          return _Indented(
            key: ValueKey(id),
            depth: depth,
            child: _Row(
              dragged: _renaming == heading.id
                  ? null
                  : (layers: document.membersOf(heading.id), group: heading.id),
              label: heading.name,
              folder: true,
              closed: _closed.contains(heading.id),
              mark: _over?.row == id ? _over!.drop : null,
              onDrag: _dragging,
              onDragEnd: _dragEnded,
              onOver: (drop) =>
                  _mark(drop == null ? null : (row: id, drop: drop)),
              onDropped: (dragged, drop) => _place(dragged, drop, i, heading),
              child: _GroupTile(
                index: i,
                selected: chosen?.id == heading.id,
                onMaskMenu: (at, {required vector}) => unawaited(
                  _maskMenu(at, i, l10n, group: heading.id, vector: vector),
                ),
                onLink: () => change(
                  () => document.setMask(
                    linked: !heading.mask!.linked,
                    group: heading.id,
                  ),
                ),
                onMaskDropped: (from) => change(
                  () => document.moveMask(
                    from.layer,
                    i,
                    fromGroup: from.group,
                    toGroup: heading.id,
                    vector: from.vector,
                    copy: HardwareKeyboard.instance.isAltPressed,
                  ),
                ),
                group: heading,
                closed: _closed.contains(heading.id),
                onToggle: () => setState(() {
                  if (!_closed.remove(heading.id)) _closed.add(heading.id);
                }),
                onShow: () => change(
                  () =>
                      document.showGroup(heading.id, visible: !heading.visible),
                ),
                // Picking a group picks its top layer.
                onPick: () {
                  _focus.requestFocus();
                  _picks.group = heading.id;
                  // A group has no pixels: a mask drawn on is put down.
                  change(
                    () => document
                      ..active = i
                      ..editingMask = false,
                  );
                  if (_again(heading.id)) _rename(heading.id);
                },
                onMenu: (at) => unawaited(_groupMenu(at, heading, l10n)),
                mask: heading.mask,
                width: document.width,
                height: document.height,
                editingMask: document.editingGroupMask == heading.id,
                onPickMask: () => _tapMask(i, group: heading.id),
                vector: heading.vector,
                editingVector: document.editingGroupVector == heading.id,
                onPickVector: () => _tapVector(i, group: heading.id),
                name: _renaming == heading.id
                    ? _NameField(
                        name: heading.name,
                        onDone: (name) {
                          _picks.renaming = null;
                          if (name != null && name.isNotEmpty) {
                            change(
                              () => document.renameGroup(heading.id, name),
                            );
                          }
                        },
                      )
                    : null,
              ),
            ),
          );
        }
        final shown = layers[i];
        final renaming = identical(_renaming, shown.pixels);
        final tile = GestureDetector(
          onSecondaryTapUp: (details) =>
              unawaited(_layerMenu(details.globalPosition, i, l10n)),
          child: _LayerTile(
            l10n: l10n,
            layer: shown,
            width: document.width,
            height: document.height,
            // With a group picked, it is what is selected, not its layers.
            selected:
                chosen == null &&
                (i == active || _picked.contains(shown.pixels)),
            editingMask: i == active && document.editingMask,
            name: renaming
                ? _NameField(
                    name: layerName(l10n, shown),
                    onDone: (name) {
                      _picks.renaming = null;
                      // The name it was shown under is not one given to it.
                      if (name != null && name != layerName(l10n, shown)) {
                        change(() => document.renameLayer(i, name));
                      }
                    },
                  )
                : null,
            effectsOpen: shown.style == null
                ? null
                : !_folded.contains(shown.pixels),
            onToggleEffects: () => setState(() {
              if (!_folded.remove(shown.pixels)) _folded.add(shown.pixels);
            }),
            onShow: () => change(
              () => document.showLayer(i, visible: !shown.visible),
            ),
            onLock: () => change(
              () => document.lockLayer(i, locked: !shown.locked),
            ),
            // Picking a layer changes no pixel.
            onPick: () => _pick(i),
            onPickPixels: () => _tapPixels(i),
            onPickMask: () => _tapMask(i),
            onPickVector: () => _tapVector(i),
            editingVector:
                document.active == i &&
                document.editingVector &&
                document.editingGroupVector == null,
            onMaskMenu: (at, {required vector}) =>
                unawaited(_maskMenu(at, i, l10n, vector: vector)),
            onLink: () => change(() {
              document
                ..active = i
                ..setMask(linked: !shown.mask!.linked);
            }),
            onMaskDropped: (from) => change(
              () => document.moveMask(
                from.layer,
                i,
                fromGroup: from.group,
                vector: from.vector,
                copy: HardwareKeyboard.instance.isAltPressed,
              ),
            ),
            index: i,
          ),
        );
        final id = shown.pixels;
        return _Indented(
          key: ObjectKey(id),
          depth: depth,
          child: _Row(
            // A name being typed is not dragged.
            dragged: renaming || shown.locked ? null : _draggedLayer(i),
            label: layerName(l10n, shown),
            mark: _over != null && identical(_over!.row, id)
                ? _over!.drop
                : null,
            onDrag: _dragging,
            onDragEnd: _dragEnded,
            onOver: (drop) =>
                _mark(drop == null ? null : (row: id, drop: drop)),
            onDropped: (dragged, drop) => _place(dragged, drop, i, null),
            child: Builder(
              builder: (context) => Listener(
                onPointerDown: (event) => _clipAt(event, i, context),
                child: tile,
              ),
            ),
          ),
        );
      },
    );
    // The room below the rows is the bottom of the stack, outside any group.
    final list = DragTarget<_Dragged>(
      onMove: (_) =>
          _mark((row: document.layers.first.pixels, drop: _Drop.below)),
      onLeave: (_) => _mark(null),
      onAcceptWithDetails: (details) {
        _mark(null);
        change(
          () => document.placeLayers(
            details.data.layers,
            at: 0,
            into: const [],
            whole: details.data.group,
          ),
        );
      },
      builder: (context, _, _) => listed,
    );
    return CallbackShortcuts(
      bindings: {
        SingleActivator(
          LogicalKeyboardKey.keyG,
          control: !apple,
          meta: apple,
        ): () =>
            _group(l10n),
        SingleActivator(
          LogicalKeyboardKey.keyG,
          control: !apple,
          meta: apple,
          shift: true,
        ): _dissolve,
      },
      child: Focus(
        focusNode: _focus,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final column = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                header,
                Expanded(child: list),
                const PlatformDivider(height: 1),
                footer,
              ],
            );
            // Too short a panel scrolls as a whole.
            return constraints.maxHeight >= _least
                ? column
                : SingleChildScrollView(
                    child: SizedBox(height: _least, child: column),
                  );
          },
        ),
      ),
    );
  }
}

/// Puts the layers picked in a new group, or the active one in a group of its
/// own.
void groupPicked(BitmapDocument document, SkinStudioLocalizations l10n) {
  final chosen = document.picks.chosen(document);
  final name = _newGroupName(document, l10n);
  if (chosen.length > 1) {
    document.groupLayers(chosen, name);
  } else {
    document.group(name);
  }
}

String _newGroupName(
  BitmapDocument document,
  SkinStudioLocalizations l10n,
) => l10n.skinStudioGroupName(
  document.layers.expand(groupsOf).map((g) => g.id).toSet().length + 1,
);

/// What a layer is called: the name it was given, or else what it holds.
String layerName(SkinStudioLocalizations l10n, BitmapLayer layer) =>
    switch (layer.art) {
      _ when layer.name.isNotEmpty => layer.name,
      _ when layer.windowArt => l10n.skinStudioWindowArtLayer,
      ShapeArt(:final kind) => switch (kind) {
        ShapeKind.rectangle => l10n.skinStudioToolRectangle,
        ShapeKind.roundedRectangle => l10n.skinStudioShapeRounded,
        ShapeKind.ellipse => l10n.skinStudioShapeEllipse,
        ShapeKind.triangle => l10n.skinStudioShapeTriangle,
        ShapeKind.hexagon => l10n.skinStudioShapeHexagon,
      },
      GradientArt() => l10n.skinStudioGradientLayer,
      null => l10n.skinStudioBackgroundLayer,
    };

/// A name being typed in a row. Enter or leaving it keeps it; Escape does not.
class _NameField extends StatefulWidget {
  const _NameField({required this.name, required this.onDone});

  final String name;

  /// Told the name typed, or null when it was given up.
  final ValueChanged<String?> onDone;

  @override
  State<_NameField> createState() => _NameFieldState();
}

class _NameFieldState extends State<_NameField> {
  late final TextEditingController _text = TextEditingController(
    text: widget.name,
  )..selection = TextSelection(baseOffset: 0, extentOffset: widget.name.length);
  bool _done = false;

  void _finish(String? name) {
    if (_done) return;
    _done = true;
    widget.onDone(name?.trim());
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CallbackShortcuts(
    bindings: {
      const SingleActivator(LogicalKeyboardKey.escape): () => _finish(null),
    },
    child: Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onFocusChange: (focused) {
        if (!focused) _finish(_text.text);
      },
      child: PlatformTextField(
        controller: _text,
        autofocus: true,
        decoration: const InputDecoration(isDense: true),
        onSubmitted: _finish,
        onTapOutside: (_) => _finish(_text.text),
      ),
    ),
  );
}

class _LayerButton extends StatelessWidget {
  const _LayerButton({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => PlatformIconButton(
    tooltip: tooltip,
    visualDensity: VisualDensity.compact,
    icon: PlatformGlyph(icon, size: 16),
    onPressed: onPressed,
  );
}

/// A row of the list, set in by how many groups it is inside, with a line
/// down the side of what a group holds.
class _Indented extends StatelessWidget {
  const _Indented({required this.depth, required this.child, super.key});

  final int depth;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    // Deep groups stop moving in, to leave the row its width.
    if (depth == 0) return child;
    return Padding(
      padding: EdgeInsets.only(left: min(depth, 4) * 12.0 - 2),
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            left: BorderSide(
              color: Theme.of(context).colorScheme.primary,
              width: 2,
            ),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.only(left: 2),
          child: child,
        ),
      ),
    );
  }
}

/// Layers being dragged, and the group they are when it is dragged as one.
typedef _Dragged = ({List<int> layers, int? group});

/// Where on a row something dragged would go.
enum _Drop { above, into, below }

/// A row that can be dragged, and dropped on to put what is dragged above it,
/// below it or, on a folder, in it.
class _Row extends StatelessWidget {
  const _Row({
    required this.dragged,
    required this.label,
    required this.child,
    required this.mark,
    required this.onDrag,
    required this.onDragEnd,
    required this.onOver,
    required this.onDropped,
    this.folder = false,
    this.closed = false,
  });

  /// What dragging it takes along; null where it cannot be dragged.
  final _Dragged? dragged;
  final String label;
  final Widget child;
  final _Drop? mark;
  final ValueChanged<DragUpdateDetails> onDrag;
  final VoidCallback onDragEnd;
  final ValueChanged<_Drop?> onOver;
  final void Function(_Dragged, _Drop) onDropped;
  final bool folder;
  final bool closed;

  _Drop _where(BuildContext context, Offset at) {
    final box = context.findRenderObject()! as RenderBox;
    final part = box.globalToLocal(at).dy / box.size.height;
    if (!folder) return part < 0.5 ? _Drop.above : _Drop.below;
    if (part < 0.25) return _Drop.above;
    // Under an open folder's heading is the top of what is in it.
    return closed && part > 0.75 ? _Drop.below : _Drop.into;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DragTarget<_Dragged>(
      onMove: (details) => onOver(_where(context, details.offset)),
      onLeave: (_) => onOver(null),
      onAcceptWithDetails: (details) {
        final drop = _where(context, details.offset);
        onOver(null);
        onDropped(details.data, drop);
      },
      builder: (context, _, _) {
        final line = BorderSide(color: theme.colorScheme.primary, width: 2);
        final row = DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            border: switch (mark) {
              _Drop.above => Border(top: line),
              _Drop.below => Border(bottom: line),
              _Drop.into => Border.fromBorderSide(line),
              null => null,
            },
          ),
          child: child,
        );
        final dragged = this.dragged;
        if (dragged == null) return row;
        return Draggable<_Dragged>(
          data: dragged,
          dragAnchorStrategy: pointerDragAnchorStrategy,
          onDragUpdate: onDrag,
          onDragEnd: (_) => onDragEnd(),
          onDraggableCanceled: (_, _) => onDragEnd(),
          feedback: PlatformMaterial(
            elevation: 4,
            borderRadius: BorderRadius.circular(4),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: Text(label),
            ),
          ),
          childWhenDragging: Opacity(opacity: 0.4, child: row),
          child: row,
        );
      },
    );
  }
}

/// A button along the bottom that layers can be dropped on.
class _DropButton extends StatelessWidget {
  const _DropButton({required this.onDropped, required this.child});

  final ValueChanged<_Dragged> onDropped;
  final Widget child;

  @override
  Widget build(BuildContext context) => DragTarget<_Dragged>(
    onAcceptWithDetails: (details) => onDropped(details.data),
    builder: (context, over, _) =>
        _DropHighlight(on: over.isNotEmpty, child: child),
  );
}

/// The bin, which takes layers, folders and masks.
class _BinTarget extends StatelessWidget {
  const _BinTarget({required this.onDropped, required this.child});

  final ValueChanged<Object> onDropped;
  final Widget child;

  @override
  Widget build(BuildContext context) => DragTarget<Object>(
    onWillAcceptWithDetails: (details) =>
        details.data is _Dragged ||
        details.data is _Carried ||
        details.data is _Effect,
    onAcceptWithDetails: (details) => onDropped(details.data),
    builder: (context, over, _) =>
        _DropHighlight(on: over.isNotEmpty, child: child),
  );
}

class _DropHighlight extends StatelessWidget {
  const _DropHighlight({required this.on, required this.child});

  final bool on;
  final Widget child;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: on
        ? Theme.of(context).colorScheme.primary.withValues(alpha: 0.3)
        : const Color(0x00000000),
    child: child,
  );
}

/// One effect being dragged: that of [kind] on the layer at [styled].
typedef _Effect = ({int styled, EffectKind kind});

/// A line under a styled layer: all its effects, or one of them.
class _EffectRow extends StatelessWidget {
  const _EffectRow({
    required this.dragged,
    required this.name,
    required this.shown,
    required this.tooltip,
    required this.onShow,
    required this.onTap,
  });

  final _Effect? dragged;
  final String name;
  final bool shown;
  final String tooltip;
  final VoidCallback onShow;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final dragged = this.dragged;
    final row = Padding(
      padding: EdgeInsets.only(left: dragged == null ? 36 : 48),
      child: Row(
        children: [
          PlatformIconButton(
            tooltip: tooltip,
            visualDensity: VisualDensity.compact,
            icon: PlatformGlyph(
              shown ? Icons.visibility_outlined : Icons.visibility_off_outlined,
              size: 14,
            ),
            onPressed: onShow,
          ),
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onTap,
              child: Text(
                name,
                overflow: TextOverflow.ellipsis,
                style: AmpedText.rem(0.8, color: context.amped.muted),
              ),
            ),
          ),
        ],
      ),
    );
    if (dragged == null) return row;
    return Draggable<_Effect>(
      data: dragged,
      dragAnchorStrategy: pointerDragAnchorStrategy,
      feedback: const PlatformGlyph(Icons.auto_awesome, size: 18),
      child: row,
    );
  }
}

class _GroupTile extends StatelessWidget {
  const _GroupTile({
    required this.group,
    required this.closed,
    required this.onToggle,
    required this.onShow,
    required this.onPick,
    required this.onMenu,
    required this.mask,
    required this.width,
    required this.height,
    required this.editingMask,
    required this.onPickMask,
    required this.vector,
    required this.editingVector,
    required this.onPickVector,
    required this.index,
    required this.onMaskMenu,
    required this.selected,
    required this.onLink,
    required this.onMaskDropped,
    this.name,
  });

  final bool selected;

  /// A mask's thumbnail right-clicked; [vector] says which mask.
  final void Function(Offset at, {required bool vector}) onMaskMenu;

  /// The group's top layer.
  final int index;
  final VoidCallback onLink;
  final ValueChanged<_Carried> onMaskDropped;
  final LayerMask? mask;
  final int width;
  final int height;
  final bool editingMask;
  final VoidCallback onPickMask;
  final VectorMask? vector;
  final bool editingVector;
  final VoidCallback onPickVector;

  final LayerGroup group;
  final bool closed;
  final VoidCallback onToggle;
  final VoidCallback onShow;
  final VoidCallback onPick;
  final ValueChanged<Offset> onMenu;

  /// The field its name is typed in, while it is renamed.
  final Widget? name;

  @override
  Widget build(BuildContext context) {
    final l10n = SkinStudioLocalizations.of(context);
    return DragTarget<_Carried>(
      onWillAcceptWithDetails: (details) => details.data.group != group.id,
      onAcceptWithDetails: (details) => onMaskDropped(details.data),
      builder: (context, _, _) => GestureDetector(
        onSecondaryTapUp: (details) => onMenu(details.globalPosition),
        child: PlatformMaterial(
          type: MaterialType.transparency,
          child: PlatformListTile(
            dense: true,
            contentPadding: const EdgeInsets.only(left: 8, right: 8),
            selected: selected,
            selectedTileColor: Theme.of(
              context,
            ).colorScheme.primary.withValues(alpha: 0.14),
            leading: PlatformIconButton(
              tooltip: group.visible
                  ? l10n.skinStudioHideGroup
                  : l10n.skinStudioShowGroup,
              icon: PlatformGlyph(
                group.visible
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
                size: 16,
              ),
              onPressed: onShow,
            ),
            title: LayoutBuilder(
              builder: (context, constraints) => Row(
                children: [
                  PlatformIconButton(
                    tooltip: closed
                        ? l10n.skinStudioExpandGroup
                        : l10n.skinStudioCollapseGroup,
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints.tightFor(
                      width: 20,
                      height: 24,
                    ),
                    icon: PlatformGlyph(
                      closed ? Icons.chevron_right : Icons.expand_more,
                      size: 18,
                    ),
                    onPressed: onToggle,
                  ),
                  PlatformGlyph(
                    closed ? Icons.folder : Icons.folder_open,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: max(0, constraints.maxWidth - 74),
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (mask case final mask?) ...[
                            PlatformTooltip(
                              message: mask.linked
                                  ? l10n.skinStudioUnlinkMask
                                  : l10n.skinStudioLinkMask,
                              child: PlatformInkWell(
                                onTap: onLink,
                                child: SizedBox(
                                  width: 14,
                                  height: 24,
                                  child: PlatformGlyph(
                                    mask.linked ? Icons.link : Icons.link_off,
                                    size: 12,
                                  ),
                                ),
                              ),
                            ),
                            _Carry(
                              data: (
                                layer: index,
                                group: group.id,
                                vector: false,
                              ),
                              child: _Thumbnail(
                                label: l10n.skinStudioGroupMask,
                                pixels: mask.pixels,
                                width: width,
                                height: height,
                                picked: editingMask,
                                off: !mask.enabled,
                                onTap: onPickMask,
                                onMenu: (at) => onMaskMenu(at, vector: false),
                              ),
                            ),
                            const SizedBox(width: 8),
                          ],
                          if (vector case final vector?) ...[
                            _Carry(
                              data: (
                                layer: index,
                                group: group.id,
                                vector: true,
                              ),
                              child: _Thumbnail(
                                label: l10n.skinStudioVectorMask,
                                pixels: _drawn(vector, width, height),
                                width: _thumb.$1,
                                height: _thumb.$2,
                                picked: editingVector,
                                off: !vector.enabled,
                                onTap: onPickVector,
                                onMenu: (at) => onMaskMenu(at, vector: true),
                              ),
                            ),
                            const SizedBox(width: 8),
                          ],
                        ],
                      ),
                    ),
                  ),
                  Expanded(child: name ?? Text(group.name)),
                ],
              ),
            ),
            onTap: onPick,
          ),
        ),
      ),
    );
  }
}

class _LayerTile extends StatelessWidget {
  const _LayerTile({
    required this.l10n,
    required this.layer,
    required this.width,
    required this.height,
    required this.selected,
    required this.editingMask,
    required this.onLock,
    required this.onShow,
    required this.onPick,
    required this.onPickPixels,
    required this.onPickMask,
    required this.onPickVector,
    required this.editingVector,
    required this.onLink,
    required this.onMaskMenu,
    required this.onMaskDropped,
    required this.index,
    required this.effectsOpen,
    required this.onToggleEffects,
    this.name,
  });

  /// Whether its effects are listed under it; null where it has none.
  final bool? effectsOpen;
  final VoidCallback onToggleEffects;

  // Passed in, as a dragged row is drawn above where it can be looked up.
  final SkinStudioLocalizations l10n;
  final BitmapLayer layer;
  final int width;
  final int height;
  final bool selected;
  final Widget? name;
  final VoidCallback onLock;
  final bool editingMask;
  final VoidCallback onShow;
  final VoidCallback onPick;
  final VoidCallback onPickMask;
  final VoidCallback onPickVector;
  final bool editingVector;
  final VoidCallback onPickPixels;
  final VoidCallback onLink;
  final void Function(Offset at, {required bool vector}) onMaskMenu;

  /// A mask was dropped on this layer.
  final ValueChanged<_Carried> onMaskDropped;
  final int index;

  @override
  Widget build(BuildContext context) => DragTarget<_Carried>(
    onWillAcceptWithDetails: (details) =>
        details.data.group != null || details.data.layer != index,
    onAcceptWithDetails: (details) => onMaskDropped(details.data),
    builder: (context, _, _) => _LayerRow(tile: this),
  );
}

/// The row of a [_LayerTile].
class _LayerRow extends StatelessWidget {
  const _LayerRow({required this.tile});

  final _LayerTile tile;

  @override
  Widget build(BuildContext context) {
    final _LayerTile(
      :l10n,
      :layer,
      :width,
      :height,
      :selected,
      :name,
      :onLock,
      :editingMask,
      :onShow,
      :onPick,
      :onPickMask,
      :onPickPixels,
      :onPickVector,
      :editingVector,
      :onLink,
      :onMaskMenu,
      :index,
      :effectsOpen,
      :onToggleEffects,
    ) = tile;
    final theme = Theme.of(context);
    return PlatformMaterial(
      type: MaterialType.transparency,
      child: PlatformListTile(
        dense: true,
        contentPadding: const EdgeInsets.only(left: 4, right: 4),
        selected: selected,
        selectedTileColor: theme.colorScheme.primary.withValues(alpha: 0.14),
        leading: PlatformIconButton(
          tooltip: layer.visible
              ? l10n.skinStudioHideLayer
              : l10n.skinStudioShowLayer,
          icon: PlatformGlyph(
            layer.visible
                ? Icons.visibility_outlined
                : Icons.visibility_off_outlined,
            size: 16,
          ),
          onPressed: onShow,
        ),
        title: LayoutBuilder(
          builder: (context, constraints) => Row(
            children: [
              // Where the row is narrow, the thumbnails shrink to leave some
              // of the name.
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: max(0, constraints.maxWidth - 46),
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (layer.clipped)
                        const Padding(
                          padding: EdgeInsets.only(right: 4),
                          child: PlatformGlyph(
                            Icons.subdirectory_arrow_right,
                            size: 14,
                          ),
                        ),
                      _Thumbnail(
                        label: l10n.skinStudioLayerPixels,
                        pixels: layer.pixels,
                        width: width,
                        height: height,
                        picked: selected && !editingMask && !editingVector,
                        onTap: onPickPixels,
                      ),
                      if (layer.mask case final mask?) ...[
                        PlatformTooltip(
                          message: mask.linked
                              ? l10n.skinStudioUnlinkMask
                              : l10n.skinStudioLinkMask,
                          child: PlatformInkWell(
                            onTap: onLink,
                            child: SizedBox(
                              width: 14,
                              height: 24,
                              child: PlatformGlyph(
                                mask.linked ? Icons.link : Icons.link_off,
                                size: 12,
                              ),
                            ),
                          ),
                        ),
                        _Carry(
                          data: (layer: index, group: null, vector: false),
                          child: _Thumbnail(
                            label: l10n.skinStudioLayerMask,
                            pixels: mask.pixels,
                            width: width,
                            height: height,
                            picked: editingMask,
                            off: !mask.enabled,
                            onTap: onPickMask,
                            onMenu: (at) => onMaskMenu(at, vector: false),
                          ),
                        ),
                      ],
                      if (layer.vector case final vector?) ...[
                        const SizedBox(width: 2),
                        _Carry(
                          data: (layer: index, group: null, vector: true),
                          child: _Thumbnail(
                            label: l10n.skinStudioVectorMask,
                            pixels: _drawn(vector, width, height),
                            width: _thumb.$1,
                            height: _thumb.$2,
                            picked: editingVector,
                            off: !vector.enabled,
                            onTap: onPickVector,
                            onMenu: (at) => onMaskMenu(at, vector: true),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                child:
                    name ??
                    PlatformTooltip(
                      message: layerName(l10n, layer),
                      child: Text(
                        layerName(l10n, layer),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
              ),
            ],
          ),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (effectsOpen != null)
              PlatformIconButton(
                tooltip: effectsOpen
                    ? l10n.skinStudioCollapseEffects
                    : l10n.skinStudioExpandEffects,
                visualDensity: VisualDensity.compact,
                icon: PlatformGlyph(
                  effectsOpen ? Icons.expand_more : Icons.auto_awesome,
                  size: 14,
                ),
                onPressed: onToggleEffects,
              ),
            PlatformIconButton(
              tooltip: layer.locked
                  ? l10n.skinStudioUnlockLayer
                  : l10n.skinStudioLockLayer,
              visualDensity: VisualDensity.compact,
              icon: PlatformGlyph(
                layer.locked ? Icons.lock : Icons.lock_open_outlined,
                size: 14,
              ),
              onPressed: onLock,
            ),
          ],
        ),
        onTap: onPick,
      ),
    );
  }
}

const (int, int) _thumb = (28, 24);

// A vector mask as a thumbnail's pixels, filled at the thumbnail's size.
Uint32List _drawn(VectorMask mask, int width, int height) {
  final (across, down) = _thumb;
  if (mask.blank) {
    return Uint32List(across * down)
      ..fillRange(0, across * down, mask.hides ? 0xFF000000 : 0xFFFFFFFF);
  }
  final covered = mask.path
      .mapped((p) => Offset(p.dx * across / width, p.dy * down / height))
      .coverage(across, down);
  return Uint32List.fromList([
    for (final gray in covered) 0xFF000000 | gray * 0x010101,
  ]);
}

/// A mask being dragged: the layer's at [layer], or the group's.
typedef _Carried = ({int layer, int? group, bool vector});

/// A mask's thumbnail that can be dragged to another layer or group.
class _Carry extends StatelessWidget {
  const _Carry({required this.data, required this.child});

  final _Carried data;
  final Widget child;

  @override
  Widget build(BuildContext context) => Draggable<_Carried>(
    data: data,
    dragAnchorStrategy: pointerDragAnchorStrategy,
    feedback: const PlatformGlyph(Icons.filter_b_and_w, size: 18),
    child: child,
  );
}

/// A layer's pixels or a mask, small, outlined while drawn on and crossed out
/// while off.
class _Thumbnail extends StatelessWidget {
  const _Thumbnail({
    required this.label,
    required this.pixels,
    required this.width,
    required this.height,
    required this.picked,
    required this.onTap,
    this.off = false,
    this.onMenu,
  });

  /// Opens what can be done with it, where it was right-clicked.
  final ValueChanged<Offset>? onMenu;

  final String label;
  final Uint32List pixels;
  final int width;
  final int height;
  final bool picked;
  final bool off;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      button: true,
      selected: picked,
      label: label,
      child: GestureDetector(
        onSecondaryTapUp: onMenu == null
            ? null
            : (details) => onMenu!(details.globalPosition),
        child: PlatformInkWell(
          onTap: onTap,
          child: Container(
            width: 28,
            height: 24,
            padding: const EdgeInsets.all(1),
            decoration: BoxDecoration(
              border: Border.all(
                color: picked ? theme.colorScheme.primary : theme.dividerColor,
                width: picked ? 2 : 1,
              ),
            ),
            child: CustomPaint(
              painter: _MaskPainter(pixels, width, height),
              foregroundPainter: off ? _CrossPainter() : null,
            ),
          ),
        ),
      ),
    );
  }
}

class _CrossPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final red = Paint()
      ..color = const Color(0xFFFF0000)
      ..strokeWidth = 2;
    canvas
      ..drawLine(Offset.zero, size.bottomRight(Offset.zero), red)
      ..drawLine(size.topRight(Offset.zero), size.bottomLeft(Offset.zero), red);
  }

  @override
  bool shouldRepaint(_CrossPainter old) => false;
}

/// A mask in small: white where the layer shows, black where it is hidden.
class _MaskPainter extends CustomPainter {
  const _MaskPainter(this.mask, this.width, this.height);

  final Uint32List mask;
  final int width;
  final int height;

  @override
  void paint(Canvas canvas, Size size) {
    // One sample for about every pixel of the thumbnail.
    final across = min(width, size.width.ceil());
    final down = min(height, size.height.ceil());
    final paint = Paint()..isAntiAlias = false;
    for (var y = 0; y < down; y++) {
      for (var x = 0; x < across; x++) {
        final at = (y * height ~/ down) * width + x * width ~/ across;
        paint.color = Color(mask[at]);
        canvas.drawRect(
          Rect.fromLTWH(
            x * size.width / across,
            y * size.height / down,
            size.width / across,
            size.height / down,
          ),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_MaskPainter old) => true;
}

/// How opaque the layer or group is, slid or typed. A drag is set when the
/// slider is let go, so that it is one step to undo.
class _Opacity extends StatefulWidget {
  const _Opacity({required this.value, required this.onChanged, super.key});

  final double value;
  final ValueChanged<double> onChanged;

  @override
  State<_Opacity> createState() => _OpacityState();
}

class _OpacityState extends State<_Opacity> {
  late double _value = widget.value;
  late final _text = TextEditingController(text: _percent(widget.value));
  final _focus = FocusNode();

  static String _percent(double value) => "${(value * 100).round()}";

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (!_focus.hasFocus) _typed();
    });
  }

  void _typed() {
    final typed = int.tryParse(_text.text);
    if (typed == null) {
      _text.text = _percent(_value);
      return;
    }
    if (_text.text == _percent(widget.value)) return;
    final value = typed.clamp(0, 100) / 100;
    setState(() => _value = value);
    _text.text = _percent(value);
    widget.onChanged(value);
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = SkinStudioLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      child: Row(
        children: [
          Text(l10n.skinStudioOpacityLabel),
          const SizedBox(width: 4),
          Expanded(
            child: StudioSlider(
              // In steps of five percent; other numbers are typed.
              value: (_value * 20).round(),
              min: 0,
              max: 20,
              semanticLabel: l10n.skinStudioOpacity((_value * 100).round()),
              onChanged: (v) => setState(() {
                _value = v / 20;
                _text.text = _percent(_value);
              }),
              onChangeEnd: (v) => widget.onChanged(v / 20),
            ),
          ),
          const SizedBox(width: 4),
          SizedBox(
            width: 56,
            child: PlatformTextField(
              key: const ValueKey("layer opacity"),
              controller: _text,
              focusNode: _focus,
              style: AmpedText.rem(0.8, color: context.amped.text),
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(3),
              ],
              onSubmitted: (_) => _typed(),
              decoration: const InputDecoration(
                isDense: true,
                suffixText: "%",
                contentPadding: EdgeInsets.symmetric(
                  horizontal: 6,
                  vertical: 6,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

String _blendName(SkinStudioLocalizations l10n, LayerBlend blend) =>
    switch (blend) {
      LayerBlend.normal => l10n.skinStudioBlendNormal,
      LayerBlend.multiply => l10n.skinStudioBlendMultiply,
      LayerBlend.screen => l10n.skinStudioBlendScreen,
      LayerBlend.overlay => l10n.skinStudioBlendOverlay,
      LayerBlend.darken => l10n.skinStudioBlendDarken,
      LayerBlend.lighten => l10n.skinStudioBlendLighten,
    };
