import "dart:async";
import "dart:math";
import "dart:typed_data";

import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_skin_project/amped_skin_project.dart";
import "package:amped_theme/amped_theme.dart";
import "package:dockable_toolbar/dockable_toolbar.dart";
import "package:flutter/foundation.dart";
import "package:flutter/gestures.dart";
import "package:flutter/services.dart";
import "package:material_ui/material_ui.dart";

import "../commands/command_state.dart";
import "../commands/studio_command_id.dart";
import "../generated/skin_studio_localizations.dart";
import "adjust_dialog.dart";
import "adjustments.dart";
import "bar_end.dart";
import "bitmap_document.dart";
import "bitmap_painter.dart";
import "canvas_size_dialog.dart";
import "canvas_view.dart";
import "color_wells.dart";
import "drawing_surface.dart";
import "flyout.dart";
import "guides.dart";
import "layer_art.dart";
import "layer_panel.dart";
import "layer_picks.dart";
import "paint_state.dart";
import "pen_tool.dart";
import "pixel_transform.dart";
import "rulers.dart";
import "selection.dart";
import "selection_painter.dart";
import "sprite_label.dart";
import "studio_layout.dart";
import "text_stamp.dart";
import "tool_icon.dart";
import "tool_options.dart";
import "tool_pointer.dart";
import "tool_rail.dart";

/// The drawing editor of one bitmap: tools, zoom, a grid, selection with copy
/// and paste, the bitmap's colors, and on a classic skin's bitmap the sprites
/// on it, to jump to one by name.
class BitmapEditor extends StatefulWidget {
  const BitmapEditor({
    required this.path,
    required this.document,
    required this.onChanged,
    required this.clipboard,
    required this.onCopy,
    required this.paint,
    required this.layout,
    this.panels = const [],
    this.view,
    this.onShowColors,
    this.footer,
    this.actions = const [],
    this.onion = const [],
    this.hotspot,
    this.onHotspot,
    this.regions = const [],
    this.picked,
    this.onPick,
    this.onShowSource,
    this.marks = const SkinMarks(),
    this.onMarks,
    this.commands,
    this.extraCommands = const {},
    this.pickPicture,
    this.onPlaceFailed,
    this.onPlaced,
    this.seen,
    this.fixedSize = false,
    super.key,
  });

  /// What is seen at each pixel, asked for as the canvas is built, where
  /// there is more to see than the picture; null for the picture itself.
  final int Function(int x, int y) Function()? seen;

  /// Whether the canvas keeps its size.
  final bool fixedSize;

  /// Told what the editor can do, while this is the active pane's.
  final EditorCommands? commands;

  /// Commands of the file's own, published with the editor's.
  final CommandStates extraCommands;

  final String path;
  final BitmapDocument document;

  /// Shown under the canvas, beside the panels and not under them.
  final Widget? footer;

  /// Buttons of the file's own, after the editor's.
  final List<Widget> actions;

  /// Called when a change is finished (a stroke, an undo, a paste), for the
  /// file to be written.
  final VoidCallback onChanged;

  /// The tool and color drawn with.
  final PaintState paint;

  /// Where the toolbars and panels are.
  final StudioLayout layout;

  /// The panels about this picture.
  final List<EditorPanel> panels;

  /// Told which part of the picture is shown, and asked to show another.
  final CanvasView? view;

  /// Brings up the color picker.
  final VoidCallback? onShowColors;

  /// What was copied, in this bitmap or another.
  final Copied? clipboard;
  final ValueChanged<Copied> onCopy;

  /// Asks for a picture file to place as a layer.
  final Future<(String, Uint8List)?> Function()? pickPicture;

  /// Told the name of a picture that could not be placed; null where not even
  /// the picking of one worked.
  final ValueChanged<String?>? onPlaceFailed;

  /// Called when a picture was placed.
  final VoidCallback? onPlaced;

  /// The frame before this one, shown faintly under it.
  final List<(BitmapDocument, double)> onion;

  /// A cursor's pointer position. With [onHotspot] it can be moved.
  final (int, int)? hotspot;
  final void Function(int x, int y)? onHotspot;

  /// The parts of a picture that is not a classic bitmap, to outline and pick.
  final List<ClassicSprite> regions;

  /// The part picked, by id: from here or from where it is used.
  final String? picked;

  /// Says a part was picked here.
  final ValueChanged<String>? onPick;

  /// Goes to where the picked part is defined.
  final ValueChanged<String>? onShowSource;

  /// The picture's guides, and whether its parts are shown.
  final SkinMarks marks;
  final ValueChanged<SkinMarks>? onMarks;

  static const int maxZoom = 16;

  @override
  State<BitmapEditor> createState() => _BitmapEditorState();
}

class _BitmapEditorState extends State<BitmapEditor> {
  PaintState get _paint => widget.paint;

  // The tool is shared, and only a cursor has a hotspot to set.
  PaintTool get _tool =>
      _paint.tool == PaintTool.hotspot && widget.onHotspot == null
      ? PaintTool.pencil
      : _paint.tool;

  int get _color => _paint.color;
  int _zoom = 4;
  bool _grid = false;
  // The guide being dragged out or along, and where to.
  ({bool level, double at})? _guide;
  // Where the brush was last, for a Shift click to draw a line from.
  (int, int)? _lineEnd;
  // Where the drag that draws began, to snap both its ends.
  Offset _began = Offset.zero;
  // The part under the pointer, to name it.
  String? _over;
  // The room the canvas has, to fit the picture to.
  Size _room = Size.zero;
  PixelSelection? _selection;
  // The selection a drag adds to or takes from, and the lasso being drawn.
  PixelSelection? _before;
  final List<(int, int)> _lasso = [];
  // The art being dragged: which of its handles, none for all of it, as it
  // was, where the drag began, and whether a step was started for it.
  _Grab? _grab;
  // The pixels being moved or transformed, the tool in hand when it began,
  // and whether letting go ends it.
  PixelTransform? _transform;
  PaintTool? _transformTool;
  bool _moving = false;
  // Whether the pointer is dragging the view about, with Space held.
  bool _panning = false;
  // The corner the direct select tool picked last.
  int? _vertex;
  // The colors and settings last seen, to tell which one was changed, and the
  // picture's revision after it was applied to a shape.
  late (int, int, int, bool, bool) _settings;
  int? _styled;
  // How far the selection's ants have walked.
  final ValueNotifier<int> _ants = ValueNotifier(0);
  Timer? _walk;
  String? _sprite;
  // The pointer drawing and the device it is of: others on the canvas are left
  // alone, or the stroke would jump between them.
  int? _pointer;
  int _device = 0;
  (int, int)? _last;
  (int, int)? _anchor;
  // The guide picked up with the move tool, left out while it is dragged.
  ({bool level, int at})? _lifted;
  // Where the hotspot is being dragged to; it is set when let go.
  (int, int)? _hotspot;
  // Where a line or a rectangle starts, while it is dragged.
  (int, int)? _from;
  // Where the pointer is on the canvas, for the tool's cursor.
  Offset? _hover;
  // The zoom a pinch started at, and how far a pinch signal has gone.
  int _pinched = 4;
  double _scale = 1;
  final GlobalKey _canvas = GlobalKey();
  // What of the canvas is on screen.
  final GlobalKey _viewport = GlobalKey();

  final FocusNode _focus = FocusNode();
  final ScrollController _vertical = ScrollController();
  final ScrollController _horizontal = ScrollController();

  BitmapDocument get _doc => widget.document;

  /// The sprites on this bitmap, when it is a classic skin's.
  List<ClassicSprite> get _onSheet {
    final name = widget.path.split("/").last.toLowerCase();
    final dot = name.lastIndexOf(".");
    final stem = dot < 0 ? name : name.substring(0, dot);
    if (widget.regions.isNotEmpty) return widget.regions;
    return [
      for (final s in classicSprites)
        if (s.sheet == stem &&
            s.x + s.w <= _doc.width &&
            s.y + s.h <= _doc.height)
          s,
    ];
  }

  (int, int) _at(Offset position) => (
    (position.dx / _zoom).floor().clamp(0, _doc.width - 1),
    (position.dy / _zoom).floor().clamp(0, _doc.height - 1),
  );

  /// The boxes of the part map: the sprites, and on a window's bitmap the
  /// places the player draws over it.
  List<MapPart> get _parts {
    if (!widget.marks.map) return const [];
    final modern = widget.regions.isNotEmpty;
    final path = widget.path.split("/").last.toLowerCase();
    // A cursor may be named like a bitmap.
    if (!classicImageSuffixes.any(path.endsWith)) return const [];
    MapPart part(ClassicSprite s, {bool spot = false}) => (
      area: Rect.fromLTWH(
        s.x.toDouble(),
        s.y.toDouble(),
        s.w.toDouble(),
        s.h.toDouble(),
      ),
      // The bitmap whole needs no name on it.
      name: s.w == _doc.width && s.h == _doc.height
          ? ""
          : (modern ? s.id : partName(s.id)),
      spot: spot,
    );
    return [
      for (final s in _onSheet) part(s),
      if (!modern)
        for (final s in classicSpots(path.substring(0, path.lastIndexOf("."))))
          if (s.x + s.w <= _doc.width && s.y + s.h <= _doc.height)
            part(s, spot: true),
    ];
  }

  // The smallest part under a place of the canvas, by name.
  String? _partAt(Offset? position) {
    if (position == null) return null;
    final at = position / _zoom.toDouble();
    MapPart? found;
    for (final part in _parts) {
      if (part.name.isEmpty || !part.area.contains(at)) continue;
      if (found == null ||
          part.area.size.longestSide * part.area.size.shortestSide <
              found.area.size.longestSide * found.area.size.shortestSide) {
        found = part;
      }
    }
    return found?.name;
  }

  bool get _guidesShown => widget.layout.isOpen("guides");

  // Whether what is drawn snaps to the guides: switched on, or asked for with
  // Ctrl or Cmd.
  bool get _snapping =>
      _guidesShown &&
      (widget.layout.isOn("snap") ||
          HardwareKeyboard.instance.isControlPressed ||
          HardwareKeyboard.instance.isMetaPressed);

  // How close to a guide snaps, in the picture's pixels.
  double get _near => 8 / _zoom;

  // The pixel a tool works at for a place on the canvas. A wide brush puts its
  // edge on a guide, not its middle.
  (int, int) _target(Offset position) {
    if (!_snapping) return _at(position);
    final size =
        _tool == PaintTool.pencil ||
            _tool == PaintTool.brush ||
            _tool == PaintTool.eraser ||
            _tool == PaintTool.line
        ? _paint.brushSize
        : 1;
    int snap(double at, List<int> guides, int length) {
      final guide = guideNear(at, guides, _near);
      final pixel = guide == null
          ? at.floor()
          : at < guide
          ? guide - size + size ~/ 2
          : guide + size ~/ 2;
      return pixel.clamp(0, length - 1);
    }

    final place = position / _zoom.toDouble();
    return (
      snap(place.dx, widget.marks.columns, _doc.width),
      snap(place.dy, widget.marks.rows, _doc.height),
    );
  }

  // The first and last pixel of a shape or selection dragged to [position].
  ((int, int), (int, int)) _spanTo(Offset position) {
    final from = _began / _zoom.toDouble();
    final to = position / _zoom.toDouble();
    if (!_snapping) return (_at(_began), _at(position));
    final (left, right) = guideSpan(
      from.dx,
      to.dx,
      widget.marks.columns,
      _near,
    );
    final (top, bottom) = guideSpan(from.dy, to.dy, widget.marks.rows, _near);
    return (_within(left, top), _within(right, bottom));
  }

