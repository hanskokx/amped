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

  /// Code, by the kinds `amped_highlight` gives, as the studios color it.
  static const Map<String, Color> syntax = {
    "comment": Color.rgba(135, 127, 160, 1),
    "keyword": Color.rgba(199, 155, 255, 1),
    "header": Color.rgba(255, 178, 62, 1),
    "property": Color.rgba(127, 212, 255, 1),
    "value": Color.rgba(222, 216, 238, 1),
    "string": Color.rgba(168, 224, 143, 1),
    "number": Color.rgba(255, 213, 154, 1),
    "color": Color.rgba(255, 213, 154, 1),
    "function": Color.rgba(111, 188, 255, 1),
    "builtin": Color.rgba(255, 158, 196, 1),
    "control": Color.rgba(143, 240, 208, 1),
    "operator": Color.rgba(180, 171, 205, 1),
    "docComment": Color.rgba(150, 160, 205, 1),
    "constant": Color.rgba(255, 178, 120, 1),
    "variable": Color.rgba(222, 216, 238, 1),
    "parameter": Color.rgba(255, 190, 170, 1),
    "type": Color.rgba(120, 225, 225, 1),
    "tag": Color.rgba(199, 155, 255, 1),
    "attribute": Color.rgba(127, 212, 255, 1),
    "punctuation": Color.rgba(150, 141, 175, 1),
  };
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
