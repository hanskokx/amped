import "dart:math";

import "package:amped_studio_ui/amped_studio_ui.dart" hide StudioPanel;
import "package:amped_theme/amped_theme.dart";
import "package:flutter/services.dart";
import "package:flutter/widgets.dart";

import "../generated/skin_studio_localizations.dart";
import "color_swatch.dart";
import "paint_state.dart";

/// The ways to choose a color.
enum ColorMode { wheel, swatches, rgb, hsl, hsv }

/// Chooses the color of [paint]: on a wheel, from swatches or by its parts,
/// with its hex code, the color before and those used lately. It fills the
/// box it is given.
class ColorPicker extends StatefulWidget {
  const ColorPicker({required this.paint, this.palette = const [], super.key});

  final PaintState paint;

  /// The colors of the picture shown.
  final List<int> palette;

  @override
  State<ColorPicker> createState() => _ColorPickerState();
}

class _ColorPickerState extends State<ColorPicker> {
  ColorMode _mode = ColorMode.wheel;
  // Kept beside the color, so that a gray or black keeps the hue and
  // saturation it was reached by.
  late HSVColor _hsv = HSVColor.fromColor(Color(widget.paint.color));
  final TextEditingController _hex = TextEditingController();

  @override
  void initState() {
    super.initState();
    widget.paint.addListener(_follow);
    _hex.text = PaintSwatch.hex(widget.paint.color);
  }

  @override
  void dispose() {
    widget.paint.removeListener(_follow);
    _hex.dispose();
    super.dispose();
  }

  // Takes up a color chosen elsewhere.
  void _follow() {
    final color = widget.paint.color;
    setState(() {
      if (_hsv.toColor().toARGB32() != color) {
        _hsv = HSVColor.fromColor(Color(color));
      }
      if (int.tryParse(_hex.text, radix: 16) != (color & 0xFFFFFF)) {
        _hex.text = PaintSwatch.hex(color);
      }
    });
  }

  void _choose(HSVColor hsv) {
    setState(() => _hsv = hsv);
    widget.paint.color = hsv.toColor().toARGB32();
  }

  void _typed(String text) {
    if (text.length != 6) return;
    final rgb = int.tryParse(text, radix: 16);
    if (rgb != null) widget.paint.color = 0xFF000000 | rgb;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = SkinStudioLocalizations.of(context);
    final paint = widget.paint;
    final color = Color(paint.color);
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
          paint.color =
              (paint.color & ~(0xFF << part)) | (value << part) | 0xFF000000;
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

    return SingleChildScrollView(
      padding: const EdgeInsets.all(8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          Wrap(
            spacing: 4,
            runSpacing: 4,
            children: [
              for (final (mode, label) in [
                (ColorMode.wheel, l10n.skinStudioColorWheel),
                (ColorMode.swatches, l10n.skinStudioSwatches),
                (ColorMode.rgb, l10n.skinStudioRgb),
                (ColorMode.hsl, l10n.skinStudioHsl),
                (ColorMode.hsv, l10n.skinStudioHsv),
              ])
                StudioButton(
                  label: label,
                  compact: true,
                  pressed: mode == _mode,
                  onPressed: () => setState(() => _mode = mode),
                ),
            ],
          ),
          if (_mode == ColorMode.wheel)
            Center(
              child: ColorWheel(
                color: _hsv,
                onChanged: _choose,
                label: l10n.skinStudioColorWheel,
              ),
            ),
          for (final (label, value, max, part) in sliders)
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  l10n.skinStudioColorPart(label, value),
                  style: AmpedText.rem(0.8, color: AmpedColors.muted),
                ),
                StudioSlider(
                  value: value,
                  min: 0,
                  max: max,
                  semanticLabel: label,
                  onChanged: (v) => slide(part, v),
                ),
              ],
            ),
          if (_mode == ColorMode.swatches) ...[
            _Swatches(
              title: l10n.skinStudioPictureColors,
              colors: widget.palette,
              paint: paint,
            ),
          ],
          Row(
            spacing: 4,
            children: [
              PaintSwatch(
                color: paint.color,
                label: l10n.skinStudioCurrentColor,
                size: 32,
              ),
              PaintSwatch(
                color: paint.previous,
                label: l10n.skinStudioPreviousColor,
                size: 32,
                onTap: () => paint.color = paint.previous,
              ),
              const SizedBox(width: 4),
              const Text("#", style: AmpedText.button),
              Expanded(
                child: AmpedTextField(
                  controller: _hex,
                  maxLength: 6,
                  semanticLabel: l10n.skinStudioHexColor,
                  onChanged: _typed,
                ),
              ),
            ],
          ),
          if (paint.recent.isNotEmpty)
            _Swatches(
              title: l10n.skinStudioRecentColors,
              colors: paint.recent,
              paint: paint,
            ),
        ],
      ),
    );
  }
}

class _Swatches extends StatelessWidget {
  const _Swatches({
    required this.title,
    required this.colors,
    required this.paint,
  });

  final String title;
  final List<int> colors;
  final PaintState paint;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 4,
    children: [
      Text(title, style: AmpedText.rem(0.8, color: AmpedColors.muted)),
      Wrap(
        spacing: 2,
        runSpacing: 2,
        children: [
          for (final color in colors)
            PaintSwatch(
              color: color,
              label: title,
              selected: color == paint.color,
              onTap: () => paint.color = color,
            ),
        ],
      ),
    ],
  );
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
          final size = min(constraints.maxWidth, 240.0);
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
            child: GestureDetector(
              onTapDown: (d) => _at(d.localPosition, size),
              onPanUpdate: (d) => _at(d.localPosition, size),
              child: CustomPaint(
                size: Size.square(size),
                painter: _WheelPainter(color),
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
        Paint()..color = Color.fromRGBO(0, 0, 0, 1 - color.value),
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
