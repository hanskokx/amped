import "package:amped_studio_ui/amped_studio_ui.dart" hide StudioPanel;
import "package:material_ui/material_ui.dart";

import "../generated/skin_studio_localizations.dart";
import "bitmap_document.dart";
import "layer_art.dart";

/// The layers of a picture, the top one first, to draw on one, hide, order,
/// add and remove them.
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

  @override
  Widget build(BuildContext context) {
    final l10n = SkinStudioLocalizations.of(context);
    final layers = document.layers;
    final active = document.active;
    final layer = layers[active];
    final group = layer.group;
    // One list, so that a short panel scrolls. The top layer is listed first
    // and can be dragged to another place; a group's heading is above its
    // layers.
    final count = layers.length;
    final rows = <(int, LayerGroup?)>[];
    for (var i = count - 1; i >= 0; i--) {
      final own = layers[i].group;
      if (own != null &&
          (i == count - 1 || layers[i + 1].group?.id != own.id)) {
        rows.add((i, own));
      }
      if (own == null || !_closed.contains(own.id)) rows.add((i, null));
    }
    // Where a layer dragged to the row goes.
    int target(int row) => rows[row.clamp(0, rows.length - 1)].$1;
    void change(VoidCallback run) => widget.onChange(run);
    return ReorderableListView.builder(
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
                onPressed: count > 1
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
                tooltip: group == null
                    ? l10n.skinStudioGroupLayer
                    : l10n.skinStudioUngroupLayer,
                icon: group == null
                    ? Icons.create_new_folder_outlined
                    : Icons.folder_off_outlined,
                onPressed: () => change(
                  group == null
                      ? () => document.group(
                          l10n.skinStudioGroupName(
                            layers
                                    .map((l) => l.group?.id)
                                    .nonNulls
                                    .toSet()
                                    .length +
                                1,
                          ),
                        )
                      : document.ungroup,
                ),
              ),
              _LayerButton(
                tooltip: layer.mask == null
                    ? l10n.skinStudioAddMask
                    : l10n.skinStudioRemoveMask,
                icon: layer.mask == null
                    ? Icons.filter_b_and_w_outlined
                    : Icons.layers_clear_outlined,
                onPressed: () => change(
                  layer.mask == null ? document.addMask : document.removeMask,
                ),
              ),
              if (layer.mask != null)
                _LayerButton(
                  tooltip: l10n.skinStudioApplyMask,
                  icon: Icons.done_all,
                  onPressed: () => change(document.applyMask),
                ),
            ],
          ),
          _Opacity(
            key: ValueKey((active, layer.opacity)),
            value: layer.opacity,
            label: l10n.skinStudioOpacity,
            onChanged: (value) => change(() => document.setOpacity(value)),
          ),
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
        final (i, heading) = rows[row];
        if (heading != null) {
          return _GroupTile(
            key: ValueKey("layer group ${heading.id}"),
            group: heading,
            closed: _closed.contains(heading.id),
            onToggle: () => setState(() {
              if (!_closed.remove(heading.id)) _closed.add(heading.id);
            }),
            onShow: () => change(
              () => document.showGroup(heading.id, visible: !heading.visible),
            ),
            // Picking a group picks its top layer.
            onPick: () => change(() => document.active = i),
          );
        }
        final shown = layers[i];
        return ReorderableDragStartListener(
          key: ObjectKey(shown.pixels),
          index: row,
          child: _LayerTile(
            l10n: l10n,
            layer: shown,
            selected: i == active,
            editingMask: i == active && document.editingMask,
            onShow: () => change(
              () => document.showLayer(i, visible: !shown.visible),
            ),
            // Picking a layer changes no pixel.
            onPick: () => change(() {
              document
                ..active = i
                ..editingMask = false;
            }),
            onPickMask: () => change(() {
              document
                ..active = i
                ..editingMask = true;
            }),
          ),
        );
      },
    );
  }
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
  Widget build(BuildContext context) => IconButton(
    tooltip: tooltip,
    visualDensity: VisualDensity.compact,
    icon: Icon(icon, size: 16),
    onPressed: onPressed,
  );
}

class _GroupTile extends StatelessWidget {
  const _GroupTile({
    required this.group,
    required this.closed,
    required this.onToggle,
    required this.onShow,
    required this.onPick,
    super.key,
  });

  final LayerGroup group;
  final bool closed;
  final VoidCallback onToggle;
  final VoidCallback onShow;
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    final l10n = SkinStudioLocalizations.of(context);
    return Material(
      type: MaterialType.transparency,
      child: ListTile(
        dense: true,
        leading: IconButton(
          tooltip: group.visible
              ? l10n.skinStudioHideGroup
              : l10n.skinStudioShowGroup,
          icon: Icon(
            group.visible
                ? Icons.visibility_outlined
                : Icons.visibility_off_outlined,
            size: 16,
          ),
          onPressed: onShow,
        ),
        title: Text(group.name),
        trailing: IconButton(
          tooltip: closed
              ? l10n.skinStudioExpandGroup
              : l10n.skinStudioCollapseGroup,
          icon: Icon(
            closed ? Icons.chevron_right : Icons.expand_more,
            size: 18,
          ),
          onPressed: onToggle,
        ),
        onTap: onPick,
      ),
    );
  }
}

class _LayerTile extends StatelessWidget {
  const _LayerTile({
    required this.l10n,
    required this.layer,
    required this.selected,
    required this.editingMask,
    required this.onShow,
    required this.onPick,
    required this.onPickMask,
  });

  // Passed in, as a dragged row is drawn above where it can be looked up.
  final SkinStudioLocalizations l10n;
  final BitmapLayer layer;
  final bool selected;
  final bool editingMask;
  final VoidCallback onShow;
  final VoidCallback onPick;
  final VoidCallback onPickMask;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      type: MaterialType.transparency,
      child: ListTile(
        dense: true,
        contentPadding: EdgeInsets.only(
          left: layer.group == null ? 16 : 32,
          right: 16,
        ),
        selected: selected,
        selectedTileColor: theme.colorScheme.primary.withValues(alpha: 0.14),
        leading: IconButton(
          tooltip: layer.visible
              ? l10n.skinStudioHideLayer
              : l10n.skinStudioShowLayer,
          icon: Icon(
            layer.visible
                ? Icons.visibility_outlined
                : Icons.visibility_off_outlined,
            size: 16,
          ),
          onPressed: onShow,
        ),
        title: Text(switch (layer.art) {
          _ when layer.name.isNotEmpty => layer.name,
          ShapeArt() => l10n.skinStudioShapeLayer,
          GradientArt() => l10n.skinStudioGradientLayer,
          null => l10n.skinStudioBackgroundLayer,
        }),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (layer.mask != null)
              IconButton(
                tooltip: l10n.skinStudioEditMask,
                isSelected: editingMask,
                visualDensity: VisualDensity.compact,
                icon: Icon(
                  editingMask ? Icons.contrast : Icons.filter_b_and_w_outlined,
                  size: 16,
                ),
                onPressed: onPickMask,
              ),
            const Icon(Icons.drag_indicator, size: 16),
          ],
        ),
        onTap: onPick,
      ),
    );
  }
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
