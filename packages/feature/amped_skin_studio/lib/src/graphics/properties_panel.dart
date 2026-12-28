import "dart:math";

import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_theme/amped_theme.dart";
import "package:flutter/services.dart";
import "package:material_ui/material_ui.dart";

import "../generated/skin_studio_localizations.dart";
import "bitmap_document.dart";
import "layer_art.dart";
import "paint_state.dart";

/// The numbers and colors of the shape or gradient on the active layer, each
/// to be read and typed over.
class PropertiesPanel extends StatelessWidget {
  const PropertiesPanel({
    required this.document,
    required this.onChange,
    super.key,
  });

  final BitmapDocument document;

  /// Runs a change to [document] and has it written.
  final void Function(VoidCallback change) onChange;

  void _set(LayerArt art) => onChange(() {
    document
      ..beginArtStep()
      ..setArt(art);
  });

  @override
  Widget build(BuildContext context) {
    final l10n = SkinStudioLocalizations.of(context);
    final locked = document.locked;
    final List<Widget> fields;
    final group = document.editingMask
        ? document.editingGroupMask
        : document.editingGroupVector;
    final mask = document.editingMask ? document.maskOf(group) : null;
    final vector = document.editingVector ? document.vectorOf(group) : null;
    if (mask != null || vector != null) {
      // As Photoshop has them: how dense the mask is and how soft its edge.
      void set({double? density, double? feather}) => onChange(
        () => mask != null
            ? document.setMask(
                density: density,
                feather: feather,
                group: group,
              )
            : document.setVectorMask(
                density: density,
                feather: feather,
                group: group,
              ),
      );
      fields = [
        _NumberField(
          label: l10n.skinStudioMaskDensityLabel,
          value: (mask?.density ?? vector!.density) * 100,
          enabled: true,
          onSubmit: (v) => set(density: v.clamp(0, 100) / 100),
        ),
        _NumberField(
          label: l10n.skinStudioMaskFeatherLabel,
          value: mask?.feather ?? vector!.feather,
          enabled: true,
          onSubmit: (v) => set(feather: max(0, v)),
        ),
      ];
    } else {
      switch (document.art) {
        case final ShapeArt shape:
          final box = shape.box;
          void boxed(Rect to) => _set(shape.boxed(to));
          fields = [
            _NumberField(
              label: l10n.skinStudioPropertyX,
              value: box.left,
              enabled: !locked,
              onSubmit: (v) => boxed(box.shift(Offset(v - box.left, 0))),
            ),
            _NumberField(
              label: l10n.skinStudioPropertyY,
              value: box.top,
              enabled: !locked,
              onSubmit: (v) => boxed(box.shift(Offset(0, v - box.top))),
            ),
            _NumberField(
              label: l10n.skinStudioPropertyWidth,
              value: box.width,
              enabled: !locked,
              onSubmit: (v) => boxed(
                Rect.fromLTWH(box.left, box.top, max(1, v), box.height),
              ),
            ),
            _NumberField(
              label: l10n.skinStudioPropertyHeight,
              value: box.height,
              enabled: !locked,
              onSubmit: (v) =>
                  boxed(Rect.fromLTWH(box.left, box.top, box.width, max(1, v))),
            ),
            _NumberField(
              label: l10n.skinStudioPropertyRotation,
              value: shape.angle * 180 / pi,
              enabled: !locked,
              onSubmit: (v) => _set(shape.rotated(v * pi / 180 - shape.angle)),
            ),
            _NumberField(
              label: l10n.skinStudioPropertyStrokeWidth,
              value: shape.width.toDouble(),
              enabled: !locked,
              onSubmit: (v) =>
                  _set(shape.copyWith(width: v.round().clamp(1, 64))),
            ),
            _ColorField(
              label: l10n.skinStudioPropertyStroke,
              value: shape.stroke,
              enabled: !locked,
              onSubmit: (v) => _set(shape.copyWith(stroke: v)),
            ),
            _ColorField(
              label: l10n.skinStudioPropertyFill,
              value: shape.fill,
              enabled: !locked,
              onSubmit: (v) => _set(shape.copyWith(fill: v)),
            ),
            if (shape.kind != ShapeKind.ellipse)
              for (var i = 0; i < shape.radii.length; i++)
                _NumberField(
                  label: l10n.skinStudioPropertyCorner(i + 1),
                  value: shape.radii[i],
                  enabled: !locked,
                  onSubmit: (v) => _set(
                    shape.copyWith(radii: [...shape.radii]..[i] = max(0, v)),
                  ),
                ),
          ];
        case final GradientArt gradient:
          fields = [
            _NumberField(
              label: l10n.skinStudioPropertyStartX,
              value: gradient.from.dx,
              enabled: !locked,
              onSubmit: (v) => _set(
                gradient.copyWith(from: Offset(v, gradient.from.dy)),
              ),
            ),
            _NumberField(
              label: l10n.skinStudioPropertyStartY,
              value: gradient.from.dy,
              enabled: !locked,
              onSubmit: (v) => _set(
                gradient.copyWith(from: Offset(gradient.from.dx, v)),
              ),
            ),
            _NumberField(
              label: l10n.skinStudioPropertyEndX,
              value: gradient.to.dx,
              enabled: !locked,
              onSubmit: (v) =>
                  _set(gradient.copyWith(to: Offset(v, gradient.to.dy))),
            ),
            _NumberField(
              label: l10n.skinStudioPropertyEndY,
              value: gradient.to.dy,
              enabled: !locked,
              onSubmit: (v) =>
                  _set(gradient.copyWith(to: Offset(gradient.to.dx, v))),
            ),
            _ColorField(
              label: l10n.skinStudioPropertyStartColor,
              value: gradient.start,
              enabled: !locked,
              onSubmit: (v) => _set(gradient.copyWith(start: v)),
            ),
            _ColorField(
              label: l10n.skinStudioPropertyEndColor,
              value: gradient.end,
              enabled: !locked,
              onSubmit: (v) => _set(gradient.copyWith(end: v)),
            ),
            PlatformFilterChip(
              label: Text(l10n.skinStudioRadialGradient),
              selected: gradient.radial,
              onSelected: locked
                  ? null
                  : (v) => _set(gradient.copyWith(radial: v)),
            ),
          ];
        case null:
          return const SizedBox.shrink();
      }
    }
    return SingleChildScrollView(
      padding: const EdgeInsets.all(8),
      child: LayoutBuilder(
        builder: (context, constraints) => Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final field in fields)
              SizedBox(
                // Two to a row.
                width: field is FilterChip
                    ? constraints.maxWidth
                    : (constraints.maxWidth - 8) / 2,
                child: field,
              ),
          ],
        ),
      ),
    );
  }
}

