import "dart:async";
import "dart:math";

import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_shared_ui/design.dart" hide StudioPanel;
import "package:amped_theme/amped_theme.dart";
import "package:flutter/services.dart";
import "package:material_ui/material_ui.dart";

import "../generated/skin_studio_localizations.dart";
import "color_swatch.dart";
import "color_wells.dart";
import "paint_state.dart";

/// Chooses the color of [paint]: on a wheel, from swatches or by its parts,
/// with its hex code, the color before and those used lately. It fills the
/// box it is given.
class ColorPicker extends StatefulWidget {
  /// The least room the picker is laid out in.
  static const Size minSize = Size(232, 440);

  const ColorPicker({
    required this.paint,
    this.palette = const [],
    this.before,
    super.key,
  });

  final PaintState paint;

  /// The color there was, when one color is being chosen rather than what to
  /// draw with: there is then no background or transparent to choose.
  final int? before;

  /// The colors of the picture shown.
  final List<int> palette;

  @override
  State<ColorPicker> createState() => _ColorPickerState();
}

class _ColorPickerState extends State<ColorPicker> {
  ColorMode get _mode => widget.paint.mode;
  // Kept beside the color, so that a gray or black keeps the hue and
  // saturation it was reached by.
  late HSVColor _hsv = HSVColor.fromColor(Color(widget.paint.edited));
  final TextEditingController _hex = TextEditingController();

  @override
  void initState() {
    super.initState();
    widget.paint.addListener(_follow);
    _hex.text = PaintSwatch.hex(widget.paint.edited);
  }

  @override
  void dispose() {
    widget.paint.removeListener(_follow);
    _hex.dispose();
    super.dispose();
  }

  // Takes up a color chosen elsewhere.
  void _follow() {
    final color = widget.paint.edited;
    setState(() {
      if (_hsv.toColor().toARGB32() != color) {
        _hsv = HSVColor.fromColor(Color(color));
      }
      if (parseColor(_hex.text) != color) {
        _hex.text = PaintSwatch.hex(color);
      }
    });
  }

  void _choose(HSVColor hsv) {
    // A color chosen from transparent is one to be seen.
    final shown = hsv.withAlpha(1);
    setState(() => _hsv = shown);
    widget.paint.edited = shown.toColor().toARGB32();
  }

  void _typed(String text) {
    // A short form is not taken while the long one may still be typed.
    if (text.replaceFirst("#", "").length == 3) return;
    final color = parseColor(text);
    if (color != null) widget.paint.edited = color;
  }

  Future<void> _copy() => Clipboard.setData(
    ClipboardData(text: "#${PaintSwatch.hex(widget.paint.edited)}"),
  );

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final color = parseColor(data?.text ?? "");
    if (color != null && mounted) widget.paint.edited = color;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = SkinStudioLocalizations.of(context);
    final paint = widget.paint;
    final color = Color(paint.edited);
    final hsl = HSLColor.fromColor(_hsv.toColor());
    final sliders = switch (_mode) {
      ColorMode.rgb => [
        (l10n.skinStudioRed, (color.r * 255).round(), 255, 16),
        (l10n.skinStudioGreen, (color.g * 255).round(), 255, 8),
        (l10n.skinStudioBlue, (color.b * 255).round(), 255, 0),
      ],
      ColorMode.hsl => [
        (l10n.skinStudioHue, _hsv.hue.round(), 360, 0),
        (l10n.skinStudioSaturation, (hsl.saturation * 100).round(), 100, 1),
        (l10n.skinStudioLightness, (hsl.lightness * 100).round(), 100, 2),
      ],
      ColorMode.hsv => [
        (l10n.skinStudioHue, _hsv.hue.round(), 360, 0),
        (l10n.skinStudioSaturation, (_hsv.saturation * 100).round(), 100, 1),
        (l10n.skinStudioValue, (_hsv.value * 100).round(), 100, 2),
      ],
      ColorMode.wheel => [
        (l10n.skinStudioValue, (_hsv.value * 100).round(), 100, 2),
      ],
      ColorMode.swatches => <(String, int, int, int)>[],
    };

