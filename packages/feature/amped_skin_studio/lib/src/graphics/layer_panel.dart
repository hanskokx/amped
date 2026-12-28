import "dart:async";
import "dart:math";
import "dart:typed_data";

import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_shared_ui/design.dart" hide StudioPanel;
import "package:flutter/gestures.dart";
import "package:flutter/services.dart";
import "package:material_ui/material_ui.dart";

import "../generated/skin_studio_localizations.dart";
import "bitmap_document.dart";
import "layer_art.dart";
import "layer_picks.dart";
import "paint_state.dart";
import "selection.dart";

/// The layers of a picture, the top one first, to draw on one, hide, order,
/// name, lock, group, add and remove them. Ctrl or Cmd and Shift pick several;
/// Ctrl or Cmd+G groups them, and with Shift takes a group apart.
class LayerPanel extends StatefulWidget {
  const LayerPanel({
    required this.document,
    required this.onChange,
    super.key,
  });

  final BitmapDocument document;

  /// Runs a change to the layers, for it to be shown and written.
  final ValueChanged<VoidCallback> onChange;

  @override
  State<LayerPanel> createState() => _LayerPanelState();
}

class _LayerPanelState extends State<LayerPanel> {
  // The groups whose layers are not listed.
  final Set<int> _closed = {};

  BitmapDocument get document => widget.document;

  LayerPicks get _picks => document.picks;
  Set<Uint32List> get _picked => _picks.picked;
  Object? get _renaming => _picks.renaming;
  // What was clicked a moment ago, so a second click renames it.
  Object? _clicked;
  Timer? _clickedFor;
  final FocusNode _focus = FocusNode();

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

  void _group(SkinStudioLocalizations l10n) =>
      widget.onChange(() => groupPicked(document, l10n));

