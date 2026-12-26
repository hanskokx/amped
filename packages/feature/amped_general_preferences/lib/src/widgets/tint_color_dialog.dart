import "package:amped_l10n/amped_l10n.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_shared_ui/design.dart" show ColorWheel, parseColor;
import "package:material_ui/material_ui.dart";

import "../generated/general_preferences_localizations.dart";

/// The ways a color is written out in the box. Any of them can be typed,
/// whichever is showing.
enum ColorFormat { hex, rgb, hsl }

/// Chooses a tint: on a color wheel with its brightness, or typed. Pops the
/// color, or nothing.
class TintColorDialog extends StatefulWidget {
  const TintColorDialog({
    required this.initial,
    required this.l10n,
    super.key,
  });

  final Color initial;
  final GeneralPreferencesLocalizations l10n;

  @override
  State<TintColorDialog> createState() => _TintColorDialogState();
}

class _TintColorDialogState extends State<TintColorDialog> {
  // Kept as a hue, saturation and value, so that a gray or black keeps the
  // hue it was reached by.
  late HSVColor _hsv = HSVColor.fromColor(widget.initial);
  ColorFormat _format = ColorFormat.hex;
  late final _text = TextEditingController(text: _written());

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  String _written() {
    final color = _hsv.toColor();
    int channel(double value) => (value * 255).round();
    final (r, g, b) = (channel(color.r), channel(color.g), channel(color.b));
    switch (_format) {
      case ColorFormat.hex:
        final value = r << 16 | g << 8 | b;
        return "#${value.toRadixString(16).padLeft(6, "0").toUpperCase()}";
      case ColorFormat.rgb:
        return "rgb($r, $g, $b)";
      case ColorFormat.hsl:
        final hsl = HSLColor.fromColor(color);
        return "hsl(${hsl.hue.round()}, ${(hsl.saturation * 100).round()}%, "
            "${(hsl.lightness * 100).round()}%)";
    }
  }

  void _choose(HSVColor hsv) => setState(() {
    _hsv = hsv;
    _text.text = _written();
  });

  void _typed(String text) {
    // A short form is not taken while the long one may still be typed.
    if (text.trim().replaceFirst("#", "").length == 3) return;
    final color = parseColor(text);
    // Zero is "transparent", which is no tint.
    if (color == null || color == 0) return;
    setState(() => _hsv = HSVColor.fromColor(Color(color)));
  }

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final l10n = widget.l10n;
    final color = _hsv.toColor();
    return PlatformDialog(
      title: Text(l10n.tintCustom),
      content: SizedBox(
        width: 260,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 12,
          children: [
            SizedBox.square(
              dimension: 180,
              child: ColorWheel(
                color: _hsv,
                // A color chosen on the wheel is not left as good as black.
                onChanged: (hsv) =>
                    _choose(hsv.value < 0.1 ? hsv.withValue(1) : hsv),
                label: l10n.tintWheel,
              ),
            ),
            Row(
              // The glass slider's thumb reaches past the start of its track.
              spacing: 16,
              children: [
                Text(l10n.tintBrightness),
                Expanded(
                  child: PlatformSlider(
                    value: _hsv.value,
                    onChanged: (value) => _choose(_hsv.withValue(value)),
                  ),
                ),
              ],
            ),
            Row(
              spacing: 8,
              children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: Theme.of(context).colorScheme.outlineVariant,
                    ),
                  ),
                ),
                Expanded(
                  child: PlatformTextField(
                    controller: _text,
                    decoration: const InputDecoration(),
                    onChanged: _typed,
                  ),
                ),
                PlatformDropdownButton<ColorFormat>(
                  value: _format,
                  items: [
                    for (final format in ColorFormat.values)
                      PlatformDropdownMenuItem(
                        value: format,
                        child: Text(switch (format) {
                          ColorFormat.hex => l10n.tintHex,
                          ColorFormat.rgb => l10n.tintRgb,
                          ColorFormat.hsl => l10n.tintHsl,
                        }),
                      ),
                  ],
                  onChanged: (format) {
                    if (format == null) return;
                    setState(() {
                      _format = format;
                      _text.text = _written();
                    });
                  },
                ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        PlatformDialogButton(
          onPressed: () => Navigator.pop(context),
          child: Text(localizations.cancel),
        ),
        PlatformDialogButton(
          primary: true,
          onPressed: () => Navigator.pop(context, _hsv.toColor()),
          child: Text(localizations.ok),
        ),
      ],
    );
  }
}
