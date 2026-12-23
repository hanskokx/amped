import "package:flutter/foundation.dart";

/// What the pointer does on a picture.
enum PaintTool {
  pencil,
  eraser,
  line,
  rectangle,
  fill,
  picker,
  select,
  hotspot,
}

/// The ways to choose a color.
enum ColorMode { wheel, swatches, rgb, hsl, hsv }

/// What is drawn with: the tool, the color and the colors used before. One is
/// shared by the drawing editors and the color picker.
class PaintState extends ChangeNotifier {
  /// How the color is being chosen, kept while the picker is away.
  ColorMode mode = ColorMode.wheel;

  PaintTool _tool = PaintTool.pencil;
  int _color = 0xFF000000;
  int _previous = 0xFFFFFFFF;
  final List<int> _recent = [];

  /// How many used colors are kept.
  static const int recentCapacity = 16;

  PaintTool get tool => _tool;

  set tool(PaintTool tool) {
    if (tool == _tool) return;
    _tool = tool;
    notifyListeners();
  }

  /// The color drawn with, as `0xAARRGGBB`.
  int get color => _color;

  set color(int color) {
    if (color == _color) return;
    _color = color;
    notifyListeners();
  }

  /// The color used before the last one.
  int get previous => _previous;

  /// The colors drawn with, the last one first.
  List<int> get recent => List.unmodifiable(_recent);

  /// Says the color was drawn with.
  void used() {
    if (_recent.firstOrNull == _color) return;
    if (_recent.isNotEmpty) _previous = _recent.first;
    _recent
      ..remove(_color)
      ..insert(0, _color);
    if (_recent.length > recentCapacity) _recent.removeLast();
    notifyListeners();
  }
}
