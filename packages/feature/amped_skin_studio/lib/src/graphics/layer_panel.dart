import "package:amped_studio_ui/amped_studio_ui.dart" hide StudioPanel;
import "package:material_ui/material_ui.dart";

import "../generated/skin_studio_localizations.dart";
import "bitmap_document.dart";

/// The layers of a picture, the top one first, to draw on one, hide, order,
/// add and remove them.
class LayerPanel extends StatelessWidget {
  const LayerPanel({
    required this.document,
    required this.onChange,
    super.key,
  });

  final BitmapDocument document;

  /// Runs a change to the layers, for it to be shown and written.
  final ValueChanged<VoidCallback> onChange;

  @override
  Widget build(BuildContext context) {
    final l10n = SkinStudioLocalizations.of(context);
    final theme = Theme.of(context);
    final layers = document.layers;
    final active = document.active;
    // One list, so that a short panel scrolls. The top layer is listed first
    // and can be dragged to another place.
    final count = layers.length;
    return ReorderableListView.builder(
      buildDefaultDragHandles: false,
      header: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            children: [
              IconButton(
                tooltip: l10n.skinStudioAddLayer,
                icon: const Icon(Icons.add, size: 16),
                onPressed: () => onChange(
                  () => document.addLayer(
                    l10n.skinStudioLayerName(count + 1),
                  ),
                ),
              ),
              IconButton(
                tooltip: l10n.skinStudioRemoveLayer,
                icon: const Icon(Icons.delete_outline, size: 16),
                onPressed: count > 1
                    ? () => onChange(document.removeLayer)
                    : null,
              ),
              IconButton(
                tooltip: l10n.skinStudioLayerUp,
                icon: const Icon(Icons.arrow_upward, size: 16),
                onPressed: active < count - 1
                    ? () => onChange(() => document.moveLayer(1))
                    : null,
              ),
              IconButton(
                tooltip: l10n.skinStudioLayerDown,
                icon: const Icon(Icons.arrow_downward, size: 16),
                onPressed: active > 0
                    ? () => onChange(() => document.moveLayer(-1))
                    : null,
              ),
            ],
          ),
          _Opacity(
            key: ValueKey((active, layers[active].opacity)),
            value: layers[active].opacity,
            onChanged: (value) => onChange(() => document.setOpacity(value)),
          ),
        ],
      ),
      itemCount: count,
      onReorderItem: (from, to) => onChange(
        () => document.moveLayerTo(count - 1 - from, count - 1 - to),
      ),
      itemBuilder: (context, row) {
        final i = count - 1 - row;
        final layer = layers[i];
        return ReorderableDragStartListener(
          key: ObjectKey(layer.pixels),
          index: row,
          child: Material(
            type: MaterialType.transparency,
            child: ListTile(
              dense: true,
              selected: i == active,
              selectedTileColor: theme.colorScheme.primary.withValues(
                alpha: 0.14,
              ),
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
                onPressed: () => onChange(
                  () => document.showLayer(i, visible: !layer.visible),
                ),
              ),
              title: Text(
                layer.name.isEmpty
                    ? l10n.skinStudioBackgroundLayer
                    : layer.name,
              ),
              trailing: const Icon(Icons.drag_indicator, size: 16),
              // Picking a layer changes no pixel.
              onTap: () => onChange(() => document.active = i),
            ),
          ),
        );
      },
    );
  }
}

/// The active layer's opacity, set when the slider is let go, so a drag is one
/// step to undo.
class _Opacity extends StatefulWidget {
  const _Opacity({required this.value, required this.onChanged, super.key});

  final double value;
  final ValueChanged<double> onChanged;

  @override
  State<_Opacity> createState() => _OpacityState();
}

class _OpacityState extends State<_Opacity> {
  late double _value = widget.value;

  @override
  Widget build(BuildContext context) {
    final label = SkinStudioLocalizations.of(
      context,
    ).skinStudioOpacity((_value * 100).round());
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