    void slide(int part, int value) {
      switch (_mode) {
        case ColorMode.rgb:
          paint.edited =
              (paint.edited & ~(0xFF << part)) | (value << part) | 0xFF000000;
        case ColorMode.hsl:
          final next = switch (part) {
            0 => hsl.withHue(value.toDouble()),
            1 => hsl.withSaturation(value / 100),
            _ => hsl.withLightness(value / 100),
          };
          final hsv = HSVColor.fromColor(next.toColor());
          _choose(part == 0 ? hsv.withHue(value.toDouble()) : hsv);
        case ColorMode.hsv || ColorMode.wheel:
          _choose(switch (part) {
            0 => _hsv.withHue(value.toDouble()),
            1 => _hsv.withSaturation(value / 100),
            _ => _hsv.withValue(value / 100),
          });
        case ColorMode.swatches:
      }
    }

    final slides = [
      for (final (label, value, max, part) in sliders)
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.skinStudioColorPart(label, value),
              style: AmpedText.rem(0.8, color: context.amped.muted),
            ),
            Row(
              spacing: 6,
              children: [
                Expanded(
                  child: StudioSlider(
                    value: value,
                    min: 0,
                    max: max,
                    semanticLabel: label,
                    onChanged: (v) => slide(part, v),
                  ),
                ),
                SizedBox(
                  width: 56,
                  child: _Number(
                    key: ValueKey("$_mode $part"),
                    value: value,
                    max: max,
                    label: label,
                    onChanged: (v) => slide(part, v),
                  ),
                ),
              ],
            ),
          ],
        ),
    ];

    // The sliders have no picture of their own of the color they make.
    final sliding = [
      Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(
          key: const ValueKey("color preview"),
          children: [
            Expanded(
              child: ColoredBox(
                color: Color(paint.edited),
                child: const SizedBox(height: 28),
              ),
            ),
            Expanded(
              child: Semantics(
                button: true,
                label: l10n.skinStudioPreviousColor,
                child: GestureDetector(
                  onTap: () => paint.edited = widget.before ?? paint.previous,
                  child: ColoredBox(
                    color: Color(widget.before ?? paint.previous),
                    child: const SizedBox(height: 28),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      ...slides,
    ];

    final body = switch (_mode) {
      // The wheel takes the room the slider under it leaves.
      ColorMode.wheel => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Center(
              child: ColorWheel(
                color: _hsv,
                // A color chosen on the wheel is not left black.
                onChanged: (hsv) =>
                    _choose(hsv.value == 0 ? hsv.withValue(1) : hsv),
                label: l10n.skinStudioColorWheel,
                litAtBlack: true,
              ),
            ),
          ),
          ...slides,
        ],
      ),
      ColorMode.swatches => SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [
            _Swatches(
              title: l10n.skinStudioMySwatches,
              colors: paint.swatches,
              paint: paint,
              kept: true,
            ),
            _Swatches(
              title: l10n.skinStudioPictureColors,
              colors: widget.palette,
              paint: paint,
            ),
          ],
        ),
      ),
      _ => SingleChildScrollView(child: Column(children: sliding)),
    };

    final picker = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 6,
      children: [
        Row(
          spacing: 6,
          children: [
            if (widget.before == null) ColorWells(paint: paint),
            PaintSwatch(
              color: widget.before ?? paint.previous,
              label: l10n.skinStudioPreviousColor,
              onTap: () => paint.edited = widget.before ?? paint.previous,
            ),
            if (widget.before == null)
              PaintSwatch(
                color: 0,
                label: l10n.skinStudioTransparent,
                selected: paint.edited == 0,
                onTap: () => paint.edited = 0,
              ),
          ],
        ),
        Row(
          spacing: 4,
          children: [
            Text(
              "#",
              style: AmpedText.button.copyWith(color: context.amped.text),
            ),
            Expanded(
              child: AmpedTextField(
                controller: _hex,
                maxLength: 24,
                semanticLabel: l10n.skinStudioHexColor,
                onChanged: _typed,
              ),
            ),
            PlatformIconButton(
              tooltip: l10n.skinStudioCopyColor,
              visualDensity: VisualDensity.compact,
              icon: const PlatformGlyph(Icons.copy, size: 16),
              onPressed: () => unawaited(_copy()),
            ),
            PlatformIconButton(
              tooltip: l10n.skinStudioPasteColor,
              visualDensity: VisualDensity.compact,
              icon: const PlatformGlyph(Icons.paste, size: 16),
              onPressed: () => unawaited(_paste()),
            ),
          ],
        ),
        StudioTabs(
          labels: [
            l10n.skinStudioColorWheel,
            l10n.skinStudioSwatches,
            l10n.skinStudioRgb,
            l10n.skinStudioHsl,
            l10n.skinStudioHsv,
          ],
          selected: _mode.index,
          onSelected: (i) =>
              setState(() => widget.paint.mode = ColorMode.values[i]),
        ),
        Expanded(child: body),
        if (paint.recent.isNotEmpty)
          _Swatches(
            title: l10n.skinStudioRecentColors,
            colors: paint.recent.take(8).toList(),
            paint: paint,
          ),
      ],
    );

    // Too small a box scrolls rather than cut anything off.
    return LayoutBuilder(
      // Its panel scrolls it where it is too short; it scrolls sideways
      // itself where it is too narrow.
      builder: (context, constraints) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SizedBox(
          width: max(constraints.maxWidth, ColorPicker.minSize.width),
          height: constraints.maxHeight,
          child: Padding(padding: const EdgeInsets.all(8), child: picker),
        ),
      ),
    );
  }
}