  void _duplicate(SkinStudioLocalizations l10n) {
    final layer = document.layers[document.active];
    widget.onChange(
      () => document.duplicateLayer(
        l10n.skinStudioLayerCopy(layerName(l10n, layer)),
      ),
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
    if (!_picked.contains(layer.pixels)) {
      setState(_picked.clear);
      widget.onChange(() => document.active = i);
    }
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
        if (layer.mask == null)
          entry(#mask, l10n.skinStudioAddMask, enabled: !layer.locked)
        else
          entry(#unmask, l10n.skinStudioRemoveMask, enabled: !layer.locked),
        entry(
          #remove,
          l10n.skinStudioRemoveLayer,
          enabled: !layer.locked && document.layers.length > 1,
        ),
      ],
    );
    if (!mounted || chosen == null) return;
    switch (chosen) {
      case #rename:
        _rename(layer.pixels);
      case #lock:
        widget.onChange(
          () => document.lockLayer(i, locked: !layer.locked),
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
      case #mask:
        widget.onChange(document.addMask);
      case #unmask:
        widget.onChange(document.removeMask);
      case #remove:
        widget.onChange(document.removeLayer);
    }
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
    final rows = <(int, LayerGroup?, int)>[];
    for (var i = count - 1; i >= 0; i--) {
      final own = groupsOf(layers[i]);
      final above = i == count - 1
          ? const <LayerGroup>[]
          : groupsOf(layers[i + 1]);
      var folded = false;
      for (final (depth, g) in own.indexed) {
        if (folded) break;
        if (depth >= sharedGroups(own, above)) rows.add((i, g, depth));
        folded = _closed.contains(g.id);
      }
      if (!folded) rows.add((i, null, own.length));
    }
    // Where a layer dragged to the row goes.
    int target(int row) => rows[row.clamp(0, rows.length - 1)].$1;
    void change(VoidCallback run) => widget.onChange(run);
    final apple = switch (Theme.of(context).platform) {
      TargetPlatform.macOS || TargetPlatform.iOS => true,
      _ => false,
    };
    final list = PlatformReorderableListView.builder(
      buildDefaultDragHandles: false,
      header: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            children: [
              _LayerButton(
                tooltip: l10n.skinStudioAddLayer,
                icon: Icons.add,
                onPressed: () => change(
                  () => document.addLayer(
                    l10n.skinStudioLayerName(count + 1),
                  ),
                ),
              ),
              _LayerButton(
                tooltip: l10n.skinStudioRemoveLayer,
                icon: Icons.delete_outline,
                onPressed: count > 1 && !layer.locked
                    ? () => change(document.removeLayer)
                    : null,
              ),
              _LayerButton(
                tooltip: l10n.skinStudioLayerUp,
                icon: Icons.arrow_upward,
                onPressed: active < count - 1
                    ? () => change(() => document.moveLayer(1))
                    : null,
              ),
              _LayerButton(
                tooltip: l10n.skinStudioLayerDown,
                icon: Icons.arrow_downward,
                onPressed: active > 0
                    ? () => change(() => document.moveLayer(-1))
                    : null,
              ),
              _LayerButton(
                tooltip: group == null || _picked.length > 1
                    ? l10n.skinStudioGroupLayer
                    : l10n.skinStudioUngroupLayer,
                icon: group == null || _picked.length > 1
                    ? Icons.create_new_folder_outlined
                    : Icons.folder_off_outlined,
                onPressed: group == null || _picked.length > 1
                    ? () => _group(l10n)
                    : () => change(document.ungroup),
              ),
              _LayerButton(
                tooltip: layer.mask == null
                    ? l10n.skinStudioAddMask
                    : l10n.skinStudioRemoveMask,
                icon: layer.mask == null
                    ? Icons.filter_b_and_w_outlined
                    : Icons.layers_clear_outlined,
                onPressed: () {
                  // What is selected shows, or everything; with Alt, is
                  // hidden.
                  final hide = HardwareKeyboard.instance.isAltPressed;
                  change(
                    layer.mask == null
                        ? () => document.addMask(
                            from: _picks.selection,
                            hide: hide,
                          )
                        : document.removeMask,
                  );
                },
              ),
              if (layer.mask != null)
                _LayerButton(
                  tooltip: l10n.skinStudioApplyMask,
                  icon: Icons.done_all,
                  onPressed: () => change(document.applyMask),
                ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              children: [
                Text("${l10n.skinStudioBlend}: "),
                Expanded(
                  child: StudioDropdown<LayerBlend>(
                    label: _blendName(l10n, layer.blend),
                    semanticLabel: l10n.skinStudioBlend,
                    enabled: !layer.locked,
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
                    onSelected: (blend) =>
                        change(() => document.setBlend(blend)),
                  ),
                ),
              ],
            ),
          ),
          _Opacity(
            key: ValueKey((active, layer.opacity)),
            value: layer.opacity,
            label: l10n.skinStudioOpacity,
            onChanged: (value) => change(() => document.setOpacity(value)),
          ),
          if (document.maskOf(document.editingGroupMask) case final mask?
              when document.editingMask) ...[
            _Opacity(
              key: ValueKey(("density", mask.density)),
              value: mask.density,
              label: l10n.skinStudioMaskDensity,
              onChanged: (value) => change(
                () => document.setMask(
                  density: value,
                  group: document.editingGroupMask,
                ),
              ),
            ),
            _Stepper(
              label: l10n.skinStudioMaskFeather(mask.feather.round()),
              less: l10n.skinStudioLessFeather,
              more: l10n.skinStudioMoreFeather,
              onLess: mask.feather > 0
                  ? () => change(
                      () => document.setMask(
                        feather: mask.feather - 1,
                        group: document.editingGroupMask,
                      ),
                    )
                  : null,
              onMore: () => change(
                () => document.setMask(
                  feather: mask.feather + 1,
                  group: document.editingGroupMask,
                ),
              ),
            ),
          ],
          if (document.editingVector)
            if (document.vectorOf(document.editingGroupVector)
                case final vector?) ...[
              _Opacity(
                key: ValueKey(("vector", vector.density)),
                value: vector.density,
                label: l10n.skinStudioMaskDensity,
                onChanged: (value) => change(
                  () => document.setVectorMask(
                    density: value,
                    group: document.editingGroupVector,
                  ),
                ),
              ),
              _Stepper(
                label: l10n.skinStudioMaskFeather(vector.feather.round()),
                less: l10n.skinStudioLessFeather,
                more: l10n.skinStudioMoreFeather,
                onLess: vector.feather > 0
                    ? () => change(
                        () => document.setVectorMask(
                          feather: vector.feather - 1,
                          group: document.editingGroupVector,
                        ),
                      )
                    : null,
                onMore: () => change(
                  () => document.setVectorMask(
                    feather: vector.feather + 1,
                    group: document.editingGroupVector,
                  ),
                ),
              ),
            ],
          if (group != null)
            _Opacity(
              key: ValueKey(("group", group.id, group.opacity)),
              value: group.opacity,
              label: l10n.skinStudioGroupOpacity,
              onChanged: (value) =>
                  change(() => document.setGroupOpacity(group.id, value)),
            ),
        ],
      ),
      itemCount: rows.length,
      onReorderItem: (from, to) {
        if (rows[from].$2 != null) return;
        change(() => document.moveLayerTo(rows[from].$1, target(to)));
      },
      itemBuilder: (context, row) {
        final (i, heading, depth) = rows[row];
        if (heading != null) {
          return _Indented(
            key: ValueKey("layer group ${heading.id}"),
            depth: depth,
            child: _GroupTile(
              index: i,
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
                () => document.showGroup(heading.id, visible: !heading.visible),
              ),
              // Picking a group picks its top layer.
              onPick: () {
                _focus.requestFocus();
                _picks.group = heading.id;
                change(() => document.active = i);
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
                          change(() => document.renameGroup(heading.id, name));
                        }
                      },
                    )
                  : null,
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
            selected: i == active || _picked.contains(shown.pixels),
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
        // A name being typed is not dragged.
        return _Indented(
          key: ObjectKey(shown.pixels),
          depth: depth,
          child: renaming
              ? tile
              : ReorderableDragStartListener(
                  index: row,
                  enabled: !shown.locked,
                  child: tile,
                ),
        );
      },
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
      child: Focus(focusNode: _focus, child: list),
    );
  }
}

