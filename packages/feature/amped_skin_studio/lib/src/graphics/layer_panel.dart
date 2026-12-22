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
    return SizedBox(
      width: 200,
      child: Column(
        children: [
          Wrap(
            children: [
              IconButton(
                tooltip: l10n.skinStudioAddLayer,
                icon: const Icon(Icons.add, size: 16),
                onPressed: () => onChange(
                  () => document.addLayer(
                    l10n.skinStudioLayerName(layers.length + 1),
                  ),
                ),
              ),
              IconButton(
                tooltip: l10n.skinStudioRemoveLayer,
                icon: const Icon(Icons.delete_outline, size: 16),
                onPressed: layers.length > 1
                    ? () => onChange(document.removeLayer)
                    : null,
              ),
              IconButton(
                tooltip: l10n.skinStudioLayerUp,
                icon: const Icon(Icons.arrow_upward, size: 16),
                onPressed: active < layers.length - 1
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
          Expanded(
            child: ListView(
              children: [
                for (var i = layers.length - 1; i >= 0; i--)
                  ListTile(
                    dense: true,
                    selected: i == active,
                    selectedTileColor: theme.colorScheme.primary.withValues(
                      alpha: 0.14,
                    ),
                    leading: Checkbox(
                      value: layers[i].visible,
                      semanticLabel: l10n.skinStudioLayerShown,
                      onChanged: (visible) => onChange(
                        () => document.showLayer(
                          i,
                          visible: visible ?? true,
                        ),
                      ),
                    ),
                    title: Text(
                      layers[i].name.isEmpty
                          ? l10n.skinStudioBackgroundLayer
                          : layers[i].name,
                    ),
                    // Picking a layer changes no pixel.
                    onTap: () => onChange(() => document.active = i),
                  ),
              ],
            ),
          ),
        ],
      ),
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
    return Slider(
      value: _value,
      semanticFormatterCallback: (v) =>
          SkinStudioLocalizations.of(context).skinStudioOpacity(
            (v * 100).round(),
          ),
      label: SkinStudioLocalizations.of(
        context,
      ).skinStudioOpacity((_value * 100).round()),
      divisions: 20,
      onChanged: (v) => setState(() => _value = v),
      onChangeEnd: widget.onChanged,
    );
  }
}