  void _mark({List<int>? columns, List<int>? rows, bool? map}) =>
      widget.onMarks?.call(
        SkinMarks(
          columns: columns ?? widget.marks.columns,
          rows: rows ?? widget.marks.rows,
          map: map ?? widget.marks.map,
        ),
      );

  // The place of the pointer across the picture's edges, in its pixels.
  Offset? _onPicture(Offset global) {
    final box = _canvas.currentContext?.findRenderObject() as RenderBox?;
    return box == null ? null : box.globalToLocal(global) / _zoom.toDouble();
  }

  void _dragGuide(Offset global, {required bool level}) {
    final at = _onPicture(global);
    if (at == null) return;
    setState(() => _guide = (level: level, at: level ? at.dy : at.dx));
  }

  // Leaves the dragged guide where it is. Off the picture, or out of what is
  // shown of it, it is gone.
  void _dropGuide([Offset? global]) {
    final guide = _guide;
    final lifted = _lifted;
    _lifted = null;
    if (guide == null) return;
    setState(() => _guide = null);
    final length = guide.level ? _doc.height : _doc.width;
    final slack = 4 / _zoom;
    final view = _viewport.currentContext?.findRenderObject() as RenderBox?;
    final off =
        guide.at < -slack ||
        guide.at > length + slack ||
        (global != null &&
            view != null &&
            !(Offset.zero & view.size).contains(view.globalToLocal(global)));
    final placed = guide.at.round().clamp(0, length);
    final old = guide.level ? widget.marks.rows : widget.marks.columns;
    final next = {
      for (final at in old)
        if (lifted == null || at != lifted.at) at,
      if (!off) placed,
    }.toList()..sort();
    if (!off && !_guidesShown) widget.layout.setOpen("guides", open: true);
    guide.level ? _mark(rows: next) : _mark(columns: next);
  }

  // Takes hold of the guide under the pointer, for the move tool.
  bool _grabGuide(Offset position) {
    if (!_guidesShown || _tool != PaintTool.move) return false;
    final place = position / _zoom.toDouble();
    final column = guideNear(place.dx, widget.marks.columns, 4 / _zoom);
    final row = guideNear(place.dy, widget.marks.rows, 4 / _zoom);
    if (column == null && row == null) return false;
    final level = column == null;
    _lifted = (level: level, at: level ? row! : column);
    setState(
      () => _guide = (level: level, at: level ? place.dy : place.dx),
    );
    return true;
  }

  static const DockableToolbarPlacement _zoomHome = DockableToolbarPlacement(
    offset: Offset(16, 16),
    orientation: DockableToolbarOrientation.horizontal,
    dockEdge: DockableToolbarDockEdge.bottom,
  );

  // Above the bottom layer, erasing clears.
  int get _erased {
    // On a mask, erasing shows the layer again.
    if (_doc.editingMask) return _paint.background;
    return _doc.isPng || _doc.active > 0 ? 0x00000000 : _paint.background;
  }

  // Where the path would close, with the pointer by its first point.
  Offset? _closing() {
    final path = _doc.penPath;
    final hover = _hover;
    if (_tool != PaintTool.pen || path == null || hover == null) return null;
    return _pen.closing(path, _penAt(hover), reach: 8 / _zoom);
  }

  // Where the pointer is for the pen: to the half pixel, off its own too.
  Offset _penAt(Offset position) => Offset(
    (position.dx / _zoom * 2).round() / 2,
    (position.dy / _zoom * 2).round() / 2,
  );

  void _penDown(Offset position) {
    final keys = HardwareKeyboard.instance;
    final path = _doc.penPath ?? const VectorPath([]);
    _penStepped = false;
    _penChanged(
      _pen.press(
        path,
        _penAt(position),
        reach: 8 / _zoom,
        move: keys.isControlPressed || keys.isMetaPressed,
        convert: keys.isAltPressed,
        constrain: keys.isShiftPressed,
      ),
      path,
    );
  }

  // Draws [next] in the place of [path]; a drag is one step to undo.
  void _penChanged(VectorPath next, VectorPath path) {
    if (identical(next, path) || _doc.penLocked) return;
    if (!_penStepped) {
      _doc.beginPathStep();
      _penStepped = true;
    }
    _doc.setPenPath(next);
  }

  // Takes back the point drawn last.
  void _penBack() {
    final path = _doc.penPath;
    if (path == null) return;
    setState(() {
      _penStepped = false;
      _penChanged(_pen.back(path), path);
    });
    widget.onChanged();
  }

  // What the pen's path can be made into.
  void _selectPath() {
    final picked = _doc.pathSelection();
    if (picked == null) return;
    _pen.finish();
    setState(() {
      _before = _selection;
      _pickedBy(picked);
    });
  }

  void _colorPath(VoidCallback draw) {
    _pen.finish();
    _doc.clip = _selection;
    setState(draw);
    _doc.clip = null;
    _paint.used();
    widget.onChanged();
  }

  (BitmapDocument, int, int, int?)? _boundsKey;
  Rect? _boundsFound;

  // Around what is on the layer, or the group picked, while the move tool is
  // out and nothing is selected.
  Rect? _layerBounds() {
    if (_tool != PaintTool.move || _selection != null || _doc.art != null) {
      return null;
    }
    final group = _doc.picks.group;
    final key = (_doc, _doc.revision, _doc.active, group);
    if (key == _boundsKey) return _boundsFound;
    _boundsKey = key;
    final layers = _doc.layers;
    final inGroup =
        group != null &&
        groupsOf(layers[_doc.active]).any((g) => g.id == group);
    var (left, top, right, bottom) = (_doc.width, _doc.height, 0, 0);
    for (final (i, layer) in layers.indexed) {
      final shown = inGroup
          ? groupsOf(layer).any((g) => g.id == group)
          : i == _doc.active;
      if (!shown) continue;
      for (var at = 0; at < layer.pixels.length; at++) {
        if (layer.pixels[at] >>> 24 == 0) continue;
        final (x, y) = (at % _doc.width, at ~/ _doc.width);
        left = min(left, x);
        top = min(top, y);
        right = max(right, x + 1);
        bottom = max(bottom, y + 1);
      }
    }
    return _boundsFound = right <= left
        ? null
        : Rect.fromLTRB(
            left.toDouble(),
            top.toDouble(),
            right.toDouble(),
            bottom.toDouble(),
          );
  }

  // Takes hold of the group picked in the layer list, to move it as one.
  bool _takeGroup() {
    var id = _doc.picks.group;
    if (id != null &&
        !groupsOf(_doc.layers[_doc.active]).any((g) => g.id == id)) {
      id = null;
    }
    // Several layers picked move together, as a group does.
    final picked = _doc.picks.chosen(_doc);
    if (id == null && picked.length < 2) return false;
    final last = _groupMove;
    // Moved again with nothing changed since, it goes from where it began.
    final move =
        last != null &&
            last.document == _doc &&
            last.id == id &&
            (id != null || setEquals(last.members, picked.toSet())) &&
            last.revision == _doc.revision
        ? last
        : id != null
        ? _doc.startGroupMove(id)
        : _doc.startLayersMove(picked);
    // A locked layer holds its group where it is.
    if (move == null) return true;
    _groupMove = move..stepped = false;
    _groupFrom = move.by;
    _draggingGroup = true;
    return true;
  }

  void _dragGroup(Offset at) {
    final move = _groupMove!;
    final by = (at - _began) / _zoom.toDouble();
    final to = (
      _groupFrom.$1 + by.dx.round(),
      _groupFrom.$2 + by.dy.round(),
    );
    if (to == move.by) return;
    setState(
      () => _doc.moveGroup(move, to.$1, to.$2, fill: _paint.background),
    );
  }

  void _down(PointerDownEvent event) {
    if (_pointer != null) {
      if (event.device != _device) return;
      // A device cannot press twice: its release was lost.
      _finish();
    }
    _pointer = event.pointer;
    _device = event.device;
    _focus.requestFocus();
    _began = event.localPosition;
    final (x, y) = _target(event.localPosition);
    _styled = null;
    if (HardwareKeyboard.instance.logicalKeysPressed.contains(
      LogicalKeyboardKey.space,
    )) {
      _panning = true;
      return;
    }
    if (_transform != null) {
      _grabTransform(event.localPosition, x, y);
      return;
    }
    if (_grabGuide(event.localPosition)) return;
    if (_tool == PaintTool.move && _selection == null && _takeGroup()) return;
    // The move tool takes picked pixels with it.
    if (_tool == PaintTool.move && (_selection?.contains(x, y) ?? false)) {
      if (_startTransform()) {
        _moving = true;
        _grabTransform(event.localPosition, x, y);
        return;
      }
    }
    // What draws new pixels leaves shapes be, on a layer above them.
    if (_doc.art != null &&
        !_doc.editingMask &&
        (_tool == PaintTool.pencil ||
            _tool == PaintTool.brush ||
            _tool == PaintTool.line)) {
      _doc.addLayer("");
    }
    if (_tool
        case PaintTool.pencil ||
            PaintTool.brush ||
            PaintTool.line ||
            PaintTool.rectangle ||
            PaintTool.gradient ||
            PaintTool.fill) {
      _paint.used();
    }
    // Brush, line and fill keep to what is selected.
    _doc.clip = switch (_tool) {
      PaintTool.pencil ||
      PaintTool.brush ||
      PaintTool.eraser ||
      PaintTool.line ||
      PaintTool.fill => _selection,
      _ => null,
    };
    setState(() {
      switch (_tool) {
        case PaintTool.pencil || PaintTool.brush || PaintTool.eraser:
          final from = _joinFrom(x, y);
          _doc.beginStep();
          _dab(from.$1, from.$2, x, y);
          _last = (x, y);
        case PaintTool.line:
          final from = _joinFrom(x, y);
          _doc.beginStep();
          _dab(from.$1, from.$2, x, y);
          _from = from;
        case PaintTool.rectangle:
          _from = (x, y);
          _doc.addArt(_shape((x, y), x, y));
        case PaintTool.gradient:
          if (_doc.art is! GradientArt || !_grabHandle(event.localPosition)) {
            _from = (x, y);
            _doc.addArt(_gradient((x, y), x, y));
          }
        case PaintTool.move || PaintTool.direct:
          _grabArt(event.localPosition, x, y);
          // With nothing picked, the move tool takes the whole layer.
          if (_grab == null &&
              _tool == PaintTool.move &&
              _selection == null &&
              _doc.art == null &&
              _startTransform()) {
            _moving = true;
            _grabTransform(event.localPosition, x, y);
          }
        case PaintTool.fill:
          final (x, y) = _at(event.localPosition);
          _doc
            ..beginStep()
            ..fill(
              x,
              y,
              _color,
              tolerance: _paint.tolerance,
              contiguous: _paint.contiguous,
            );
          widget.onChanged();
        case PaintTool.picker:
          final (px, py) = _at(event.localPosition);
          _paint.color = widget.seen?.call()(px, py) ?? _doc.pixel(px, py);
        case PaintTool.hotspot:
          _hotspot = _within(x, y);
        case PaintTool.pen:
          _penDown(event.localPosition);
        case PaintTool.text:
          unawaited(_placeText(x, y));
        case PaintTool.select || PaintTool.selectEllipse:
          _before = _selection;
          _anchor = (x, y);
          _pickedBy(_box(x, y, x, y));
        case PaintTool.lasso:
          _before = _selection;
          _lasso
            ..clear()
            ..add((x, y));
        case PaintTool.wand:
          _before = _selection;
          _pickedBy(
            PixelSelection.masked(
              _doc.width,
              _doc.height,
              Uint8List.fromList([
                for (final picked in _doc.matching(
                  x,
                  y,
                  tolerance: _paint.tolerance,
                  contiguous: _paint.contiguous,
                ))
                  picked * 255,
              ]),
            ),
          );
      }
    });
  }