/// Puts the layers picked in a new group, or the active one in the group of
/// the one below it.
void groupPicked(BitmapDocument document, SkinStudioLocalizations l10n) {
  final chosen = document.picks.chosen(document);
  final name = l10n.skinStudioGroupName(
    document.layers.expand(groupsOf).map((g) => g.id).toSet().length + 1,
  );
  if (chosen.length > 1) {
    document.groupLayers(chosen, name);
  } else {
    document.group(name);
  }
}

/// What a layer is called: the name it was given, or else what it holds.
String layerName(SkinStudioLocalizations l10n, BitmapLayer layer) =>
    switch (layer.art) {
      _ when layer.name.isNotEmpty => layer.name,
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

/// A row of the list, set in by how many groups it is inside.
class _Indented extends StatelessWidget {
  const _Indented({required this.depth, required this.child, super.key});

  final int depth;
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    // Deep groups stop moving in, to leave the row its width.
    padding: EdgeInsets.only(left: min(depth, 4) * 12.0),
    child: child,
  );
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
    required this.onLink,
    required this.onMaskDropped,
    this.name,
  });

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
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: max(0, constraints.maxWidth - 28),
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
            trailing: PlatformIconButton(
              tooltip: closed
                  ? l10n.skinStudioExpandGroup
                  : l10n.skinStudioCollapseGroup,
              icon: PlatformGlyph(
                closed ? Icons.chevron_right : Icons.expand_more,
                size: 18,
              ),
              onPressed: onToggle,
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
    required this.onMaskDropped,
    required this.index,
    this.name,
  });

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
      :index,
    ) = tile;
    final theme = Theme.of(context);
    return PlatformMaterial(
      type: MaterialType.transparency,
      child: PlatformListTile(
        dense: true,
        contentPadding: const EdgeInsets.only(left: 8, right: 8),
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
                  maxWidth: max(0, constraints.maxWidth - 28),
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
                    Text(
                      layerName(l10n, layer),
                      overflow: TextOverflow.ellipsis,
                    ),
              ),
            ],
          ),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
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
            if (layer.mask == null)
              const PlatformGlyph(Icons.drag_indicator, size: 16),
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
  });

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

/// A number with a button to either side of it.
class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.label,
    required this.less,
    required this.more,
    required this.onLess,
    required this.onMore,
  });

  final String label;
  final String less;
  final String more;
  final VoidCallback? onLess;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 12),
    child: Row(
      children: [
        Expanded(child: Text(label)),
        _LayerButton(tooltip: less, icon: Icons.remove, onPressed: onLess),
        _LayerButton(tooltip: more, icon: Icons.add, onPressed: onMore),
      ],
    ),
  );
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

/// The active layer's opacity, set when the slider is let go, so a drag is one
/// step to undo.
class _Opacity extends StatefulWidget {
  const _Opacity({
    required this.value,
    required this.label,
    required this.onChanged,
    super.key,
  });

  final double value;
  final String Function(int percent) label;
  final ValueChanged<double> onChanged;

  @override
  State<_Opacity> createState() => _OpacityState();
}

class _OpacityState extends State<_Opacity> {
  late double _value = widget.value;

  @override
  Widget build(BuildContext context) {
    final label = widget.label((_value * 100).round());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(label),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: StudioSlider(
            // In steps of five percent.
            value: (_value * 20).round(),
            min: 0,
            max: 20,
            semanticLabel: label,
            onChanged: (v) => setState(() => _value = v / 20),
            onChangeEnd: (v) => widget.onChanged(v / 20),
          ),
        ),
      ],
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
