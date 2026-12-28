import "dart:async";

import "package:amped_storage/amped_storage.dart";
import "package:flutter/foundation.dart";

/// What the pointer does on a picture.
enum PaintTool {
  pencil,
  brush,
  eraser,
  line,
  rectangle,
  fill,
  picker,
  select,
  selectEllipse,
  lasso,
  wand,
  move,
  direct,
  gradient,
  text,
  pen,
  hotspot;

  /// Whether the tool changes shapes and gradients already drawn.
  bool get arranges => this == move || this == direct;

  /// Whether the tool picks pixels.
  bool get selects =>
      this == select || this == selectEllipse || this == lasso || this == wand;
}

/// The ways to choose a color.
enum ColorMode { wheel, swatches, rgb, hsl, hsv }

/// What the shape tool draws.
enum ShapeKind { rectangle, roundedRectangle, ellipse, triangle, hexagon }

/// What is drawn with: the tool, the color and the colors used before. One is
/// shared by the drawing editors and the color picker.
class PaintState extends ChangeNotifier {
  /// [kept] is the state whose kept swatches this one shows and adds to, for a
  /// color chosen apart from what is drawn with.
  PaintState({this.kept});

  final PaintState? kept;

  /// How the color is being chosen, kept while the picker is away.
  ColorMode mode = ColorMode.wheel;

  PaintTool _tool = PaintTool.pencil;
  int _color = 0xFF000000;
  int _background = 0xFFFFFFFF;
  bool _editingBackground = false;
  ShapeKind _shape = ShapeKind.rectangle;
  bool _filled = false;
  int _previous = 0xFFFFFFFF;
  final List<int> _recent = [];

  /// How many used colors are kept.
  static const int recentCapacity = 16;

  PaintTool get tool => _tool;

  set tool(PaintTool tool) {
    if (tool == _tool) return;
    _tool = tool;
    if (tool == PaintTool.pencil || tool == PaintTool.brush) {
      _strokeTool = tool;
    }
    if (tool == PaintTool.select || tool == PaintTool.selectEllipse) {
      _marqueeTool = tool;
    }
    if (tool == PaintTool.gradient || tool == PaintTool.fill) _fillTool = tool;
    if (tool == PaintTool.rectangle || tool == PaintTool.line) {
      _shapeTool = tool;
    }
    notifyListeners();
  }

  bool _radial = false;

  /// Whether a gradient runs in circles rather than along a line.
  bool get radial => _radial;

  set radial(bool value) {
    _radial = value;
    notifyListeners();
  }

  PaintTool _strokeTool = PaintTool.brush;
  PaintTool _marqueeTool = PaintTool.select;
  PaintTool _fillTool = PaintTool.gradient;
  PaintTool _shapeTool = PaintTool.rectangle;

  /// The tool used last of each group that shares a button: the brush and
  /// pencil, the two marquees,
  /// gradient and fill, and the shapes and line.
  PaintTool get strokeTool => _strokeTool;
  PaintTool get marqueeTool => _marqueeTool;
  PaintTool get fillTool => _fillTool;
  PaintTool get shapeTool => _shapeTool;

  bool _mirrorX = false;
  bool _mirrorY = false;

  /// Whether what is drawn is repeated mirrored left to right, or top to
  /// bottom.
  bool get mirrorX => _mirrorX;
  bool get mirrorY => _mirrorY;

  set mirrorX(bool value) {
    _mirrorX = value;
    notifyListeners();
  }

  set mirrorY(bool value) {
    _mirrorY = value;
    notifyListeners();
  }

  int _brushSize = 1;
  bool _brushRound = false;
  int _brushHardness = 100;
  int _tolerance = 0;
  int _feather = 0;
  bool _contiguous = true;

  static const int maxBrush = 32;

  /// How many pixels across the pencil, eraser, line and outlines are.
  int get brushSize => _brushSize;