/// A number to type over. It is taken on Enter and when the field is left.
class _NumberField extends StatelessWidget {
  const _NumberField({
    required this.label,
    required this.value,
    required this.enabled,
    required this.onSubmit,
  });

  final String label;
  final double value;
  final bool enabled;
  final ValueChanged<double> onSubmit;

  static String _text(double v) {
    final text = v.toStringAsFixed(1);
    return text.endsWith(".0") ? text.substring(0, text.length - 2) : text;
  }

  @override
  Widget build(BuildContext context) => _ValueField(
    label: label,
    text: _text(value),
    enabled: enabled,
    formatter: FilteringTextInputFormatter.allow(RegExp(r"[0-9.\-]")),
    onSubmit: (text) {
      final v = double.tryParse(text);
      if (v != null && v.isFinite && v.abs() < 100000) onSubmit(v);
    },
  );
}

/// A color as hex: six digits, eight with the alpha first, none for
/// see-through.
class _ColorField extends StatelessWidget {
  const _ColorField({
    required this.label,
    required this.value,
    required this.enabled,
    required this.onSubmit,
  });

  final String label;
  final int value;
  final bool enabled;
  final ValueChanged<int> onSubmit;

  static String _text(int argb) {
    if (argb >>> 24 == 0) return "";
    final digits = argb.toRadixString(16).padLeft(8, "0").toUpperCase();
    return argb >>> 24 == 0xFF ? digits.substring(2) : digits;
  }

  @override
  Widget build(BuildContext context) => _ValueField(
    label: label,
    text: _text(value),
    enabled: enabled,
    swatch: Color(value),
    formatter: FilteringTextInputFormatter.allow(RegExp("[0-9a-fA-F]")),
    onSubmit: (text) {
      if (text.isEmpty) return onSubmit(0);
      final digits = int.tryParse(text, radix: 16);
      if (digits == null) return;
      if (text.length == 6) onSubmit(0xFF000000 | digits);
      if (text.length == 8) onSubmit(digits);
    },
  );
}

class _ValueField extends StatefulWidget {
  const _ValueField({
    required this.label,
    required this.text,
    required this.enabled,
    required this.formatter,
    required this.onSubmit,
    this.swatch,
  });

  final String label;
  final String text;
  final bool enabled;
  final TextInputFormatter formatter;
  final ValueChanged<String> onSubmit;
  final Color? swatch;

  @override
  State<_ValueField> createState() => _ValueFieldState();
}

class _ValueFieldState extends State<_ValueField> {
  late final _controller = TextEditingController(text: widget.text);
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (!_focus.hasFocus) _submit();
    });
  }

  @override
  void didUpdateWidget(_ValueField old) {
    super.didUpdateWidget(old);
    if (old.text != widget.text) _controller.text = widget.text;
  }

  void _submit() {
    if (_controller.text == widget.text) return;
    widget.onSubmit(_controller.text);
    // What was not taken goes back to what there is.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _controller.text = widget.text;
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PlatformTextField(
    controller: _controller,
    focusNode: _focus,
    enabled: widget.enabled,
    style: AmpedText.rem(0.8, color: context.amped.text),
    inputFormatters: [widget.formatter],
    onSubmitted: (_) => _submit(),
    decoration: InputDecoration(
      isDense: true,
      labelText: widget.label,
      contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      prefixIcon: widget.swatch == null
          ? null
          : Padding(
              padding: const EdgeInsets.all(6),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: widget.swatch,
                  border: Border.all(color: context.amped.muted),
                ),
                child: const SizedBox.square(dimension: 12),
              ),
            ),
      prefixIconConstraints: const BoxConstraints(),
    ),
  );
}
