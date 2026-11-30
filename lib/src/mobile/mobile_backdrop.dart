import "dart:math";

import "package:material_ui/material_ui.dart";

/// What lies behind the player's windows: the glow of the app's icon, in its
/// light or dark colors as the system is set.
class IconGradient extends StatelessWidget {
  const IconGradient({super.key});

  static const List<Color> dark = [
    Color(0xFF493348),
    Color(0xFF3E2A3F),
    Color(0xFF342237),
    Color(0xFF291A2E),
    Color(0xFF1E1125),
  ];

  static const List<Color> light = [
    Color(0xFFD6B6D5),
    Color(0xFFAB8EAA),
    Color(0xFF876C85),
    Color(0xFF664E63),
    Color(0xFF493449),
  ];

  @override
  Widget build(BuildContext context) {
    final colors = MediaQuery.platformBrightnessOf(context) == Brightness.light
        ? light
        : dark;
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        return DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              // The radius counts in the shorter side; the glow reaches
              // the ends of the longer one, as the square picture does
              // when it covers the screen.
              radius: size.isEmpty
                  ? 0.5
                  : 0.5 * size.longestSide / max(1, size.shortestSide),
              colors: colors,
              stops: const [0, 0.25, 0.5, 0.75, 1],
            ),
          ),
          child: const SizedBox.expand(),
        );
      },
    );
  }
}