  void _move(PointerMoveEvent event) {
    if (event.pointer != _pointer) return;
    if (_panning) {
      _pan(event.delta);
      return;
    }
    _hover = event.localPosition;
    if (_guide case final guide?) {
      return _dragGuide(event.position, level: guide.level);
    }
    final (x, y) = _target(event.localPosition);
    final last = _last;
    final anchor = _anchor;
    final from = _from;
    final grab = _grab;
    if (_draggingGroup) {
      _dragGroup(event.localPosition);
    } else if (_pen.holds) {
      final path = _doc.penPath ?? const VectorPath([]);
      setState(
        () => _penChanged(
          _pen.drag(
            path,
            _penAt(event.localPosition),
            constrain: HardwareKeyboard.instance.isShiftPressed,
          ),
          path,
        ),
      );
    } else if (_hotspot != null) {
      setState(() => _hotspot = _within(x, y));
    } else if (grab != null) {
      _drag(grab, event.localPosition);
    } else if (from != null) {
      setState(() {
        switch (_tool) {
          case PaintTool.rectangle:
            final (first, end) = _spanTo(event.localPosition);
            _doc.setArt(_shape(first, end.$1, end.$2));
          case PaintTool.gradient:
            _doc.setArt(_gradient(from, x, y));
          default:
            _doc.revertStep();
            _dab(from.$1, from.$2, x, y);
        }
      });
    } else if (last != null) {
      setState(() => _dab(last.$1, last.$2, x, y));
      _last = (x, y);
    } else if (anchor != null) {
      final (first, end) = _spanTo(event.localPosition);
      setState(() => _pickedBy(_box(first.$1, first.$2, end.$1, end.$2)));
    } else if (_lasso.isNotEmpty && _lasso.last != (x, y)) {
      setState(() => _lasso.add((x, y)));
    }
  }

  // Where a press at the pixel draws from: with Shift, the brush's last place.
  (int, int) _joinFrom(int x, int y) =>
      (HardwareKeyboard.instance.isShiftPressed ? _lineEnd : null) ?? (x, y);

  // Draws with the brush from one pixel to the other.
  void _dab(int x1, int y1, int x2, int y2) {
    _lineEnd = (x2, y2);
    final color = _tool == PaintTool.eraser ? _erased : _color;
    // The same stroke again, across the middle, for each mirror.
    for (final across in [false, if (_paint.mirrorX) true]) {
      for (final down in [false, if (_paint.mirrorY) true]) {
        int x(int x) => across ? _doc.width - 1 - x : x;
        int y(int y) => down ? _doc.height - 1 - y : y;
        _doc.line(
          x(x1),
          y(y1),
          x(x2),
          y(y2),
          color,
          size: _paint.brushSize,
          round: _paint.brushRound,
          hardness: _paint.brushHardness / 100,
          smooth: _tool == PaintTool.brush,
        );
      }
    }
  }

  PixelSelection _box(int x1, int y1, int x2, int y2) {
    final rect = PixelRect.between(x1, y1, x2, y2);
    return _tool == PaintTool.selectEllipse
        ? PixelSelection.ellipse(_doc.width, _doc.height, rect)
        : PixelSelection.rect(_doc.width, _doc.height, rect);
  }

  // Shift adds what was just picked to the selection there was, and Alt takes
  // it away.
  void _pickedBy(PixelSelection drawn) {
    final keys = HardwareKeyboard.instance;
    final (shift, alt) = (keys.isShiftPressed, keys.isAltPressed);
    final before = _before;
    final picked = drawn.feathered(_paint.feather.toDouble());
    if (before != null && (shift || alt)) {
      _selection = picked == null
          ? before
          : before.combine(
              picked,
              remove: alt && !shift,
              intersect: alt && shift,
            );
    } else {
      _selection = picked;
    }
    _sprite = null;
    _march();
  }

  // The ants walk while there is a selection.
  void _march() {
    if (_selection == null || MediaQuery.disableAnimationsOf(context)) {
      _walk?.cancel();
      _walk = null;
    } else {
      _walk ??= Timer.periodic(
        const Duration(milliseconds: 80),
        (_) => _ants.value++,
      );
    }
  }

  // Clears the selected pixels.
  void _delete() {
    final selection = _selection;
    if (selection == null) return;
    _keepTransform();
    setState(() {
      _doc
        ..beginStep()
        ..erase(selection, _erased);
    });
    widget.onChanged();
  }

  (int, int) _within(int x, int y) =>
      (x.clamp(0, _doc.width - 1), y.clamp(0, _doc.height - 1));

  // The shape dragged from one pixel to another. Shift keeps it as wide as it
  // is tall, and Alt draws it out from its middle.
  ShapeArt _shape((int, int) from, int x, int y) {
    final keys = HardwareKeyboard.instance;
    var (fx, fy) = from;
    var (tx, ty) = (x, y);
    if (keys.isShiftPressed) {
      final side = max((x - fx).abs(), (y - fy).abs());
      tx = fx + (x < fx ? -side : side);
      ty = fy + (y < fy ? -side : side);
    }
    if (keys.isAltPressed) (fx, fy) = (2 * fx - tx, 2 * fy - ty);
    final box = PixelRect.between(fx, fy, tx, ty);
    return ShapeArt.box(
      _paint.shape,
      Rect.fromLTWH(
        box.left.toDouble(),
        box.top.toDouble(),
        box.width.toDouble(),
        box.height.toDouble(),
      ),
      stroke: _color,
      fill: _paint.filled ? _paint.background : 0,
      width: _paint.brushSize,
    );
  }

  // Over the selection, where there is one.
  GradientArt _gradient((int, int) from, int x, int y) => GradientArt(
    from: Offset(from.$1 + 0.5, from.$2 + 0.5),
    to: Offset(x + 0.5, y + 0.5),
    start: _color,
    end: _paint.background,
    radial: _paint.radial,
    within: _selection,
  );

  // The handles of the active layer's art, for the tool in hand.
  List<Offset> get _handles {
    if (_transform case final transform?) return transform.frame.corners;
    if (!_tool.arranges && _tool != PaintTool.gradient) return const [];
    return switch (_doc.art) {
      final ShapeArt shape when _tool == PaintTool.move => shape.corners,
      final ShapeArt shape when _tool == PaintTool.direct => shape.points,
      final GradientArt gradient => gradient.points,
      _ => const [],
    };
  }

  // Where the turned box's turning handle is on the canvas: out from the
  // middle of its top edge.
  Offset? get _knob {
    final art = _boxed;
    if (art == null) return null;
    final [topLeft, topRight, ...] = art.corners;
    final top = (topLeft + topRight) / 2 * _zoom.toDouble();
    final out = top - art.center * _zoom.toDouble();
    return out.distance == 0
        ? top - const Offset(0, _reach)
        : top + out / out.distance * _reach;
  }

  static const double _reach = 20;

  // What has a box around it to be stretched and turned by.
  ShapeArt? get _boxed {
    if (_transform case final transform?) return transform.frame;
    final art = _doc.art;
    return _tool == PaintTool.move && art is ShapeArt && !_doc.locked
        ? art
        : null;
  }

  // Starts moving or transforming the picked pixels, or all of the layer's.
  bool _startTransform() {
    _tookAll = _selection == null;
    // The whole layer moved again, with nothing changed since, is moved from
    // what was lifted the first time, so that what went past the edge is back.
    final whole = _whole;
    if (_tookAll &&
        whole != null &&
        whole.document == _doc &&
        whole.revision == _doc.revision &&
        identical(_wholeLeft, _doc.layers[_doc.active].pixels)) {
      _transform = whole..started = false;
      _transformTool = _tool;
      _vertex = null;
      return true;
    }
    final transform = PixelTransform.of(
      _doc,
      _selection ??
          PixelSelection.rect(
            _doc.width,
            _doc.height,
            PixelRect(0, 0, _doc.width, _doc.height),
          ),
      erased: _erased,
    );
    if (transform == null) return false;
    _transform = transform;
    _transformTool = _tool;
    _vertex = null;
    return true;
  }

  void _freeTransform() {
    // A shape or gradient has its box with the move tool.
    if (_doc.art != null) {
      _paint.tool = PaintTool.move;
    } else if (_transform == null) {
      setState(_startTransform);
    }
  }

  // Keeps the pixels where the transform has them.
  void _keepTransform() {
    final transform = _transform;
    _transform = null;
    _moving = false;
    _placing = false;
    if (transform == null) return;
    _whole = null;
    if (!_tookAll) return;
    // Nothing was selected before, and nothing is now.
    _selection = null;
    _march();
    if (transform.started) {
      _whole = transform;
      _wholeLeft = _doc.layers[_doc.active].pixels;
    }
  }

  // Puts them back as they were.
  void _dropTransform() {
    final transform = _transform;
    if (transform == null) return;
    // Escape while placing takes the layer back too, as if it was never placed.
    final placing = _placing;
    setState(() {
      _keepTransform();
      _whole = null;
      _selection = _tookAll ? null : transform.source;
      if (placing) {
        if (transform.started) _doc.forgetStep();
        // With other edits since, only the placed layer goes.
        if (_editedBeside) {
          _doc.removeLayers([_doc.active]);
        } else {
          _doc.forgetStep();
        }
      } else if (transform.started) {
        _doc.undo();
      }
    });
    _march();
    if (transform.started || placing) widget.onChanged();
  }

  // A corner stretches, beside a corner or the knob turns, inside moves.
  void _grabTransform(Offset at, int x, int y) {
    final frame = _transform!.frame;
    // The move tool only moves, however small what it moves is.
    if (_moving) {
      _grab = _Grab(null, frame, at);
      return;
    }
    if (_nearest(frame.corners, at) case final i?) {
      _grab = _Grab(i, frame, at);
      return;
    }
    if (_grabTurn(at)) return;
    if (_selection?.contains(x, y) ?? false) {
      _grab = _Grab(null, frame, at);
    }
  }

  // Ctrl or Cmd with A, D, Shift I, X and T.
  void _selectAll() => _select(
    PixelSelection.rect(
      _doc.width,
      _doc.height,
      PixelRect(0, 0, _doc.width, _doc.height),
    ),
  );

  void _deselect() => _select(null);

  void _invert() => _select(
    _selection == null
        ? PixelSelection.rect(
            _doc.width,
            _doc.height,
            PixelRect(0, 0, _doc.width, _doc.height),
          )
        : _selection!.inverted,
  );