/// A field to type one part of a color in as a number.
class _Number extends StatefulWidget {
  const _Number({
    required this.value,
    required this.max,
    required this.label,
    required this.onChanged,
    super.key,
  });

  final int value;
  final int max;
  final String label;
  final ValueChanged<int> onChanged;

  @override
  State<_Number> createState() => _NumberState();
}

class _NumberState extends State<_Number> {
  late final TextEditingController _text = TextEditingController(
    text: "${widget.value}",
  );

  @override
  void didUpdateWidget(_Number old) {
    super.didUpdateWidget(old);
    final typed = int.tryParse(_text.text);
    // What is typed stays while it says the same, as an emptied field does.
    if (old.value != widget.value && typed != widget.value) {
      _text.text = "${widget.value}";
    }
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AmpedTextField(
    controller: _text,
    maxLength: 3,
    semanticLabel: widget.label,
    onChanged: (text) {
      final value = int.tryParse(text);
      if (value != null && value <= widget.max) widget.onChanged(value);
    },
  );
}

/// Colors to pick from. The [kept] ones can be added to and removed from; any
/// other can be added to them, from its menu.
class _Swatches extends StatelessWidget {
  const _Swatches({
    required this.title,
    required this.colors,
    required this.paint,
    this.kept = false,
  });

  final String title;
  final List<int> colors;
  final PaintState paint;
  final bool kept;

  Future<void> _menu(BuildContext context, int color, Offset at) async {
    final l10n = SkinStudioLocalizations.of(context);
    final chosen = await showStudioMenu<bool>(
      context: context,
      at: at,
      barrierLabel: l10n.skinStudioClose,
      entries: [
        StudioMenuEntry(
          value: true,
          label: kept ? l10n.skinStudioRemoveSwatch : l10n.skinStudioAddSwatch,
        ),
      ],
    );
    if (chosen != true) return;
    kept ? paint.removeSwatch(color) : paint.addSwatch(color);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = SkinStudioLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 4,
      children: [
        Text(title, style: AmpedText.rem(0.8, color: context.amped.muted)),
        Wrap(
          spacing: 2,
          runSpacing: 2,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            for (final color in colors)
              PaintSwatch(
                color: color,
                label: title,
                selected: color == paint.edited,
                onTap: () => paint.edited = color,
                onRemove: kept ? () => paint.removeSwatch(color) : null,
                onMenu: (at) => unawaited(_menu(context, color, at)),
              ),
            if (kept)
              PlatformIconButton(
                tooltip: l10n.skinStudioAddSwatch,
                visualDensity: VisualDensity.compact,
                icon: const PlatformGlyph(Icons.add, size: 16),
                onPressed: () => paint.addSwatch(paint.edited),
              ),
          ],
        ),
      ],
    );
  }
}
