import "dart:async";
import "dart:math";

import "package:amped_shared_ui/design.dart" hide StudioPanel;
import "package:amped_theme/amped_theme.dart";
import "package:flutter/services.dart";
import "package:material_ui/material_ui.dart";

import "../generated/skin_studio_localizations.dart";
import "color_swatch.dart";
import "color_value.dart";
import "color_wells.dart";
import "paint_state.dart";

/// Chooses the color of [paint]: on a wheel, from swatches or by its parts,
/// with its hex code, the color before and those used lately. It fills the
/// box it is given.
class ColorPicker extends StatefulWidget {
  /// The least room the picker is laid out in.
  static const Size minSize = Size(232, 440);

  const ColorPicker({required this.paint, this.palette = const [], super.key});

  final PaintState paint;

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
      _ => SingleChildScrollView(child: Column(children: slides)),
    };

    final picker = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 6,
      children: [
        Row(
          spacing: 6,
          children: [
            ColorWells(paint: paint),
            PaintSwatch(
              color: paint.previous,
              label: l10n.skinStudioPreviousColor,
              onTap: () => paint.edited = paint.previous,
            ),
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
            IconButton(
              tooltip: l10n.skinStudioCopyColor,
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.copy, size: 16),
              onPressed: () => unawaited(_copy()),
            ),
            IconButton(
              tooltip: l10n.skinStudioPasteColor,
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.paste, size: 16),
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
              IconButton(
                tooltip: l10n.skinStudioAddSwatch,
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.add, size: 16),
                onPressed: () => paint.addSwatch(paint.edited),
              ),
          ],
        ),
      ],
    );
  }
}

/// Hue around and saturation out from the middle, as bright as the color's
/// value. The arrow keys turn the hue and change the saturation.
class ColorWheel extends StatelessWidget {
  const ColorWheel({
    required this.color,
    required this.onChanged,
    required this.label,
    super.key,
  });

  final HSVColor color;
  final ValueChanged<HSVColor> onChanged;
  final String label;

  void _at(Offset position, double size) {
    final from = position - Offset(size / 2, size / 2);
    onChanged(
      color
          .withHue((atan2(from.dy, from.dx) * 180 / pi + 360) % 360)
          .withSaturation(min(1, from.distance / (size / 2))),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: label,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = min(
            180.0,
            min(constraints.maxWidth, constraints.maxHeight),
          );
          return Focus(
            onKeyEvent: (node, event) {
              if (event is KeyUpEvent) return KeyEventResult.ignored;
              final (hue, saturation) = switch (event.logicalKey) {
                LogicalKeyboardKey.arrowLeft => (-5.0, 0.0),
                LogicalKeyboardKey.arrowRight => (5.0, 0.0),
                LogicalKeyboardKey.arrowUp => (0.0, 0.05),
                LogicalKeyboardKey.arrowDown => (0.0, -0.05),
                _ => (0.0, 0.0),
              };
              if (hue == 0 && saturation == 0) return KeyEventResult.ignored;
              onChanged(
                color
                    .withHue((color.hue + hue + 360) % 360)
                    .withSaturation(
                      (color.saturation + saturation).clamp(0, 1),
                    ),
              );
              return KeyEventResult.handled;
            },
            child: MouseRegion(
              cursor: SystemMouseCursors.precise,
              child: GestureDetector(
                onTapDown: (d) => _at(d.localPosition, size),
                onPanUpdate: (d) => _at(d.localPosition, size),
                child: CustomPaint(
                  size: Size.square(size),
                  painter: _WheelPainter(color),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _WheelPainter extends CustomPainter {
  const _WheelPainter(this.color);

  final HSVColor color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.width / 2;
    final circle = Rect.fromCircle(center: center, radius: radius);
    canvas
      ..drawCircle(
        center,
        radius,
        Paint()
          ..shader = SweepGradient(
            colors: [
              for (var hue = 0; hue <= 360; hue += 60)
                HSVColor.fromAHSV(1, hue % 360, 1, 1).toColor(),
            ],
          ).createShader(circle),
      )
      ..drawCircle(
        center,
        radius,
        Paint()
          ..shader = const RadialGradient(
            colors: [Color(0xFFFFFFFF), Color(0x00FFFFFF)],
          ).createShader(circle),
      )
      ..drawCircle(
        center,
        radius,
        Paint()
          ..color = Color.fromRGBO(
            0,
            0,
            0,
            color.value == 0 ? 0 : 1 - color.value,
          ),
      );
    final angle = color.hue * pi / 180;
    final at =
        center + Offset(cos(angle), sin(angle)) * (color.saturation * radius);
    for (final (stroke, ring) in [
      (3.0, const Color(0xFF000000)),
      (1.5, const Color(0xFFFFFFFF)),
    ]) {
      canvas.drawCircle(
        at,
        6,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..color = ring,
      );
    }
  }

  @override
  bool shouldRepaint(_WheelPainter old) => old.color != color;
}