  // Softens the selection's edge, as its radius is slid.
  Future<void> _featherSelection() async {
    final before = _selection;
    if (before == null) return;
    _keepTransform();
    final l10n = SkinStudioLocalizations.of(context);
    const radius = 5;
    void show(List<int> values) => _select(
      before.feathered(values.single.toDouble()) ?? before,
    );
    show([radius]);
    final keep = await showAdjustDialog(
      context,
      title: l10n.skinStudioFeather,
      settings: [
        AdjustSetting(
          l10n.skinStudioFeatherRadius,
          min: 0,
          max: PaintState.maxFeather,
          at: radius,
        ),
      ],
      onPreview: show,
      confirm: l10n.skinStudioApply,
      cancel: l10n.skinStudioCancel,
    );
    if (mounted && !keep) _select(before);
  }

  void _select(PixelSelection? selection) {
    _keepTransform();
    setState(() {
      _selection = selection;
      _sprite = null;
    });
    _march();
  }

  // Shows a change to the picked pixels, or to all of the layer's, as its
  // settings move, and keeps or drops it as one step.
  Future<void> _adjust(
    String title,
    List<AdjustSetting> settings,
    int Function(int color, List<int> values) change,
  ) async {
    if (_doc.locked) return;
    _keepTransform();
    final l10n = SkinStudioLocalizations.of(context);
    final document = _doc;
    final selection = _selection;
    document.beginStep();
    var revision = document.revision;
    var changed = false;
    void show(List<int> values) {
      // Changed from elsewhere, there is nothing left to work from.
      if (!mounted || document.revision != revision) return;
      setState(() {
        document.revertStep();
        changed = false;
        for (var y = 0; y < document.height; y++) {
          for (var x = 0; x < document.width; x++) {
            final coverage = selection?.coverage(x, y) ?? 255;
            if (coverage == 0) continue;
            final was = document.layerPixel(x, y);
            final now = BitmapDocument.weigh(
              was,
              change(was, values),
              coverage,
            );
            if (now == was) continue;
            document.setPixel(x, y, now);
            changed = true;
          }
        }
      });
      revision = document.revision;
    }

    show([for (final setting in settings) setting.at]);
    final keep = await showAdjustDialog(
      context,
      title: title,
      settings: settings,
      onPreview: show,
      confirm: l10n.skinStudioApply,
      cancel: l10n.skinStudioCancel,
    );
    if (!mounted || document.revision != revision) return;
    if (keep && changed) return widget.onChanged();
    setState(document.undo);
  }

  Future<void> _hueSaturation() {
    final l10n = SkinStudioLocalizations.of(context);
    return _adjust(
      l10n.skinStudioHueSaturation,
      [
        AdjustSetting(l10n.skinStudioHue, min: -180, max: 180),
        AdjustSetting(l10n.skinStudioSaturation),
        AdjustSetting(l10n.skinStudioLightness),
      ],
      // A clear pixel has no color to change.
      (color, values) => color >>> 24 == 0
          ? color
          : shiftColor(
              color,
              hue: values[0].toDouble(),
              saturation: values[1] / 100,
              lightness: values[2] / 100,
            ),
    );
  }

  // The foreground color, wherever it is, becomes the background color.
  Future<void> _replaceColor() {
    final l10n = SkinStudioLocalizations.of(context);
    final from = _color, to = _paint.background;
    return _adjust(
      l10n.skinStudioReplaceColor,
      [AdjustSetting(l10n.skinStudioColorRange, min: 0, max: 255)],
      (color, values) => colorsMatch(color, from, values[0]) ? to : color,
    );
  }

  // Changes the size of the picture, or takes a change to it back, and moves
  // the guides along with it.
  void _reshape(VoidCallback change) {
    final (width, height, origin) = (_doc.width, _doc.height, _doc.origin);
    setState(change);
    if (width == _doc.width && height == _doc.height && origin == _doc.origin) {
      return;
    }
    _selection = null;
    _sprite = null;
    _lineEnd = null;
    _march();
    final dx = _doc.origin.$1 - origin.$1, dy = _doc.origin.$2 - origin.$2;
    _mark(
      columns: [
        for (final at in widget.marks.columns)
          if (at + dx >= 0 && at + dx <= _doc.width) at + dx,
      ],
      rows: [
        for (final at in widget.marks.rows)
          if (at + dy >= 0 && at + dy <= _doc.height) at + dy,
      ],
    );
  }

  Future<void> _resizeCanvas() async {
    final document = _doc;
    final asked = await askCanvasSize(
      context,
      width: document.width,
      height: document.height,
    );
    if (asked == null || !mounted || document != _doc) return;
    _keepTransform();
    final revision = document.revision;
    _reshape(
      () => document.resizeCanvas(
        asked.width,
        asked.height,
        dx: (asked.width - document.width) * asked.column ~/ 2,
        dy: (asked.height - document.height) * asked.row ~/ 2,
        fill: _paint.background,
      ),
    );
    if (document.revision != revision) widget.onChanged();
  }

  // Asks for words, and puts them on a layer of their own with their top left
  // corner at the pixel, in the foreground color.
  Future<void> _placeText(int x, int y) async {
    final l10n = SkinStudioLocalizations.of(context);
    final document = _doc;
    final color = _color;
    final asked = await askText(
      context,
      title: l10n.skinStudioToolText,
      body: l10n.skinStudioText,
      sizeLabel: l10n.skinStudioTextSize,
      confirm: l10n.skinStudioApply,
      cancel: l10n.skinStudioCancel,
    );
    if (asked == null || !mounted) return;
    final (words, size) = asked;
    final pixels = await textPixels(
      words,
      size: size,
      color: color,
      width: document.width,
      height: document.height,
      at: (x, y),
    );
    if (!mounted) return;
    setState(() => document.addPixels(pixels, words));
    widget.onChanged();
  }

  void _cut() {
    _keepTransform();
    if (_selection != null) {
      _copy();
      _delete();
      return;
    }
    if (!_canCutLayers) return;
    _copy();
    final (:layers, :group) = _copiedLayers();
    setState(() {
      group == null ? _doc.removeLayers(layers) : _doc.removeGroup(group);
      _doc.picks.group = null;
    });
    widget.onChanged();
  }

  void _pan(Offset by) {
    for (final (scroll, delta) in [
      (_horizontal, by.dx),
      (_vertical, by.dy),
    ]) {
      if (!scroll.hasClients) continue;
      final at = scroll.position;
      scroll.jumpTo(
        (at.pixels - delta).clamp(at.minScrollExtent, at.maxScrollExtent),
      );
    }
  }

  // Takes hold of the turning handle, or of the air just outside a corner.
  bool _grabTurn(Offset at) {
    final art = _boxed;
    final knob = _knob;
    if (art == null || knob == null) return false;
    final z = _zoom.toDouble();
    final middle = art.center * z;
    final beside = art.corners.any((corner) {
      final there = corner * z;
      return (there - at).distance <= _reach &&
          (at - middle).distance > (there - middle).distance;
    });
    if ((knob - at).distance > 8 && !beside) return false;
    _grab = _Grab(null, art, at, turning: true);
    return true;
  }

  // Takes hold of the handle at the place on the canvas, if there is one.
  bool _grabHandle(Offset at) {
    final i = _nearest(_handles, at);
    if (i == null) return false;
    _grab = _Grab(i, _doc.art!, at);
    if (_tool == PaintTool.direct) _vertex = i;
    return true;
  }

  // The handle within reach of the place on the canvas, the closest of them
  // where they crowd.
  int? _nearest(List<Offset> handles, Offset at) {
    int? found;
    var reach = 7.0;
    for (final (i, handle) in handles.indexed) {
      final distance = (handle * _zoom.toDouble() - at).distance;
      if (distance <= reach) (found, reach) = (i, distance);
    }
    return found;
  }

  // A handle of the art picked before, or the art under the pointer.
  void _grabArt(Offset at, int x, int y) {
    if (_grabHandle(at) || _grabTurn(at)) return;
    final layer = _doc.artAt(x, y);
    if (layer == null) return;
    if (layer != _doc.active) {
      _vertex = null;
      _doc.active = layer;
      widget.commands?.refresh();
    }
    _grab = _Grab(null, _doc.art!, at);
  }

  void _drag(_Grab grab, Offset at) {
    final by = (at - grab.from) / _zoom.toDouble();
    if (by == Offset.zero && !grab.stepped) return;
    final transform = _transform;
    if (!grab.stepped) {
      grab.stepped = true;
      if (transform == null) {
        _doc.beginArtStep();
        final layer = _doc.layers[_doc.active];
        grab
          ..mask = layer.mask
          ..vector = layer.vector;
      }
    }
    void put(LayerArt art) {
      if (transform == null) {
        _doc.setArt(art);
        // Linked masks go with the whole of it, not with one of its points.
        if (grab.turning ||
            grab.handle == null ||
            (grab.art is ShapeArt && _tool == PaintTool.move)) {
          _doc.carryMasks(
            grab.mask,
            grab.vector,
            to: _carried(grab.art, art),
            from: _carried(art, grab.art),
          );
        }
      } else {
        _selection = transform.apply(art as ShapeArt);
        _march();
      }
    }

    final art = grab.art;
    final handle = grab.handle;
    if (grab.turning && art is ShapeArt) {
      final middle = art.center * _zoom.toDouble();
      var by = (at - middle).direction - (grab.from - middle).direction;
      // Shift turns in steps of 15 degrees.
      if (HardwareKeyboard.instance.isShiftPressed) {
        const step = pi / 12;
        by = ((art.angle + by) / step).roundToDouble() * step - art.angle;
      }
      setState(() => put(art.rotated(by)));
      return;
    }
    // Whole pixels, so that edges stay where they can be drawn.
    var whole = Offset(by.dx.roundToDouble(), by.dy.roundToDouble());
    if (_snapping) whole += _pull(art, handle, whole);
    setState(() {
      if (handle == null) {
        put(art.moved(whole));
      } else if (art is ShapeArt &&
          (_tool == PaintTool.move || transform != null)) {
        put(art.stretched(handle, art.corners[handle] + whole));
      } else {
        put(art.withPoint(handle, art.points[handle] + whole));
      }
    });
  }

  // What more to move [art] by to put an edge of it, or the handle dragged,
  // on a guide.
  Offset _pull(LayerArt art, int? handle, Offset by) {
    final points =
        art is ShapeArt &&
            (handle == null || _tool == PaintTool.move || _transform != null)
        ? art.corners
        : art.points;
    final moved = [
      for (final point in handle == null ? points : [points[handle]])
        point + by,
    ];
    return Offset(
      guidePull([for (final p in moved) p.dx], widget.marks.columns, _near),
      guidePull([for (final p in moved) p.dy], widget.marks.rows, _near),
    );
  }

  // Gives the shape or gradient picked the color or setting just changed.
  void _restyle() {
    if (_transform != null && _tool != _transformTool) _keepTransform();
    final before = _settings;
    final now = _settings = _seen();
    if (now == before || (!_tool.arranges && _tool != PaintTool.gradient)) {
      return;
    }
    final art = _doc.art;
    final (color, background, width, filled, radial) = now;
    final next = switch (art) {
      final ShapeArt shape => shape.copyWith(
        stroke: color != before.$1 ? color : null,
        width: width != before.$3 ? width : null,
        fill: filled != before.$4
            ? (filled ? background : 0)
            : background != before.$2 && shape.fill != 0
            ? background
            : null,
      ),
      final GradientArt gradient => gradient.copyWith(
        start: color != before.$1 ? color : null,
        end: background != before.$2 ? background : null,
        radial: radial != before.$5 ? radial : null,
      ),
      null => null,
    };
    if (next != null) _apply(next);
  }

