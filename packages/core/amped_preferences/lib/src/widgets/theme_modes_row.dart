import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_theme/amped_theme.dart";
import "package:material_ui/material_ui.dart";

import "../contracts/preference_item.dart";

/// A [PreferenceThemeModes]: the label over a toggle for each mode, each with a
/// small drawing of Amped in it. The picked one is switched on as Amped's other
/// buttons are.
class PreferenceThemeModesRow extends StatelessWidget {
  const PreferenceThemeModesRow(this.item, {super.key});

  final PreferenceThemeModes item;

  /// The modes, in the order they are shown.
  static const List<ThemeMode> _modes = [
    ThemeMode.light,
    ThemeMode.dark,
    ThemeMode.system,
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(item.label, style: theme.textTheme.titleSmall),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final mode in _modes)
                _Mode(
                  mode,
                  label: item.labelOf(mode),
                  picked: mode == item.value,
                  onTap: item.onChanged == null
                      ? null
                      : () => item.onChanged!(mode),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Mode extends StatelessWidget {
  const _Mode(
    this.mode, {
    required this.label,
    required this.picked,
    required this.onTap,
  });

  final ThemeMode mode;
  final String label;
  final bool picked;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = AmpedPalette.of(context);
    final radius = BorderRadius.circular(ampedRadius);
    return Semantics(
      button: true,
      selected: picked,
      inMutuallyExclusiveGroup: true,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: PlatformMaterial(
        color: picked ? palette.controlOn : palette.control,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(
            color: picked ? palette.accentSoft : palette.controlLine,
          ),
        ),
        child: PlatformInkWell(
          key: ValueKey(("themeMode", mode.name)),
          borderRadius: radius,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(5, 5, 5, 4),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              spacing: 4,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(ampedRadius - 4),
                  child: CustomPaint(
                    size: const Size(80, 50),
                    painter: _ModePainter(mode, palette.accent),
                  ),
                ),
                Text(
                  label,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: picked ? palette.text : palette.muted,
                    fontWeight: picked ? FontWeight.w700 : FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Amped in miniature, in the colors the mode gives it: a spectrum on a panel
/// over a transport. [ThemeMode.system] is split corner to corner, light and
/// dark.
class _ModePainter extends CustomPainter {
  const _ModePainter(this.mode, this.tint);

  final ThemeMode mode;
  final Color tint;

  /// The heights of the spectrum's bars, of the panel's.
  static const List<double> _bars = [
    0.45, 0.7, 1, 0.8, 0.55, 0.65, 0.4, 0.5, 0.3, 0.2, //
  ];

  @override
  void paint(Canvas canvas, Size size) {
    if (mode != ThemeMode.system) {
      _amped(
        canvas,
        size,
        mode == ThemeMode.dark ? Brightness.dark : Brightness.light,
      );
      return;
    }
    _amped(canvas, size, Brightness.light);
    canvas
      ..save()
      ..clipPath(
        Path()
          ..moveTo(size.width, 0)
          ..lineTo(size.width, size.height)
          ..lineTo(0, size.height)
          ..close(),
      );
    _amped(canvas, size, Brightness.dark);
    canvas.restore();
  }

  void _amped(Canvas canvas, Size size, Brightness brightness) {
    final palette = AmpedPalette.tinted(brightness, tint);
    final panel = Rect.fromLTWH(5, 5, size.width - 10, size.height - 19);
    final shape = RRect.fromRectAndRadius(panel, const Radius.circular(3));
    canvas
      ..drawRect(Offset.zero & size, Paint()..color = palette.background)
      ..drawRRect(shape, Paint()..color = palette.panel)
      ..drawRRect(
        shape,
        Paint()
          ..style = PaintingStyle.stroke
          ..color = palette.line,
      );
    final inside = panel.deflate(4);
    final step = inside.width / _bars.length;
    final spectrum = Paint()
      ..shader = LinearGradient(
        begin: Alignment.bottomCenter,
        end: Alignment.topCenter,
        colors: [palette.accent, palette.accentSoft],
      ).createShader(inside);
    for (var i = 0; i < _bars.length; i++) {
      final height = inside.height * _bars[i];
      canvas.drawRect(
        Rect.fromLTWH(
          inside.left + i * step + 1,
          inside.bottom - height,
          step - 2,
          height,
        ),
        spectrum,
      );
    }
    // The transport: the playing button, then the track.
    final line = size.height - 7;
    canvas
      ..drawCircle(Offset(10, line), 4, Paint()..color = palette.accent)
      ..drawRRect(
        RRect.fromLTRBR(
          18,
          line - 1.5,
          size.width - 6,
          line + 1.5,
          const Radius.circular(1.5),
        ),
        Paint()..color = palette.controlLine,
      )
      ..drawRRect(
        RRect.fromLTRBR(
          18,
          line - 1.5,
          size.width * 0.6,
          line + 1.5,
          const Radius.circular(1.5),
        ),
        Paint()..color = palette.accentSoft,
      );
  }

  @override
  bool shouldRepaint(_ModePainter old) => mode != old.mode || tint != old.tint;
}
