import "dart:math";

import "package:amped_skin_project/amped_skin_project.dart";
import "package:amped_theme/amped_theme.dart";
import "package:flutter/services.dart";
import "package:material_ui/material_ui.dart";

import "../generated/skin_studio_localizations.dart";
import "bitmap_document.dart";
import "bitmap_painter.dart";
import "tool_rail.dart";

/// What the pointer does on the bitmap.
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
  PaintTool _tool = PaintTool.pencil;
  int _zoom = 4;
  int _color = 0xFF000000;
  bool _grid = false;
  bool _sprites = true;
  // The room the canvas has, to fit the picture to.
  Size _room = Size.zero;
  PixelRect? _selection;
  String? _sprite;
  (int, int)? _last;
  (int, int)? _anchor;
  // Where a line or a rectangle starts, while it is dragged.
  (int, int)? _from;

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

  // Above the bottom layer, erasing clears.
  int get _erased => _doc.isPng || _doc.active > 0 ? 0x00000000 : 0xFF000000;

  void _down(PointerDownEvent event) {
    _focus.requestFocus();
    final (x, y) = _at(event.localPosition);
    setState(() {
      switch (_tool) {
        case PaintTool.pencil || PaintTool.eraser:
          final color = _tool == PaintTool.eraser ? _erased : _color;
          _doc
            ..beginStep()
            ..setPixel(x, y, color);
          _last = (x, y);
        case PaintTool.line || PaintTool.rectangle:
          _doc
            ..beginStep()
            ..setPixel(x, y, _color);
          _from = (x, y);
        case PaintTool.fill:
          _doc
            ..beginStep()
            ..fill(x, y, _color);
          widget.onChanged();
        case PaintTool.picker:
          _color = _doc.pixel(x, y);
        case PaintTool.hotspot:
          widget.onHotspot?.call(x, y);
        case PaintTool.select:
          _anchor = (x, y);
          _selection = PixelRect(x, y, 1, 1);
          _sprite = null;
      }
    });
  }

  void _move(PointerMoveEvent event) {
    final (x, y) = _at(event.localPosition);
    final last = _last;
    final anchor = _anchor;
    final from = _from;
    if (from != null) {
      setState(() {
        _doc.revertStep();
        _tool == PaintTool.line
            ? _doc.line(from.$1, from.$2, x, y, _color)
            : _doc.rectangle(from.$1, from.$2, x, y, _color);
      });
    } else if (last != null) {
      final color = _tool == PaintTool.eraser ? _erased : _color;
      setState(() => _doc.line(last.$1, last.$2, x, y, color));
      _last = (x, y);
    } else if (anchor != null) {
      setState(
        () => _selection = PixelRect.between(anchor.$1, anchor.$2, x, y),
      );
    }
  }

  @override
  void initState() {
    super.initState();
    _showPicked();
  }

  @override
  void didUpdateWidget(BitmapEditor old) {
    super.didUpdateWidget(old);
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
      _selection = PixelRect(sprite.x, sprite.y, sprite.w, sprite.h);
    });
    widget.onPick?.call(sprite.id);
  }

  void _up() {
    final anchor = _anchor;
    if (anchor != null && _selection == PixelRect(anchor.$1, anchor.$2, 1, 1)) {
      _pickAt(anchor.$1, anchor.$2);
    }
    if (_last != null || _from != null) widget.onChanged();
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
    if (selection == null) return;
    final patch = _doc.copy(selection);
    if (patch != null) widget.onCopy(patch);
    setState(() {});
  }

  void _paste() {
    final patch = widget.clipboard;
    if (patch == null) return;
    final at = _selection;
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

  // The largest zoom that shows the whole picture.
  void _fit() => setState(
    () => _zoom = min(
      _room.width ~/ _doc.width,
      _room.height ~/ _doc.height,
    ).clamp(1, BitmapEditor.maxZoom),
  );

  // A classic sprite's id is read out as words: `main.playButton` is
  // "Main · Play button". Other parts are named by the skin.
  String _label(String id) {
    if (classicSprite(id) == null) return id;
    final words = id.split(".").map(_words).join(" · ");
    return words[0].toUpperCase() + words.substring(1);
  }

  String _words(String part) => part
      .replaceAll("_", " ")
      .replaceAllMapped(
        RegExp("([a-z0-9])([A-Z])"),
        (m) => "${m[1]} ${m[2]!.toLowerCase()}",
      );

  void _jumpTo(ClassicSprite sprite) {
    setState(() {
      _sprite = sprite.id;
      _selection = PixelRect(sprite.x, sprite.y, sprite.w, sprite.h);
    });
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
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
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
                IconButton(
                  tooltip: l10n.skinStudioGrid,
                  isSelected: _grid,
                  icon: const Icon(Icons.grid_on, size: 18),
                  onPressed: () => setState(() => _grid = !_grid),
                ),
                if (widget.onShowSource != null && _sprite != null)
                  IconButton(
                    tooltip: l10n.skinStudioShowInXml,
                    icon: const Icon(Icons.code, size: 18),
                    onPressed: () => widget.onShowSource!(_sprite!),
                  ),
                if (sprites.isNotEmpty) ...[
                  IconButton(
                    tooltip: l10n.skinStudioSpriteOutlines,
                    isSelected: _sprites,
                    icon: const Icon(Icons.border_clear, size: 18),
                    onPressed: () => setState(() => _sprites = !_sprites),
                  ),
                  DropdownButton<String>(
                    value: sprites.any((s) => s.id == _sprite) ? _sprite : null,
                    isDense: true,
                    hint: Text(l10n.skinStudioSprites),
                    items: [
                      for (final s in sprites)
                        DropdownMenuItem(
                          value: s.id,
                          child: Text(_label(s.id)),
                        ),
                    ],
                    onChanged: (id) {
                      _jumpTo(sprites.firstWhere((s) => s.id == id));
                      widget.onPick?.call(id!);
                    },
                  ),
                ],
              ],
            ),
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.all(4),
                    // It scrolls where the pane is short.
                    child: SingleChildScrollView(
                      child: ToolRail<PaintTool>(
                        selected: _tool,
                        onSelected: (tool) => setState(() => _tool = tool),
                        footer: _Swatch(
                          color: _color,
                          selected: true,
                          onTap: null,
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
                              Icons.crop_square,
                              l10n.skinStudioToolRectangle,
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
                              PaintTool.select,
                              Icons.highlight_alt,
                              l10n.skinStudioToolSelect,
                            ),
                            if (widget.onHotspot != null)
                              (
                                PaintTool.hotspot,
                                Icons.my_location,
                                l10n.skinStudioToolHotspot,
                              ),
                          ])
                            RailTool(value: tool, icon: icon, label: label),
                        ],
                      ),
                    ),
                  ),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        _room = constraints.biggest;
                        return SingleChildScrollView(
                          controller: _vertical,
                          child: SingleChildScrollView(
                            controller: _horizontal,
                            scrollDirection: Axis.horizontal,
                            // The picture sits in the middle of the room.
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
                                  child: Listener(
                                    onPointerDown: _down,
                                    onPointerMove: _move,
                                    onPointerUp: (_) => _up(),
                                    onPointerCancel: (_) => _up(),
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
                                        selection: _selection,
                                        outline: theme.colorScheme.primary,
                                        onion: widget.onion,
                                        onionRevision:
                                            widget.onion?.revision ?? 0,
                                        hotspot: widget.hotspot,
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
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Wrap(
                spacing: 2,
                runSpacing: 2,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _Swatch(color: _color, selected: true, onTap: null),
                  const SizedBox(width: 8),
                  for (final color in _doc.palette())
                    _Swatch(
                      color: color,
                      selected: color == _color,
                      onTap: () => setState(() => _color = color),
                    ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 110,
                    child: TextField(
                      decoration: InputDecoration(
                        isDense: true,
                        prefixText: "#",
                        hintText: l10n.skinStudioHexColor,
                      ),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(
                          RegExp("[0-9a-fA-F]"),
                        ),
                        LengthLimitingTextInputFormatter(6),
                      ],
                      onChanged: (hex) {
                        if (hex.length == 6) {
                          setState(
                            () =>
                                _color = 0xFF000000 | int.parse(hex, radix: 16),
                          );
                        }
                      },
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 4,
                children: [
                  Text(
                    l10n.skinStudioImageSize(_doc.width, _doc.height),
                    style: AmpedText.rem(0.8, color: AmpedColors.muted),
                  ),
                  const SizedBox(width: 12),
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
                  TextButton(
                    onPressed: _fit,
                    child: Text(l10n.skinStudioZoomFit),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final int color;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      child: Container(
        width: 18,
        height: 18,
        decoration: BoxDecoration(
          color: Color(color),
          border: Border.all(
            width: selected ? 2 : 1,
            color: selected ? theme.colorScheme.primary : theme.dividerColor,
          ),
        ),
      ),
    );
  }
}
