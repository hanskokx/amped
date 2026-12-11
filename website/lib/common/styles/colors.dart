import "package:jaspr/dom.dart";

abstract class AppColors {
  static const Color background = Color.rgba(14, 11, 22, 1);
  static const Color text = Color.rgba(238, 233, 247, 1);
  static const Color muted = Color.rgba(157, 149, 179, 1);
  static const Color accent = Color.rgba(139, 77, 255, 1);
  static const Color accentSoft = Color.rgba(181, 140, 255, 1);
  static const Color accentSoftest = Color.rgba(181, 140, 255, 0.55);
  static const Color hot = Color.rgba(255, 178, 62, 1);

  static const Color card = Color.rgba(255, 255, 255, 0.045);
  static const Color line = Color.rgba(255, 255, 255, 0.09);
}

abstract class ButtonColors {
  static const List<Color> background = [
    AppColors.accent,
    Color.rgba(106, 46, 224, 1),
  ];
  static const Color text = AppColors.text;
  static const Color hovered = Color.rgba(181, 140, 255, 0.55);
  static const Color pressed = Color.rgba(139, 77, 255, 0.18);
  static const Color shadow = Color.rgba(139, 77, 255, 0.35);
  static const Color shadowHover = Color.rgba(139, 77, 255, 0.5);
}