  set brushSize(int value) {
    _brushSize = value.clamp(1, maxBrush);
    notifyListeners();
  }

  /// Whether the brush is round, not square.
  bool get brushRound => _brushRound;

  set brushRound(bool value) {
    _brushRound = value;
    notifyListeners();
  }

  /// How much of the brush, in percent from its middle, paints at full
  /// strength; the rest fades to its edge. At 100 the edge is hard.
  int get brushHardness => _brushHardness;

  set brushHardness(int value) {
    _brushHardness = value.clamp(0, 100);
    notifyListeners();
  }

  /// How far a color may be from the one picked for filling and the magic
  /// wand to take it, in any channel.
  int get tolerance => _tolerance;

  set tolerance(int value) {
    _tolerance = value.clamp(0, 255);
    notifyListeners();
  }

  /// How many pixels to either side the next selection's edge is softened.
  int get feather => _feather;

  set feather(int value) {
    _feather = value.clamp(0, maxFeather);
    notifyListeners();
  }

  static const int maxFeather = 250;

  /// Whether filling and the magic wand keep to pixels joined to the one
  /// picked.
  bool get contiguous => _contiguous;

  set contiguous(bool value) {
    _contiguous = value;
    notifyListeners();
  }

  /// The color drawn with, as `0xAARRGGBB`.
  int get color => _color;

  set color(int color) {
    if (color == _color) return;
    _color = color;
    notifyListeners();
  }

  /// The color behind: what erasing an opaque picture leaves.
  int get background => _background;

  set background(int color) {
    if (color == _background) return;
    _background = color;
    notifyListeners();
  }

  /// Whether the picker changes the background color, not the foreground.
  bool get editingBackground => _editingBackground;

  set editingBackground(bool value) {
    if (value == _editingBackground) return;
    _editingBackground = value;
    notifyListeners();
  }

  /// The color the picker changes.
  int get edited => _editingBackground ? _background : _color;

  set edited(int value) =>
      _editingBackground ? background = value : color = value;

  /// Gives each color the other's place.
  void swap() {
    final front = _color;
    _color = _background;
    _background = front;
    notifyListeners();
  }

  /// Black in front of white.
  void reset() {
    _color = 0xFF000000;
    _background = 0xFFFFFFFF;
    notifyListeners();
  }

  ShapeKind get shape => _shape;

  set shape(ShapeKind shape) {
    _shape = shape;
    _tool = PaintTool.rectangle;
    notifyListeners();
  }

  /// Whether shapes are filled in, not only outlined.
  bool get filled => _filled;

  set filled(bool value) {
    _filled = value;
    notifyListeners();
  }

  static const String swatchesKey = "amped.skin_studio.swatches";

  KeyValueStore? _store;
  final List<int> _swatches = [];

  /// The colors the person keeps, in the order they were added.
  List<int> get swatches => kept?.swatches ?? List.unmodifiable(_swatches);

  /// Reads the kept colors from [store], and writes them there from now on.
  void keepIn(KeyValueStore store) {
    if (_store != null) return;
    _store = store;
    for (final text in (store.getString(swatchesKey) ?? "").split(",")) {
      final color = int.tryParse(text, radix: 16);
      if (color != null && !_swatches.contains(color)) _swatches.add(color);
    }
  }

  void addSwatch(int color) {
    if (kept case final kept?) {
      kept.addSwatch(color);
      notifyListeners();
      return;
    }
    if (_swatches.contains(color)) return;
    _swatches.add(color);
    _keep();
  }

  void removeSwatch(int color) {
    if (kept case final kept?) {
      kept.removeSwatch(color);
      notifyListeners();
      return;
    }
    if (_swatches.remove(color)) _keep();
  }

  void _keep() {
    final store = _store;
    if (store != null) {
      unawaited(
        store.setString(
          swatchesKey,
          [for (final color in _swatches) color.toRadixString(16)].join(","),
        ),
      );
    }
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