  // Changes the art picked. Changes one after another, as a color dragged on
  // the wheel makes, are undone at once.
  void _apply(LayerArt art) {
    if (_styled != _doc.revision) _doc.beginArtStep();
    _doc.setArt(art);
    _styled = _doc.revision;
    widget.onChanged();
  }

  (int, int, int, bool, bool) _seen() => (
    _paint.color,
    _paint.background,
    _paint.brushSize,
    _paint.filled,
    _paint.radial,
  );

  // Rounds the corner the direct select tool picked, or all of them.
  void _round(double by) {
    final art = _doc.art;
    if (art is! ShapeArt) return;
    final one = _tool == PaintTool.direct ? _vertex : null;
    setState(
      () => _apply(
        art.copyWith(
          radii: [
            for (final (i, radius) in art.radii.indexed)
              one == null || one == i ? max(0.0, radius + by) : radius,
          ],
        ),
      ),
    );
  }

  // Whether there are parts to outline and name.
  bool get _hasParts =>
      _onSheet.isNotEmpty ||
      classicSpots(
        widget.path.split("/").last.split(".").first.toLowerCase(),
      ).isNotEmpty;

  CommandStates _commandStates() {
    CommandState run(VoidCallback run, {bool when = true, bool? checked}) =>
        CommandState(when ? run : null, checked: checked);
    final selected = _selection != null;
    final marks = widget.marks;
    return {
      StudioCommandId.undo: run(
        _undo,
        when: _transform != null || _doc.canUndo,
      ),
      StudioCommandId.redo: run(_redo, when: _doc.canRedo),
      StudioCommandId.cut: run(_cut, when: selected || _canCutLayers),
      StudioCommandId.copy: run(_copy),
      StudioCommandId.paste: run(_paste, when: widget.clipboard != null),
      StudioCommandId.delete: run(
        _clear,
        when: selected || (_tool.arranges && _doc.art != null),
      ),
      StudioCommandId.selectAll: run(_selectAll),
      StudioCommandId.deselect: run(_deselect, when: selected),
      StudioCommandId.invert: run(_invert),
      StudioCommandId.feather: run(
        () => unawaited(_featherSelection()),
        when: selected,
      ),
      // One layer, or what is selected of it, is transformed at a time.
      StudioCommandId.transform: run(
        _freeTransform,
        when:
            !_doc.locked &&
            (_selection != null || _doc.picks.chosen(_doc).length < 2),
      ),
      if (widget.pickPicture != null)
        StudioCommandId.placeImage: run(() => unawaited(_place())),
      // A cursor's frames are all of one size.
      if (widget.onHotspot == null && !widget.fixedSize)
        StudioCommandId.canvasSize: run(() => unawaited(_resizeCanvas())),
      StudioCommandId.hueSaturation: run(
        () => unawaited(_hueSaturation()),
        when: !_doc.locked,
      ),
      StudioCommandId.replaceColor: run(
        () => unawaited(_replaceColor()),
        when: !_doc.locked,
      ),
      StudioCommandId.showInXml: run(
        () => widget.onShowSource!(_sprite!),
        when: widget.onShowSource != null && _sprite != null,
      ),
      StudioCommandId.zoomIn: run(
        () => _zoomBy(1),
        when: _zoom < BitmapEditor.maxZoom,
      ),
      StudioCommandId.zoomOut: run(() => _zoomBy(-1), when: _zoom > 1),
      StudioCommandId.zoomFit: run(_fit),
      StudioCommandId.grid: run(
        () => setState(() => _grid = !_grid),
        checked: _grid,
      ),
      if (_hasParts)
        StudioCommandId.partMap: run(
          () => _mark(map: !marks.map),
          checked: marks.map,
        ),
      StudioCommandId.rulers: run(
        () => _toggle("rulers"),
        checked: widget.layout.isOpen("rulers"),
      ),
      StudioCommandId.guides: run(
        () => _toggle("guides"),
        checked: _guidesShown,
      ),
      StudioCommandId.snap: run(
        () => widget.layout.setOn("snap", on: !widget.layout.isOn("snap")),
        checked: widget.layout.isOn("snap"),
      ),
      StudioCommandId.clearGuides: run(
        () => _mark(columns: const [], rows: const []),
        when: marks.columns.isNotEmpty || marks.rows.isNotEmpty,
      ),
      ...widget.extraCommands,
    };
  }

