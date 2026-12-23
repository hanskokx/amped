import "dart:async";
import "dart:math";

import "package:amped_skin_project/amped_skin_project.dart";
import "package:amped_studio_ui/amped_studio_ui.dart" hide StudioPanel;
import "package:amped_theme/amped_theme.dart";
import "package:dockable_toolbar/dockable_toolbar.dart";
import "package:flutter/gestures.dart";
import "package:flutter/services.dart";
import "package:material_ui/material_ui.dart";

import "../generated/skin_studio_localizations.dart";
import "bar_end.dart";
import "bitmap_document.dart";
import "bitmap_painter.dart";
import "canvas_view.dart";
import "color_wells.dart";
import "drawing_surface.dart";
import "flyout.dart";
import "paint_state.dart";
import "selection.dart";
import "selection_painter.dart";
import "sprite_label.dart";
import "studio_layout.dart";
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
    this.onSave,
    this.onion,
    this.hotspot,
    this.onHotspot,
    this.regions = const [],
    this.picked,
    this.onPick,
    this.onShowSource,
    super.key,
  });

  final String path;
  final BitmapDocument document;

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
  final PixelPatch? clipboard;
  final ValueChanged<PixelPatch> onCopy;

  final VoidCallback? onSave;

  /// The frame before this one, shown faintly under it.
  final BitmapDocument? onion;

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
  bool _sprites = true;
  // The room the canvas has, to fit the picture to.
  Size _room = Size.zero;
  PixelSelection? _selection;
  // The selection a drag adds to or takes from, and the lasso being drawn.
  PixelSelection? _before;
  final List<(int, int)> _lasso = [];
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

  static const DockableToolbarPlacement _zoomHome = DockableToolbarPlacement(
    offset: Offset(16, 16),
    orientation: DockableToolbarOrientation.horizontal,
    dockEdge: DockableToolbarDockEdge.bottom,
  );

  // Above the bottom layer, erasing clears.
  int get _erased =>
      _doc.isPng || _doc.active > 0 ? 0x00000000 : _paint.background;

  void _down(PointerDownEvent event) {
    if (_pointer != null) {
      if (event.device != _device) return;
      // A device cannot press twice: its release was lost.
      _finish();
    }
    _pointer = event.pointer;
    _device = event.device;
    _focus.requestFocus();
    final (x, y) = _at(event.localPosition);
    if (_tool
        case PaintTool.pencil ||
            PaintTool.line ||
            PaintTool.rectangle ||
            PaintTool.fill) {
      _paint.used();
    }
    setState(() {
      switch (_tool) {
        case PaintTool.pencil || PaintTool.eraser:
          _doc.beginStep();
          _dab(x, y, x, y);
          _last = (x, y);
        case PaintTool.line || PaintTool.rectangle:
          _doc.beginStep();
          _dab(x, y, x, y);
          _from = (x, y);
        case PaintTool.fill:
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
          _paint.color = _doc.pixel(x, y);
        case PaintTool.hotspot:
          _hotspot = _within(x, y);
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
              _doc.matching(
                x,
                y,
                tolerance: _paint.tolerance,
                contiguous: _paint.contiguous,
              ),
            ),
          );
      }
    });
  }

  void _move(PointerMoveEvent event) {
    if (event.pointer != _pointer) return;
    _hover = event.localPosition;
    final (x, y) = _at(event.localPosition);
    final last = _last;
    final anchor = _anchor;
    final from = _from;
    if (_hotspot != null) {
      setState(() => _hotspot = _within(x, y));
    } else if (from != null) {
      setState(() {
        _doc.revertStep();
        if (_tool == PaintTool.line) {
          _dab(from.$1, from.$2, x, y);
        } else {
          _shape(from, x, y);
        }
      });
    } else if (last != null) {
      setState(() => _dab(last.$1, last.$2, x, y));
      _last = (x, y);
    } else if (anchor != null) {
      setState(() => _pickedBy(_box(anchor.$1, anchor.$2, x, y)));
    } else if (_lasso.isNotEmpty && _lasso.last != (x, y)) {
      setState(() => _lasso.add((x, y)));
    }
  }

  // Draws with the brush from one pixel to the other.
  void _dab(int x1, int y1, int x2, int y2) => _doc.line(
    x1,
    y1,
    x2,
    y2,
    _tool == PaintTool.eraser ? _erased : _color,
    size: _paint.brushSize,
    round: _paint.brushRound,
  );

  PixelSelection _box(int x1, int y1, int x2, int y2) {
    final rect = PixelRect.between(x1, y1, x2, y2);
    return _tool == PaintTool.selectEllipse
        ? PixelSelection.ellipse(_doc.width, _doc.height, rect)
        : PixelSelection.rect(_doc.width, _doc.height, rect);
  }

  // Shift adds what was just picked to the selection there was, and Alt takes
  // it away.
  void _pickedBy(PixelSelection picked) {
    final keys = HardwareKeyboard.instance;
    final before = _before;
    if (before != null && (keys.isShiftPressed || keys.isAltPressed)) {
      _selection = before.combine(picked, remove: keys.isAltPressed);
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
        const Duration(milliseconds: 240),
        (_) => _ants.value += 2,
      );
    }
  }

  // Clears the selected pixels.
  void _delete() {
    final selection = _selection;
    if (selection == null) return;
    setState(() {
      _doc.beginStep();
      for (var y = 0; y < _doc.height; y++) {
        for (var x = 0; x < _doc.width; x++) {
          if (selection.contains(x, y)) _doc.setPixel(x, y, _erased);
        }
      }
    });
    widget.onChanged();
  }

  (int, int) _within(int x, int y) =>
      (x.clamp(0, _doc.width - 1), y.clamp(0, _doc.height - 1));

  // Shift keeps a shape as wide as it is tall.
  void _shape((int, int) from, int x, int y) {
    var (tx, ty) = (x, y);
    if (HardwareKeyboard.instance.isShiftPressed) {
      final side = max((x - from.$1).abs(), (y - from.$2).abs());
      tx = from.$1 + (x < from.$1 ? -side : side);
      ty = from.$2 + (y < from.$2 ? -side : side);
    }
    _doc.shape(
      _paint.shape,
      from.$1,
      from.$2,
      tx,
      ty,
      _color,
      filled: _paint.filled,
      width: _paint.brushSize,
    );
  }

  // What is shown over and around the picture.
  Future<void> _viewMenu(Offset at, {required bool outlines}) async {
    final l10n = SkinStudioLocalizations.of(context);
    StudioCheck check(bool on) => on ? StudioCheck.checked : StudioCheck.none;
    final chosen = await showStudioMenu<Object>(
      context: context,
      at: at,
      barrierLabel: l10n.skinStudioClose,
      entries: [
        StudioMenuEntry(
          value: #grid,
          label: l10n.skinStudioGrid,
          check: check(_grid),
        ),
        if (outlines)
          StudioMenuEntry(
            value: #outlines,
            label: l10n.skinStudioSpriteOutlines,
            check: check(_sprites),
          ),
        if (widget.panels.isNotEmpty) const StudioMenuEntry.separator(),
        for (final panel in widget.panels)
          StudioMenuEntry(
            value: panel,
            label: panel.title,
            check: check(panel.open),
          ),
      ],
    );
    if (!mounted) return;
    if (chosen == #grid) setState(() => _grid = !_grid);
    if (chosen == #outlines) setState(() => _sprites = !_sprites);
    if (chosen is EditorPanel) chosen.onToggle();
  }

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
        icon: Icon(_shapeIcon(kind), size: 22),
        label: _shapeName(l10n, kind),
        selected: kind == _paint.shape,
        pictureOnly: true,
        onChosen: () => _paint.shape = kind,
      ),
  ];

  static const List<PaintTool> _selectTools = [
    PaintTool.select,
    PaintTool.selectEllipse,
    PaintTool.lasso,
    PaintTool.wand,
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

  List<FlyoutItem> _selectItems(SkinStudioLocalizations l10n) => [
    for (final tool in _selectTools)
      FlyoutItem(
        icon: Icon(_selectIcon(tool), size: 18),
        label: _selectName(l10n, tool),
        selected: tool == _paint.selectTool,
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

  // X swaps the colors and D brings back black and white, as long as nothing
  // is being typed into.
  KeyEventResult _key(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent ||
        !node.hasPrimaryFocus ||
        HardwareKeyboard.instance.isControlPressed ||
        HardwareKeyboard.instance.isMetaPressed) {
      return KeyEventResult.ignored;
    }
    if (event.logicalKey == LogicalKeyboardKey.bracketLeft) {
      _paint.brushSize--;
    } else if (event.logicalKey == LogicalKeyboardKey.bracketRight) {
      _paint.brushSize++;
    } else if ((event.logicalKey == LogicalKeyboardKey.delete ||
            event.logicalKey == LogicalKeyboardKey.backspace) &&
        _selection != null) {
      _delete();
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

  void _repaint() => setState(() {});

  @override
  void initState() {
    super.initState();
    _paint.addListener(_repaint);
    _horizontal.addListener(_report);
    _vertical.addListener(_report);
    _showPicked();
  }

  @override
  void didUpdateWidget(BitmapEditor old) {
    super.didUpdateWidget(old);
    if (old.paint != widget.paint) {
      old.paint.removeListener(_repaint);
      _paint.addListener(_repaint);
    }
    // A selection belongs to the picture it was made on.
    if (old.document != widget.document) {
      _selection = null;
      _lasso.clear();
      _march();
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
    if (event.pointer == _pointer) _finish();
  }

  void _finish() {
    _pointer = null;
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
    if (_last != null || _from != null) widget.onChanged();
    if (_hotspot case (final x, final y)) {
      widget.onHotspot?.call(x, y);
      _hotspot = null;
    }
    _last = null;
    _from = null;
    _anchor = null;
  }

  void _undo() {
    if (!_doc.canUndo) return;
    setState(_doc.undo);
    widget.onChanged();
  }

  void _redo() {
    if (!_doc.canRedo) return;
    setState(_doc.redo);
    widget.onChanged();
  }

  void _copy() {
    final selection = _selection;
    final bounds = selection?.bounds;
    if (selection == null || bounds == null) return;
    final patch = _doc.copy(bounds, keep: selection.contains);
    if (patch != null) widget.onCopy(patch);
    setState(() {});
  }

  void _paste() {
    final patch = widget.clipboard;
    if (patch == null) return;
    final at = _selection?.bounds;
    setState(() {
      _doc
        ..beginStep()
        ..paste(patch, at?.left ?? 0, at?.top ?? 0);
    });
    widget.onChanged();
  }

  void _zoomBy(int factor) => setState(
    () => _zoom = (factor > 0 ? _zoom * 2 : _zoom ~/ 2).clamp(
      1,
      BitmapEditor.maxZoom,
    ),
  );

  // Zooms to [zoom], keeping the pixel at [at] under the pointer.
  void _zoomAt(int zoom, Offset at) {
    final to = zoom.clamp(1, BitmapEditor.maxZoom);
    final box = _canvas.currentContext?.findRenderObject() as RenderBox?;
    if (to == _zoom || box == null) return;
    final pixel = box.globalToLocal(at) / _zoom.toDouble();
    setState(() {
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

  // The canvas with the pointer's cursor for the tool: the pixel it is over,
  // and for some tools their picture beside it.
  Offset? get _overPixel {
    final hover = _hover;
    if (hover == null) return null;
    final (x, y) = _at(hover);
    return Offset((x * _zoom).toDouble(), (y * _zoom).toDouble());
  }

  // The largest zoom that shows the whole picture.
  void _fit() => setState(
    () => _zoom = min(
      _room.width ~/ _doc.width,
      _room.height ~/ _doc.height,
    ).clamp(1, BitmapEditor.maxZoom),
  );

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
    _paint.removeListener(_repaint);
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
    final sprites = _onSheet;
    return CallbackShortcuts(
      bindings: {
        for (final meta in const [false, true]) ...{
          SingleActivator(
            LogicalKeyboardKey.keyZ,
            control: !meta,
            meta: meta,
          ): _undo,
          SingleActivator(
            LogicalKeyboardKey.keyZ,
            control: !meta,
            meta: meta,
            shift: true,
          ): _redo,
          SingleActivator(
            LogicalKeyboardKey.keyC,
            control: !meta,
            meta: meta,
          ): _copy,
          SingleActivator(
            LogicalKeyboardKey.keyV,
            control: !meta,
            meta: meta,
          ): _paste,
          SingleActivator(
            LogicalKeyboardKey.keyS,
            control: !meta,
            meta: meta,
          ): () =>
              widget.onSave?.call(),
        },
      },
      child: Focus(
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
                  for (final (tool, icon, label) in [
                    (
                      PaintTool.pencil,
                      Icons.edit,
                      l10n.skinStudioToolPencil,
                    ),
                    (
                      PaintTool.eraser,
                      Icons.auto_fix_normal,
                      l10n.skinStudioToolEraser,
                    ),
                    (
                      PaintTool.line,
                      Icons.horizontal_rule,
                      l10n.skinStudioToolLine,
                    ),
                    (
                      PaintTool.rectangle,
                      _shapeIcon(_paint.shape),
                      _shapeName(l10n, _paint.shape),
                    ),
                    (
                      PaintTool.fill,
                      Icons.format_color_fill,
                      l10n.skinStudioToolFill,
                    ),
                    (
                      PaintTool.picker,
                      Icons.colorize,
                      l10n.skinStudioToolPicker,
                    ),
                    (
                      _paint.selectTool,
                      _selectIcon(_paint.selectTool),
                      _selectName(l10n, _paint.selectTool),
                    ),
                    if (widget.onHotspot != null)
                      (
                        PaintTool.hotspot,
                        Icons.my_location,
                        l10n.skinStudioToolHotspot,
                      ),
                  ])
                    RailTool(
                      value: tool,
                      icon: icon,
                      label: label,
                      onHold: tool == PaintTool.rectangle
                          ? (at) => _flyout(at, _shapeItems(l10n))
                          : tool.selects
                          ? (at) => _flyout(at, _selectItems(l10n))
                          : null,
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
                  IconButton(
                    tooltip: l10n.skinStudioUndo,
                    icon: const Icon(Icons.undo, size: 18),
                    onPressed: _doc.canUndo ? _undo : null,
                  ),
                  IconButton(
                    tooltip: l10n.skinStudioRedo,
                    icon: const Icon(Icons.redo, size: 18),
                    onPressed: _doc.canRedo ? _redo : null,
                  ),
                  IconButton(
                    tooltip: l10n.skinStudioCopy,
                    icon: const Icon(Icons.copy, size: 18),
                    onPressed: _selection == null ? null : _copy,
                  ),
                  IconButton(
                    tooltip: l10n.skinStudioPaste,
                    icon: const Icon(Icons.paste, size: 18),
                    onPressed: widget.clipboard == null ? null : _paste,
                  ),
                  if (widget.onShowSource != null && _sprite != null)
                    IconButton(
                      tooltip: l10n.skinStudioShowInXml,
                      icon: const Icon(Icons.code, size: 18),
                      onPressed: () => widget.onShowSource!(_sprite!),
                    ),
                  Builder(
                    builder: (context) => IconButton(
                      tooltip: l10n.skinStudioViewMenu,
                      icon: const Icon(Icons.visibility_outlined, size: 18),
                      onPressed: () {
                        final box = context.findRenderObject()! as RenderBox;
                        unawaited(
                          _viewMenu(
                            box.localToGlobal(Offset(0, box.size.height)),
                            outlines: sprites.isNotEmpty,
                          ),
                        );
                      },
                    ),
                  ),
                  ToolOptions(paint: _paint, tool: _tool, axis: axis),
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
                    if (axis == Axis.horizontal && _sprite != null)
                      Text(
                        spriteLabel(_sprite!),
                        style: AmpedText.rem(0.8, color: AmpedColors.muted),
                      ),
                    if (axis == Axis.horizontal)
                      Text(
                        l10n.skinStudioImageSize(_doc.width, _doc.height),
                        style: AmpedText.rem(0.8, color: AmpedColors.muted),
                      ),
                    IconButton(
                      tooltip: l10n.skinStudioZoomOut,
                      icon: const Icon(Icons.zoom_out, size: 18),
                      onPressed: _zoom > 1 ? () => _zoomBy(-1) : null,
                    ),
                    Text(l10n.skinStudioZoom(_zoom)),
                    IconButton(
                      tooltip: l10n.skinStudioZoomIn,
                      icon: const Icon(Icons.zoom_in, size: 18),
                      onPressed: _zoom < BitmapEditor.maxZoom
                          ? () => _zoomBy(1)
                          : null,
                    ),
                    IconButton(
                      tooltip: l10n.skinStudioZoomFit,
                      icon: const Icon(Icons.fit_screen, size: 18),
                      onPressed: _fit,
                    ),
                  ],
                );
                // Docked, it sits at the far end of the bar.
                final docked =
                    widget.layout.placementOf("zoom", _zoomHome).dockEdge !=
                    null;
                return axis == Axis.horizontal && docked
                    ? BarEnd(child: bar)
                    : bar;
              },
            ),
          ],
          child: LayoutBuilder(
            builder: (context, constraints) {
              _room = constraints.biggest;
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
                            onHover: (at) => setState(() => _hover = at),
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
                                  sprites: _sprites ? sprites : const [],
                                  outline: theme.colorScheme.primary,
                                  onion: widget.onion,
                                  onionRevision: widget.onion?.revision ?? 0,
                                  hotspot: _hotspot ?? widget.hotspot,
                                ),
                                foregroundPainter: SelectionPainter(
                                  selection: _selection,
                                  lasso: _lasso,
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
    );
  }
}