  // Tells the menus what can be done, once the frame is out.
  void _publish() {
    _doc.picks.selection = _selection;
    final commands = widget.commands;
    if (commands == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || widget.commands != commands) return;
      commands.publish(this, _commandStates());
    });
  }

  // What the Delete key does: clears what is selected, or else takes the
  // picked shape's layer out.
  void _clear() {
    if (_selection != null) {
      _delete();
    } else if (_tool.arranges && _doc.art != null) {
      setState(_doc.removeLayer);
      widget.onChanged();
    }
  }

  void _toggle(String id) =>
      widget.layout.setOpen(id, open: !widget.layout.isOpen(id));

  // The other tools of a group, on a long press or right click.
  void _flyout(Offset at, List<FlyoutItem> items) => showFlyout(
    context,
    at: at,
    items: items,
    barrierLabel: SkinStudioLocalizations.of(context).skinStudioClose,
  );

  // The shapes say what they are by their pictures.
  List<FlyoutItem> _shapeItems(SkinStudioLocalizations l10n) => [
    for (final kind in ShapeKind.values)
      FlyoutItem(
        icon: PlatformGlyph(_shapeIcon(kind), size: 22),
        label: _shapeName(l10n, kind),
        selected: kind == _paint.shape,
        pictureOnly: true,
        onChosen: () => _paint
          ..shape = kind
          ..tool = PaintTool.rectangle,
      ),
    FlyoutItem(
      icon: const PlatformGlyph(Icons.horizontal_rule, size: 22),
      label: l10n.skinStudioToolLine,
      shortcut: _keyOf(PaintTool.line),
      selected: _paint.shapeTool == PaintTool.line,
      pictureOnly: true,
      onChosen: () => _paint.tool = PaintTool.line,
    ),
  ];

  // The letter that picks the tool; null for one without.
  static String? _keyOf(PaintTool tool) => _toolKeys.entries
      .where((e) => e.value.contains(tool))
      .firstOrNull
      ?.key
      .keyLabel;

  static const List<PaintTool> _marqueeTools = [
    PaintTool.select,
    PaintTool.selectEllipse,
  ];

  static IconData _selectIcon(PaintTool tool) => switch (tool) {
    PaintTool.selectEllipse => Icons.lens_outlined,
    PaintTool.lasso => Icons.gesture,
    PaintTool.wand => Icons.auto_fix_high,
    _ => Icons.highlight_alt,
  };

  static String _selectName(SkinStudioLocalizations l10n, PaintTool tool) =>
      switch (tool) {
        PaintTool.selectEllipse => l10n.skinStudioToolSelectEllipse,
        PaintTool.lasso => l10n.skinStudioToolLasso,
        PaintTool.wand => l10n.skinStudioToolWand,
        _ => l10n.skinStudioToolSelect,
      };

  List<FlyoutItem> _strokeItems(SkinStudioLocalizations l10n) => [
    for (final (tool, label) in [
      (PaintTool.brush, l10n.skinStudioToolBrush),
      (PaintTool.pencil, l10n.skinStudioToolPencil),
    ])
      FlyoutItem(
        icon: ToolIcon(tool),
        label: label,
        shortcut: _keyOf(tool),
        selected: tool == _paint.strokeTool,
        onChosen: () => _paint.tool = tool,
      ),
  ];

  List<FlyoutItem> _marqueeItems(SkinStudioLocalizations l10n) => [
    for (final tool in _marqueeTools)
      FlyoutItem(
        icon: ToolIcon(tool),
        label: _selectName(l10n, tool),
        shortcut: _keyOf(tool),
        selected: tool == _paint.marqueeTool,
        onChosen: () => _paint.tool = tool,
      ),
  ];

  List<FlyoutItem> _fillItems(SkinStudioLocalizations l10n) => [
    for (final (tool, icon, label) in [
      (PaintTool.gradient, Icons.gradient, l10n.skinStudioToolGradient),
      (PaintTool.fill, Icons.format_color_fill, l10n.skinStudioToolFill),
    ])
      FlyoutItem(
        icon: PlatformGlyph(icon, size: 18),
        label: label,
        shortcut: _keyOf(tool),
        selected: tool == _paint.fillTool,
        onChosen: () => _paint.tool = tool,
      ),
  ];

  static String _shapeName(SkinStudioLocalizations l10n, ShapeKind kind) =>
      switch (kind) {
        ShapeKind.rectangle => l10n.skinStudioToolRectangle,
        ShapeKind.roundedRectangle => l10n.skinStudioShapeRounded,
        ShapeKind.ellipse => l10n.skinStudioShapeEllipse,
        ShapeKind.triangle => l10n.skinStudioShapeTriangle,
        ShapeKind.hexagon => l10n.skinStudioShapeHexagon,
      };

  static IconData _shapeIcon(ShapeKind kind) => switch (kind) {
    ShapeKind.rectangle => Icons.crop_square,
    ShapeKind.roundedRectangle => Icons.rounded_corner,
    ShapeKind.ellipse => Icons.circle_outlined,
    ShapeKind.triangle => Icons.change_history,
    ShapeKind.hexagon => Icons.hexagon_outlined,
  };

  // Photoshop's keys for the tools: each picks its group's last used one, and
  // with Shift the next of the group.
  static final Map<LogicalKeyboardKey, List<PaintTool>> _toolKeys = {
    LogicalKeyboardKey.keyV: [PaintTool.move],
    LogicalKeyboardKey.keyA: [PaintTool.direct],
    LogicalKeyboardKey.keyM: [PaintTool.select, PaintTool.selectEllipse],
    LogicalKeyboardKey.keyL: [PaintTool.lasso],
    LogicalKeyboardKey.keyW: [PaintTool.wand],
    LogicalKeyboardKey.keyI: [PaintTool.picker],
    LogicalKeyboardKey.keyB: [PaintTool.brush, PaintTool.pencil],
    LogicalKeyboardKey.keyE: [PaintTool.eraser],
    LogicalKeyboardKey.keyG: [PaintTool.gradient, PaintTool.fill],
    LogicalKeyboardKey.keyT: [PaintTool.text],
    LogicalKeyboardKey.keyP: [PaintTool.pen],
    LogicalKeyboardKey.keyU: [PaintTool.rectangle, PaintTool.line],
  };

  void _pickTool(List<PaintTool> group) {
    final at = group.indexOf(_tool);
    if (at >= 0 && HardwareKeyboard.instance.isShiftPressed) {
      _paint.tool = group[(at + 1) % group.length];
    } else if (at < 0) {
      _paint.tool = switch (group.first) {
        PaintTool.brush => _paint.strokeTool,
        PaintTool.select => _paint.marqueeTool,
        PaintTool.gradient => _paint.fillTool,
        PaintTool.rectangle => _paint.shapeTool,
        final only => only,
      };
    }
  }

  // X swaps the colors and D brings back black and white, as long as nothing
  // is being typed into.
  KeyEventResult _key(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent ||
        !node.hasPrimaryFocus ||
        HardwareKeyboard.instance.isControlPressed ||
        HardwareKeyboard.instance.isMetaPressed) {
      return KeyEventResult.ignored;
    }
    // Space drags the view about, and Enter and Escape end a transform.
    if (event.logicalKey == LogicalKeyboardKey.space) {
      return KeyEventResult.handled;
    }
    if (_transform != null) {
      if (event.logicalKey == LogicalKeyboardKey.enter) {
        setState(_keepTransform);
        return KeyEventResult.handled;
      }
      if (event.logicalKey == LogicalKeyboardKey.escape) {
        _dropTransform();
        return KeyEventResult.handled;
      }
    }
    if (_tool == PaintTool.pen) {
      if (_pen.drawing != null &&
          (event.logicalKey == LogicalKeyboardKey.enter ||
              event.logicalKey == LogicalKeyboardKey.escape)) {
        setState(_pen.finish);
        return KeyEventResult.handled;
      }
      if (event.logicalKey == LogicalKeyboardKey.delete ||
          event.logicalKey == LogicalKeyboardKey.backspace) {
        _penBack();
        return KeyEventResult.handled;
      }
    }
    // With Shift the brackets give braces, and soften and harden the brush.
    final shift = HardwareKeyboard.instance.isShiftPressed;
    final smaller =
        event.logicalKey == LogicalKeyboardKey.bracketLeft ||
        event.logicalKey == LogicalKeyboardKey.braceLeft;
    final larger =
        event.logicalKey == LogicalKeyboardKey.bracketRight ||
        event.logicalKey == LogicalKeyboardKey.braceRight;
    if (event.logicalKey == LogicalKeyboardKey.backslash) {
      setState(
        () => _doc.maskView = _doc.picks.view == MaskView.overlay
            ? MaskView.picture
            : MaskView.overlay,
      );
    } else if (_toolKeys[event.logicalKey] case final group?) {
      _pickTool(group);
    } else if ((smaller || larger) && shift) {
      _paint.brushHardness += larger ? 25 : -25;
    } else if (smaller) {
      _paint.brushSize--;
    } else if (larger) {
      _paint.brushSize++;
    } else if ((event.logicalKey == LogicalKeyboardKey.delete ||
            event.logicalKey == LogicalKeyboardKey.backspace) &&
        (_selection != null || (_tool.arranges && _doc.art != null))) {
      _clear();
    } else if (event.logicalKey == LogicalKeyboardKey.escape &&
        _selection != null) {
      setState(() => _selection = null);
      _march();
    } else if (event.logicalKey == LogicalKeyboardKey.keyX) {
      _paint.swap();
    } else if (event.logicalKey == LogicalKeyboardKey.keyD) {
      _paint.reset();
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  // What of the picture the canvas shows, told after it is laid out.
  void _report() {
    final view = widget.view;
    if (view == null) return;
    view.pan = _panTo;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || widget.view != view) return;
      final left = _horizontal.hasClients ? _horizontal.offset : 0.0;
      final top = _vertical.hasClients ? _vertical.offset : 0.0;
      view.visible = Rect.fromLTWH(
        left / _zoom,
        top / _zoom,
        min(_room.width / _zoom, _doc.width.toDouble()),
        min(_room.height / _zoom, _doc.height.toDouble()),
      );
    });
  }

  void _panTo(Offset pixel) {
    for (final (controller, to) in [
      (_horizontal, pixel.dx * _zoom - _room.width / 2),
      (_vertical, pixel.dy * _zoom - _room.height / 2),
    ]) {
      if (controller.hasClients) {
        controller.jumpTo(to.clamp(0.0, controller.position.maxScrollExtent));
      }
    }
  }

  void _repaint() => setState(_restyle);

  // The Layer menu goes by the layers picked in the list.
  void _relayout() => setState(() {});

  // Whether the transform under way took the whole layer, and the one kept
  // last that did, with the pixels it left.
  bool _tookAll = false;

  // Whether what is transformed is a picture just placed.
  bool _placing = false;

  // The pixels of the layer being placed, and whether the picture was changed
  // beside it since.
  Uint32List? _placed;
  bool _editedBeside = false;
  PixelTransform? _whole;
  Uint32List? _wholeLeft;

  // The group moved last, how far it had gone when the drag under way began,
  // and whether there is one.
  GroupMove? _groupMove;
  (int, int) _groupFrom = (0, 0);
  bool _draggingGroup = false;

  // What the pen holds and draws; and whether its drag has a step to undo.
  final Pen _pen = Pen();
  bool _penStepped = false;

  void _picksChanged() {
    final request = _doc.picks.takeRequest();
    if (request != null) {
      final before = _selection;
      final asked = request.selection;
      _select(
        before == null || !(request.add || request.remove)
            ? asked
            : asked == null
            ? before
            : before.combine(
                asked,
                remove: request.remove && !request.add,
                intersect: request.add && request.remove,
              ),
      );
    }
    setState(() {});
    widget.commands?.refresh();
  }

  @override
  void initState() {
    super.initState();
    _settings = _seen();
    _paint.addListener(_repaint);
    widget.layout.addListener(_relayout);
    widget.document.picks.addListener(_picksChanged);
    _horizontal.addListener(_report);
    _vertical.addListener(_report);
    _showPicked();
  }

  @override
  void didUpdateWidget(BitmapEditor old) {
    super.didUpdateWidget(old);
    if (old.commands != widget.commands) old.commands?.withdraw(this);
    if (old.document != widget.document) {
      old.document.picks.removeListener(_picksChanged);
      widget.document.picks.addListener(_picksChanged);
    }
    if (old.layout != widget.layout) {
      old.layout.removeListener(_relayout);
      widget.layout.addListener(_relayout);
    }
    if (old.paint != widget.paint) {
      old.paint.removeListener(_repaint);
      _paint.addListener(_repaint);
      _settings = _seen();
    }
    // A selection belongs to the picture it was made on.
    if (old.document != widget.document) {
      _lineEnd = null;
      _selection = null;
      _lasso.clear();
      _march();
      _vertex = null;
      _styled = null;
    }
    if (old.picked != widget.picked && widget.picked != _sprite) {
      _showPicked();
    }
  }

  // Selects and scrolls to the part picked elsewhere, once this is laid out.
  void _showPicked() {
    final id = widget.picked;
    if (id == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final sprite = _onSheet.where((s) => s.id == id).firstOrNull;
      if (sprite != null) _jumpTo(sprite);
    });
  }

  // A click with the selection tool picks the smallest part under it.
  void _pickAt(int x, int y) {
    final under = [
      for (final s in _onSheet)
        if (x >= s.x && x < s.x + s.w && y >= s.y && y < s.y + s.h) s,
    ]..sort((a, b) => (a.w * a.h).compareTo(b.w * b.h));
    if (under.isEmpty) return;
    final sprite = under.first;
    setState(() {
      _sprite = sprite.id;
      _selection = _spriteSelection(sprite);
    });
    _march();
    widget.onPick?.call(sprite.id);
  }

  void _up(PointerEvent event) {
    if (event.pointer != _pointer) return;
    _dropGuide(event.position);
    _finish();
  }

  void _finish() {
    _doc.clip = null;
    _pointer = null;
    _panning = false;
    _dropGuide();
    if (_moving) _keepTransform();
    final anchor = _anchor;
    // A click with the rectangle, not a drag, picks the part under it.
    final box = _selection?.bounds;
    if (anchor != null &&
        _tool == PaintTool.select &&
        box == PixelRect(anchor.$1, anchor.$2, 1, 1)) {
      _pickAt(anchor.$1, anchor.$2);
    }
    if (_lasso.isNotEmpty) {
      setState(() {
        _pickedBy(PixelSelection.lasso(_doc.width, _doc.height, _lasso));
        _lasso.clear();
      });
    }
    final grouped = _draggingGroup && _groupMove!.stepped;
    _draggingGroup = false;
    final penned = _penStepped || grouped;
    _pen.release();
    _penStepped = false;
    if (penned || _last != null || _from != null || (_grab?.stepped ?? false)) {
      widget.onChanged();
    }
    _grab = null;
    if (_hotspot case (final x, final y)) {
      widget.onHotspot?.call(x, y);
      _hotspot = null;
    }
    _last = null;
    _from = null;
    _anchor = null;
  }

  void _undo() {
    // Undoing a transform under way drops it.
    if (_transform != null) return _dropTransform();
    if (!_doc.canUndo) return;
    _reshape(_doc.undo);
    if (_tool == PaintTool.pen) _pen.resume(_doc.penPath);
    widget.onChanged();
  }

  void _redo() {
    _keepTransform();
    if (!_doc.canRedo) return;
    _reshape(_doc.redo);
    widget.onChanged();
  }

  // What is selected, or with nothing selected the layers picked, whole.
  void _copy() {
    final selection = _selection;
    final bounds = selection?.bounds;
    if (selection == null || bounds == null) {
      final (:layers, :group) = _copiedLayers();
      final l10n = SkinStudioLocalizations.of(context);
      widget.onCopy(
        _doc.copyLayers(
          layers,
          (layer) => layerName(l10n, layer),
          whole: group,
        ),
      );
    } else {
      final patch = _doc.copy(bounds, coverage: selection.coverage);
      if (patch != null) widget.onCopy(patch);
    }
    setState(() {});
  }

  ({List<int> layers, int? group}) _copiedLayers() {
    final group = _doc.picks.group;
    if (group != null && _doc.groupById(group) != null) {
      return (layers: _doc.membersOf(group), group: group);
    }
    return (layers: _doc.picks.chosen(_doc), group: null);
  }

  // Whether the layers picked can be taken out of the picture.
  bool get _canCutLayers {
    final (:layers, group: _) = _copiedLayers();
    return layers.length < _doc.layers.length &&
        !layers.any((i) => _doc.layers[i].locked);
  }

  void _paste() {
    final copied = widget.clipboard;
    if (copied == null) return;
    _keepTransform();
    final l10n = SkinStudioLocalizations.of(context);
    setState(() {
      switch (copied) {
        case CopiedLayers():
          _doc.picks.group = null;
          _doc.insertLayers(copied);
        case PixelPatch():
          final at = _selection?.bounds;
          final (x, y) = (at?.left ?? 0, at?.top ?? 0);
          // Onto a mask that is drawn on, or else as a layer of its own.
          if (_doc.editingMask) {
            _doc
              ..beginStep()
              ..paste(copied, x, y);
          } else {
            _doc.pasteAsLayer(
              copied,
              x,
              y,
              l10n.skinStudioLayerName(_doc.layers.length + 1),
            );
          }
      }
    });
    widget.onChanged();
  }

  // Puts a picture from a file on a layer of its own, in the middle and no
  // larger than this one, ready to be moved and sized.
  Future<void> _place() async {
    // The picker can outlast this editor, and the picture still goes where it
    // was asked for.
    final document = _doc;
    final changed = widget.onChanged;
    final failed = widget.onPlaceFailed;
    String? file;
    PixelPatch? patch;
    try {
      final picked = await widget.pickPicture!();
      if (picked == null) return;
      file = picked.$1;
      patch = await compute(BitmapDocument.readPicture, (
        picked.$2,
        document.width,
        document.height,
      ));
    } on Object catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(exception: error, stack: stack),
      );
    }
    if (patch == null) {
      failed?.call(file);
      return;
    }
    final dot = file!.lastIndexOf(".");
    final name = dot > 0 ? file.substring(0, dot) : file;
    if (!mounted) {
      document.placePatch(patch, name);
      changed();
      return;
    }
    _keepTransform();
    final placed = _doc.placePatch(patch, name);
    setState(() {
      _doc.picks.group = null;
      _selection = PixelSelection.rect(_doc.width, _doc.height, placed);
      _startTransform();
      // The selection is only to hold the picture while it is placed.
      _tookAll = true;
      _placing = true;
      _placed = _doc.layers[_doc.active].pixels;
      _editedBeside = false;
      _march();
    });
    widget.onPlaced?.call();
    widget.onChanged();
  }

  void _zoomBy(int factor) => setState(() {
    _follow = null;
    _zoom = (factor > 0 ? _zoom * 2 : _zoom ~/ 2).clamp(
      1,
      BitmapEditor.maxZoom,
    );
  });

  // Zooms to [zoom], keeping the pixel at [at] under the pointer.
  void _zoomAt(int zoom, Offset at) {
    final to = zoom.clamp(1, BitmapEditor.maxZoom);
    final box = _canvas.currentContext?.findRenderObject() as RenderBox?;
    if (to == _zoom || box == null) return;
    final pixel = box.globalToLocal(at) / _zoom.toDouble();
    setState(() {
      _follow = null;
      _zoom = to;
      _hover = null;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !box.attached) return;
      final moved = box.localToGlobal(pixel * to.toDouble()) - at;
      for (final (controller, by) in [
        (_horizontal, moved.dx),
        (_vertical, moved.dy),
      ]) {
        if (controller.hasClients) {
          controller.jumpTo(
            (controller.offset + by).clamp(
              0.0,
              controller.position.maxScrollExtent,
            ),
          );
        }
      }
    });
  }

  // A mouse's wheel zooms; with Shift it scrolls, as a trackpad does.
  void _signal(PointerSignalEvent event) {
    if (event is PointerScaleEvent) {
      _scale *= event.scale;
      if (_scale > 1.2 || _scale < 1 / 1.2) {
        _zoomAt(_zoom + (_scale > 1 ? 1 : -1), event.position);
        _scale = 1;
      }
    }
    if (event is! PointerScrollEvent ||
        event.kind != PointerDeviceKind.mouse ||
        event.scrollDelta.dy == 0 ||
        HardwareKeyboard.instance.isShiftPressed) {
      return;
    }
    GestureBinding.instance.pointerSignalResolver.register(
      event,
      (_) =>
          _zoomAt(_zoom + (event.scrollDelta.dy < 0 ? 1 : -1), event.position),
    );
  }

  void _pinch(PointerPanZoomUpdateEvent event) {
    if (event.scale == 1) return;
    _zoomAt((_pinched * event.scale).round(), event.position);
  }

  // The guides to paint along one way: the file's, but for the one picked up,
  // and the one being dragged.
  List<int> _shownGuides({required bool level}) {
    final guide = _guide;
    final dragged = guide != null && guide.level == level;
    if (!_guidesShown && !dragged) return const [];
    final lifted = _lifted;
    return [
      for (final at in level ? widget.marks.rows : widget.marks.columns)
        if (lifted == null || lifted.level != level || lifted.at != at) at,
      if (dragged) guide.at.round(),
    ];
  }

  // The canvas with the pointer's cursor for the tool: the pixel it is over,
  // and for some tools their picture beside it.
  Offset? get _overPixel {
    final hover = _hover;
    if (hover == null) return null;
    final (x, y) = _target(hover);
    return Offset((x * _zoom).toDouble(), (y * _zoom).toDouble());
  }

  // The largest zoom the view takes for itself to show the whole picture:
  // none once a zoom is chosen. A cursor is a few pixels across, so it opens
  // as large as the room allows.
  late int? _follow = widget.onHotspot == null ? 4 : BitmapEditor.maxZoom;

  // The largest zoom up to [limit] that shows the whole picture.
  int _zoomWhole(int limit) => min(
    _room.width ~/ _doc.width,
    _room.height ~/ _doc.height,
  ).clamp(1, limit);

  void _refit() {
    final limit = _follow;
    if (limit == null || _zoomWhole(limit) == _zoom) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final limit = _follow;
      if (mounted && limit != null) setState(() => _zoom = _zoomWhole(limit));
    });
  }

  // Shows the whole picture as large as it fits, and goes on doing so.
  void _fit() => setState(() {
    _follow = BitmapEditor.maxZoom;
    _zoom = _zoomWhole(BitmapEditor.maxZoom);
  });

  PixelSelection _spriteSelection(ClassicSprite sprite) => PixelSelection.rect(
    _doc.width,
    _doc.height,
    PixelRect(sprite.x, sprite.y, sprite.w, sprite.h),
  );

  void _jumpTo(ClassicSprite sprite) {
    setState(() {
      _sprite = sprite.id;
      _selection = _spriteSelection(sprite);
    });
    _march();
    for (final (controller, to) in [
      (_horizontal, sprite.x * _zoom),
      (_vertical, sprite.y * _zoom),
    ]) {
      if (controller.hasClients) {
        controller.jumpTo(
          min(to.toDouble(), controller.position.maxScrollExtent),
        );
      }
    }
  }

  @override
  void dispose() {
    widget.commands?.withdraw(this);
    widget.document.picks.removeListener(_picksChanged);
    _paint.removeListener(_repaint);
    widget.layout.removeListener(_relayout);
    _walk?.cancel();
    _ants.dispose();
    _focus.dispose();
    _vertical.dispose();
    _horizontal.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = SkinStudioLocalizations.of(context);
    final theme = Theme.of(context);
    if (_transform case final transform? when transform.stale) {
      // A picture being placed stays in hand through an edit to other layers,
      // made from the panel; anything else keeps it as it is.
      if (_placing &&
          !transform.started &&
          !_doc.locked &&
          identical(_doc.layers[_doc.active].pixels, _placed)) {
        transform.revision = _doc.revision;
        _editedBeside = true;
      } else {
        _keepTransform();
      }
    }
    _publish();
    return Focus(
      focusNode: _focus,
      autofocus: true,
      onKeyEvent: _key,
      child: DrawingSurface(
        layout: widget.layout,
        panels: widget.panels,
        toolbars: [
          EditorToolbar(
            id: "tools",
            title: l10n.skinStudioTools,
            edge: DockableToolbarDockEdge.left,
            builder: (context, axis) => ToolRail<PaintTool>(
              axis: axis,
              selected: _tool,
              onSelected: (tool) => _paint.tool = tool,
              footer: Padding(
                padding: const EdgeInsets.all(2),
                child: ColorWells(
                  paint: _paint,
                  onChoose: widget.onShowColors,
                ),
              ),
              tools: [
                for (final (tool, icon, label, starts) in [
                  (
                    _paint.marqueeTool,
                    _selectIcon(_paint.marqueeTool),
                    _selectName(l10n, _paint.marqueeTool),
                    false,
                  ),
                  (
                    PaintTool.lasso,
                    _selectIcon(PaintTool.lasso),
                    l10n.skinStudioToolLasso,
                    false,
                  ),
                  (
                    PaintTool.wand,
                    _selectIcon(PaintTool.wand),
                    l10n.skinStudioToolWand,
                    false,
                  ),
                  (
                    PaintTool.picker,
                    Icons.colorize,
                    l10n.skinStudioToolPicker,
                    true,
                  ),
                  (
                    _paint.strokeTool,
                    _paint.strokeTool == PaintTool.brush
                        ? Icons.brush_outlined
                        : Icons.edit,
                    _paint.strokeTool == PaintTool.brush
                        ? l10n.skinStudioToolBrush
                        : l10n.skinStudioToolPencil,
                    true,
                  ),
                  (
                    PaintTool.eraser,
                    Icons.auto_fix_normal,
                    l10n.skinStudioToolEraser,
                    false,
                  ),
                  (
                    _paint.fillTool,
                    _paint.fillTool == PaintTool.fill
                        ? Icons.format_color_fill
                        : Icons.gradient,
                    _paint.fillTool == PaintTool.fill
                        ? l10n.skinStudioToolFill
                        : l10n.skinStudioToolGradient,
                    false,
                  ),
                  (
                    PaintTool.pen,
                    Icons.draw_outlined,
                    l10n.skinStudioToolPen,
                    false,
                  ),
                  (
                    PaintTool.text,
                    Icons.title,
                    l10n.skinStudioToolText,
                    true,
                  ),
                  (
                    PaintTool.move,
                    Icons.near_me,
                    l10n.skinStudioToolMove,
                    true,
                  ),
                  (
                    PaintTool.direct,
                    Icons.near_me_outlined,
                    l10n.skinStudioToolDirect,
                    false,
                  ),
                  (
                    _paint.shapeTool,
                    _paint.shapeTool == PaintTool.line
                        ? Icons.horizontal_rule
                        : _shapeIcon(_paint.shape),
                    _paint.shapeTool == PaintTool.line
                        ? l10n.skinStudioToolLine
                        : _shapeName(l10n, _paint.shape),
                    false,
                  ),
                  if (widget.onHotspot != null)
                    (
                      PaintTool.hotspot,
                      Icons.my_location,
                      l10n.skinStudioToolHotspot,
                      true,
                    ),
                ])
                  RailTool(
                    value: tool,
                    icon: icon,
                    label: label,
                    picture: tool == PaintTool.rectangle
                        ? null
                        : ToolIcon(tool),
                    shortcut: _keyOf(tool),
                    startsGroup: starts,
                    onHold: switch (tool) {
                      PaintTool.pencil || PaintTool.brush => (at) => _flyout(
                        at,
                        _strokeItems(l10n),
                      ),
                      PaintTool.select || PaintTool.selectEllipse => (
                        at,
                      ) => _flyout(at, _marqueeItems(l10n)),
                      PaintTool.gradient ||
                      PaintTool.fill => (at) => _flyout(at, _fillItems(l10n)),
                      PaintTool.rectangle || PaintTool.line => (
                        at,
                      ) => _flyout(at, _shapeItems(l10n)),
                      _ => null,
                    },
                  ),
              ],
            ),
          ),
          EditorToolbar(
            id: "actions",
            title: l10n.skinStudioActions,
            edge: DockableToolbarDockEdge.top,
            builder: (context, axis) => Flex(
              direction: axis,
              mainAxisSize: MainAxisSize.min,
              children: [
                PlatformIconButton(
                  tooltip: l10n.skinStudioUndo,
                  icon: const PlatformGlyph(Icons.undo, size: 18),
                  onPressed: _doc.canUndo ? _undo : null,
                ),
                PlatformIconButton(
                  tooltip: l10n.skinStudioRedo,
                  icon: const PlatformGlyph(Icons.redo, size: 18),
                  onPressed: _doc.canRedo ? _redo : null,
                ),
                _Divider(axis),
                PlatformIconButton(
                  tooltip: l10n.skinStudioCopy,
                  icon: const PlatformGlyph(Icons.copy, size: 18),
                  onPressed: _copy,
                ),
                PlatformIconButton(
                  tooltip: l10n.skinStudioPaste,
                  icon: const PlatformGlyph(Icons.paste, size: 18),
                  onPressed: widget.clipboard == null ? null : _paste,
                ),
                if (widget.onShowSource != null && _sprite != null)
                  PlatformIconButton(
                    tooltip: l10n.skinStudioShowInXml,
                    icon: const PlatformGlyph(Icons.code, size: 18),
                    onPressed: () => widget.onShowSource!(_sprite!),
                  ),
                _Divider(axis),
                ...widget.actions,
                ToolOptions(
                  leading: _Divider(axis),
                  paint: _paint,
                  tool: _tool,
                  axis: axis,
                  art: _doc.art,
                  vertex: _vertex,
                  onRound: _round,
                  path: _doc.penPath == null
                      ? null
                      : (
                          select: _selectPath,
                          fill: () => _colorPath(() => _doc.fillPath(_color)),
                          stroke: () => _colorPath(
                            () => _doc.strokePath(
                              _color,
                              _paint.brushSize.toDouble(),
                            ),
                          ),
                          mask: _doc.editingVector || _doc.vectorOf() != null
                              ? null
                              : () {
                                  setState(_doc.addVectorMask);
                                  widget.onChanged();
                                },
                        ),
                ),
              ],
            ),
          ),
          EditorToolbar(
            id: "zoom",
            title: l10n.skinStudioZoomBar,
            edge: DockableToolbarDockEdge.bottom,
            builder: (context, axis) {
              final bar = Flex(
                mainAxisAlignment: MainAxisAlignment.end,
                direction: axis,
                mainAxisSize: MainAxisSize.min,
                spacing: 4,
                children: [
                  if (axis == Axis.horizontal &&
                      (_over != null || _sprite != null))
                    Text(
                      _over ?? spriteLabel(_sprite!),
                      style: AmpedText.rem(0.8, color: context.amped.muted),
                    ),
                  if (axis == Axis.horizontal)
                    Text(
                      l10n.skinStudioImageSize(_doc.width, _doc.height),
                      style: AmpedText.rem(0.8, color: context.amped.muted),
                    ),
                  PlatformIconButton(
                    tooltip: l10n.skinStudioZoomOut,
                    icon: const PlatformGlyph(Icons.zoom_out, size: 18),
                    onPressed: _zoom > 1 ? () => _zoomBy(-1) : null,
                  ),
                  Text(l10n.skinStudioZoom(_zoom)),
                  PlatformIconButton(
                    tooltip: l10n.skinStudioZoomIn,
                    icon: const PlatformGlyph(Icons.zoom_in, size: 18),
                    onPressed: _zoom < BitmapEditor.maxZoom
                        ? () => _zoomBy(1)
                        : null,
                  ),
                  PlatformIconButton(
                    tooltip: l10n.skinStudioZoomFit,
                    icon: const PlatformGlyph(Icons.fit_screen, size: 18),
                    onPressed: _fit,
                  ),
                ],
              );
              // Docked, it sits at the far end of the bar.
              final docked =
                  widget.layout.placementOf("zoom", _zoomHome).dockEdge != null;
              return axis == Axis.horizontal && docked
                  ? BarEnd(child: bar)
                  : bar;
            },
          ),
        ],
        child: _WithFooter(
          footer: widget.footer,
          notice: !_doc.editingMask
              ? null
              : _MaskNotice(
                  alone: _doc.maskView == MaskView.mask,
                  onToggle: () => setState(
                    () => _doc.maskView = _doc.maskView == MaskView.mask
                        ? MaskView.picture
                        : MaskView.mask,
                  ),
                ),
          child: _Ruled(
            shown: widget.layout.isOpen("rulers"),
            zoom: _zoom,
            picture: Size(_doc.width.toDouble(), _doc.height.toDouble()),
            horizontal: _horizontal,
            vertical: _vertical,
            topLabel: l10n.skinStudioRulerTop,
            leftLabel: l10n.skinStudioRulerLeft,
            onDrag: _dragGuide,
            onDrop: _dropGuide,
            child: LayoutBuilder(
              key: _viewport,
              builder: (context, constraints) {
                _room = constraints.biggest;
                _refit();
                _report();
                return SingleChildScrollView(
                  controller: _vertical,
                  child: SingleChildScrollView(
                    controller: _horizontal,
                    scrollDirection: Axis.horizontal,
                    // The picture sits in the middle of the room.
                    child: Listener(
                      behavior: HitTestBehavior.translucent,
                      onPointerSignal: _signal,
                      onPointerPanZoomStart: (_) => _pinched = _zoom,
                      onPointerPanZoomUpdate: _pinch,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minWidth: constraints.maxWidth,
                          minHeight: constraints.maxHeight,
                        ),
                        child: Center(
                          widthFactor: 1,
                          heightFactor: 1,
                          child: Semantics(
                            label: l10n.skinStudioCanvas,
                            child: ToolPointer(
                              tool: _tool,
                              at: _hover,
                              pixel: _overPixel,
                              pixelSize: _zoom.toDouble(),
                              brushSize: _paint.brushSize,
                              brushRound: _paint.brushRound,
                              brushHardness: _paint.brushHardness / 100,
                              onHover: (at) => setState(() {
                                _hover = at;
                                _over = _partAt(at);
                              }),
                              child: Listener(
                                key: _canvas,
                                onPointerDown: _down,
                                onPointerMove: _move,
                                onPointerUp: _up,
                                onPointerCancel: _up,
                                child: CustomPaint(
                                  size: Size(
                                    (_doc.width * _zoom).toDouble(),
                                    (_doc.height * _zoom).toDouble(),
                                  ),
                                  painter: BitmapPainter(
                                    document: _doc,
                                    revision: _doc.revision,
                                    zoom: _zoom,
                                    grid: _grid && _zoom >= 4,
                                    parts: _doc.maskView == MaskView.mask
                                        ? const []
                                        : _parts,
                                    outline: theme.colorScheme.primary,
                                    spotOutline: const Color(0xFFFFB300),
                                    columns: _shownGuides(level: false),
                                    rows: _shownGuides(level: true),
                                    onion: widget.onion,
                                    onionRevision: Object.hashAll([
                                      for (final (picture, _) in widget.onion)
                                        picture.revision,
                                    ]),
                                    hotspot: _hotspot ?? widget.hotspot,
                                    seen: widget.seen?.call(),
                                  ),
                                  foregroundPainter: SelectionPainter(
                                    selection: _selection,
                                    handles: _handles,
                                    box: _boxed?.corners ?? const [],
                                    knob: _knob,
                                    lasso: _lasso,
                                    pen:
                                        _tool == PaintTool.pen ||
                                            _doc.editingVector
                                        ? _doc.penPath
                                        : null,
                                    bounds: _layerBounds(),
                                    closing: _closing(),
                                    zoom: _zoom,
                                    step: _ants,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// The canvas with a ruler along its top and left.
class _Ruled extends StatelessWidget {
  const _Ruled({
    required this.shown,
    required this.zoom,
    required this.picture,
    required this.horizontal,
    required this.vertical,
    required this.topLabel,
    required this.leftLabel,
    required this.onDrag,
    required this.onDrop,
    required this.child,
  });

  final bool shown;
  final int zoom;
  final Size picture;
  final ScrollController horizontal;
  final ScrollController vertical;
  final String topLabel;
  final String leftLabel;
  final void Function(Offset global, {required bool level}) onDrag;
  final ValueChanged<Offset> onDrop;
  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final edge = shown ? rulerSize : 0.0;
      // The picture sits in the middle of the room left to it.
      double origin(double room, double length) =>
          max(0, (room - edge - length * zoom) / 2);
      return Stack(
        children: [
          // Always here, so the canvas keeps its place as the rulers come
          // and go.
          Positioned.fill(left: edge, top: edge, child: child),
          if (shown) ...[
            Positioned(
              left: edge,
              top: 0,
              right: 0,
              height: edge,
              child: Ruler(
                key: const ValueKey("ruler-top"),
                axis: Axis.horizontal,
                zoom: zoom,
                origin: origin(constraints.maxWidth, picture.width),
                scroll: horizontal,
                label: topLabel,
                // A guide from the top ruler is level.
                onDrag: (at) => onDrag(at, level: true),
                onDrop: onDrop,
              ),
            ),
            Positioned(
              left: 0,
              top: edge,
              bottom: 0,
              width: edge,
              child: Ruler(
                key: const ValueKey("ruler-left"),
                axis: Axis.vertical,
                zoom: zoom,
                origin: origin(constraints.maxHeight, picture.height),
                scroll: vertical,
                label: leftLabel,
                onDrag: (at) => onDrag(at, level: false),
                onDrop: onDrop,
              ),
            ),
          ],
        ],
      );
    },
  );
}

/// Says that what is drawn goes on the mask, and shows the mask by itself.
class _MaskNotice extends StatelessWidget {
  const _MaskNotice({required this.alone, required this.onToggle});

  final bool alone;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final l10n = SkinStudioLocalizations.of(context);
    return PlatformMaterial(
      color: context.amped.control,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
        child: Row(
          children: [
            const PlatformGlyph(Icons.filter_b_and_w, size: 14),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                l10n.skinStudioDrawingOnMask,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            PlatformTextButton(
              onPressed: onToggle,
              child: Text(
                alone
                    ? l10n.skinStudioShowPicture
                    : l10n.skinStudioShowMaskOnly,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The canvas, with what the file's editor puts under it.
class _WithFooter extends StatelessWidget {
  const _WithFooter({
    required this.footer,
    required this.child,
    this.notice,
  });

  /// Floats over the bottom of [child], so that the canvas does not move as it
  /// comes and goes.
  final Widget? notice;
  final Widget? footer;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    // The column is always here, so that the canvas keeps its place as the
    // notice comes and goes.
    return LayoutBuilder(
      builder: (context, constraints) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                child,
                if (notice case final notice?)
                  // Clear of the ruler down the left.
                  Positioned(
                    left: 8 + rulerSize,
                    right: 8,
                    bottom: 8,
                    child: notice,
                  ),
              ],
            ),
          ),
          // With no room for all of it, it scrolls.
          if (footer case final footer?)
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: constraints.maxHeight),
              child: SingleChildScrollView(child: footer),
            ),
        ],
      ),
    );
  }
}

/// A line between groups of buttons in a bar running along [axis].
class _Divider extends StatelessWidget {
  const _Divider(this.axis);

  final Axis axis;

  @override
  Widget build(BuildContext context) {
    final across = axis == Axis.horizontal;
    return Container(
      width: across ? 1 : 20,
      height: across ? 20 : 1,
      margin: const EdgeInsets.all(4),
      color: context.amped.overlayLine,
    );
  }
}

// Where a point by the art [a] is once that has become [b].
Offset Function(Offset) _carried(LayerArt a, LayerArt b) {
  if (a is GradientArt && b is GradientArt) {
    return (p) => p + (b.from - a.from);
  }
  if (a is! ShapeArt || b is! ShapeArt || a.box.isEmpty || b.box.isEmpty) {
    return (p) => p;
  }
  Offset turned(Offset p, double by) => Offset(
    p.dx * cos(by) - p.dy * sin(by),
    p.dx * sin(by) + p.dy * cos(by),
  );
  return (p) {
    final level = turned(p - a.center, -a.angle);
    return b.center +
        turned(
          Offset(
            level.dx * b.box.width / a.box.width,
            level.dy * b.box.height / a.box.height,
          ),
          b.angle,
        );
  };
}

class _Grab {
  _Grab(this.handle, this.art, this.from, {this.turning = false});

  final bool turning;

  final int? handle;
  final LayerArt art;
  final Offset from;
  bool stepped = false;

  /// The layer's masks as the drag began.
  LayerMask? mask;
  VectorMask? vector;
}
