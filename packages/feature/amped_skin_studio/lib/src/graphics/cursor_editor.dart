import "dart:async";
import "dart:math";

import "package:amped_cursor/amped_cursor.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_skin_project/amped_skin_project.dart";
import "package:flutter/services.dart";
import "package:material_ui/material_ui.dart";

import "../commands/command_state.dart";
import "../commands/studio_command_id.dart";
import "../generated/skin_studio_localizations.dart";
import "bitmap_document.dart";
import "bitmap_editor.dart";
import "canvas_view.dart";
import "cursor_document.dart";
import "drawing_surface.dart";
import "frame_timeline.dart";
import "paint_state.dart";
import "studio_layout.dart";

/// The editor of one cursor: its picture with the hotspot, the preview, and
/// for an animated cursor the strip of its frames.
class CursorEditor extends StatefulWidget {
  const CursorEditor({
    required this.path,
    required this.document,
    required this.onChanged,
    required this.clipboard,
    required this.onCopy,
    required this.onAnimate,
    required this.paint,
    required this.pickImages,
    required this.layout,
    this.panels = const [],
    this.view,
    this.commands,
    this.onSave,
    this.marks = const SkinMarks(),
    this.onMarks,
    this.onShowColors,
    this.onFrame,
    super.key,
  });

  final String path;
  final CursorDocument document;

  /// Called after every finished change, for the file to be written.
  final VoidCallback onChanged;
  final PixelPatch? clipboard;
  final ValueChanged<PixelPatch> onCopy;

  /// The tool and color drawn with, and how the color picker is brought up.
  final PaintState paint;
  final VoidCallback? onShowColors;

  /// Makes an animated cursor from a still one.
  final VoidCallback onAnimate;
  final Future<List<Uint8List>> Function() pickImages;
  final VoidCallback? onSave;

  /// Told what the editor can do, while this is the active pane's.
  final EditorCommands? commands;

  /// The picture's guides, and whether its parts are shown.
  final SkinMarks marks;
  final ValueChanged<SkinMarks>? onMarks;

  /// Where the toolbars and panels are, and the panels about the frame.
  final StudioLayout layout;
  final List<EditorPanel> panels;
  final CanvasView? view;

  /// Another frame is shown.
  final VoidCallback? onFrame;

  @override
  State<CursorEditor> createState() => _CursorEditorState();
}

class _CursorEditorState extends State<CursorEditor> {
  bool _onion = false;
  OnionSkin _skin = const OnionSkin();
  bool _failed = false;
  Timer? _playing;

  CursorDocument get _doc => widget.document;

  void _change(VoidCallback change) {
    _stop();
    setState(change);
    widget.onChanged();
  }

  @override
  void didUpdateWidget(CursorEditor old) {
    super.didUpdateWidget(old);
    if (old.document != widget.document) _stop();
  }

  @override
  void dispose() {
    _playing?.cancel();
    super.dispose();
  }

  void _show(int frame) {
    setState(() => _doc.selected = frame % _doc.length);
    widget.onFrame?.call();
  }

  void _pick(int frame) {
    _stop();
    _show(frame);
  }

  void _play() {
    setState(_next);
  }

  // Waits out the shown frame, then shows the one after it.
  void _next() {
    _playing = Timer(
      jiffiesToDuration(_doc.jiffiesAt(_doc.selected).clamp(1, 600)),
      () {
        _show(_doc.selected + 1);
        _next();
      },
    );
  }

  void _stop() {
    if (_playing == null) return;
    _playing!.cancel();
    setState(() => _playing = null);
  }

  // The frames either side of the shown one, the farther the fainter.
  List<(BitmapDocument, double)> get _around => [
    if (_onion && _playing == null)
      for (final (count, way) in [(_skin.before, -1), (_skin.after, 1)])
        for (var i = count; i > 0; i--)
          if (_doc.selected + way * i >= 0 &&
              _doc.selected + way * i < _doc.length)
            (_doc.artAt(_doc.selected + way * i).picture, _skin.opacity / i),
  ];

  CommandStates get _extraCommands => {
    StudioCommandId.importImages: CommandState(() => unawaited(_import())),
    if (_doc.animated)
      StudioCommandId.importStrip: CommandState(
        () => unawaited(_import(strip: true)),
      )
    else
      StudioCommandId.makeAnimated: CommandState(widget.onAnimate),
  };

  Future<void> _import({bool strip = false}) async {
    final picked = await widget.pickImages();
    if (!mounted || picked.isEmpty) return;
    final done = strip
        ? _doc.importStrip(picked.first)
        : _doc.importImages(picked);
    setState(() => _failed = !done);
    if (done) widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = SkinStudioLocalizations.of(context);
    final theme = Theme.of(context);
    final art = _doc.art;
    final column = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Wrap(
            spacing: 12,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(l10n.skinStudioHotspot(art.hotspotX, art.hotspotY)),
              if (_failed)
                Text(
                  l10n.skinStudioImportFailed,
                  style: TextStyle(color: theme.colorScheme.error),
                ),
            ],
          ),
        ),
        Expanded(
          child: Listener(
            // Drawing on a frame stops the frames going by.
            onPointerDown: (_) => _playing == null ? null : _stop(),
            child: BitmapEditor(
              marks: widget.marks,
              onMarks: widget.onMarks,
              path: widget.path,
              document: art.picture,
              actions: [
                PlatformIconButton(
                  tooltip: l10n.skinStudioImportImages,
                  icon: const PlatformGlyph(
                    Icons.add_photo_alternate_outlined,
                    size: 18,
                  ),
                  onPressed: _import,
                ),
                if (_doc.animated)
                  PlatformIconButton(
                    tooltip: l10n.skinStudioImportStrip,
                    icon: const PlatformGlyph(
                      Icons.view_column_outlined,
                      size: 18,
                    ),
                    onPressed: () => _import(strip: true),
                  )
                else
                  PlatformIconButton(
                    tooltip: l10n.skinStudioMakeAnimated,
                    icon: const PlatformGlyph(
                      Icons.movie_creation_outlined,
                      size: 18,
                    ),
                    onPressed: widget.onAnimate,
                  ),
              ],
              onion: _around,
              hotspot: (art.hotspotX, art.hotspotY),
              onHotspot: (x, y) => _change(() => _doc.setHotspot(x, y)),
              clipboard: widget.clipboard,
              onCopy: widget.onCopy,
              paint: widget.paint,
              layout: widget.layout,
              panels: widget.panels,
              view: widget.view,
              onShowColors: widget.onShowColors,
              onChanged: () => _change(() {}),
              onSave: widget.onSave,
              commands: widget.commands,
              extraCommands: _extraCommands,
              footer: _doc.animated
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        FrameTimeline(
                          document: _doc,
                          onPick: _pick,
                          onMove: (from, to) =>
                              _change(() => _doc.moveTo(from, to)),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          child: Wrap(
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              PlatformIconButton(
                                tooltip: l10n.skinStudioPreviousFrame,
                                icon: const PlatformGlyph(
                                  Icons.skip_previous,
                                  size: 18,
                                ),
                                onPressed: () => _pick(_doc.selected - 1),
                              ),
                              PlatformIconButton(
                                tooltip: _playing == null
                                    ? l10n.skinStudioPlay
                                    : l10n.skinStudioPause,
                                icon: PlatformGlyph(
                                  _playing == null
                                      ? Icons.play_arrow
                                      : Icons.pause,
                                  size: 18,
                                ),
                                onPressed: _playing == null ? _play : _stop,
                              ),
                              PlatformIconButton(
                                tooltip: l10n.skinStudioNextFrame,
                                icon: const PlatformGlyph(
                                  Icons.skip_next,
                                  size: 18,
                                ),
                                onPressed: () => _pick(_doc.selected + 1),
                              ),
                              PlatformIconButton(
                                tooltip: l10n.skinStudioDuplicateFrame,
                                icon: const PlatformGlyph(
                                  Icons.add_to_photos_outlined,
                                  size: 18,
                                ),
                                onPressed: _doc.canAdd
                                    ? () => _change(_doc.duplicate)
                                    : null,
                              ),
                              PlatformIconButton(
                                tooltip: l10n.skinStudioRemoveFrame,
                                icon: const PlatformGlyph(
                                  Icons.delete_outline,
                                  size: 18,
                                ),
                                onPressed: _doc.length > 1
                                    ? () => _change(_doc.remove)
                                    : null,
                              ),
                              PlatformIconButton(
                                tooltip: l10n.skinStudioFrameEarlier,
                                icon: const PlatformGlyph(
                                  Icons.chevron_left,
                                  size: 18,
                                ),
                                onPressed: _doc.selected > 0
                                    ? () => _change(() => _doc.move(-1))
                                    : null,
                              ),
                              PlatformIconButton(
                                tooltip: l10n.skinStudioFrameLater,
                                icon: const PlatformGlyph(
                                  Icons.chevron_right,
                                  size: 18,
                                ),
                                onPressed: _doc.selected < _doc.length - 1
                                    ? () => _change(() => _doc.move(1))
                                    : null,
                              ),
                              PlatformIconButton(
                                tooltip: l10n.skinStudioReverseFrames,
                                icon: const PlatformGlyph(
                                  Icons.swap_horiz,
                                  size: 18,
                                ),
                                onPressed: _doc.length > 1
                                    ? () => _change(_doc.reverse)
                                    : null,
                              ),
                              PlatformIconButton(
                                tooltip: l10n.skinStudioPingPong,
                                icon: const PlatformGlyph(
                                  Icons.repeat,
                                  size: 18,
                                ),
                                onPressed: _doc.canPingPong
                                    ? () => _change(_doc.pingPong)
                                    : null,
                              ),
                              PlatformIconButton(
                                tooltip: l10n.skinStudioUndoFrames,
                                icon: const PlatformGlyph(Icons.undo, size: 18),
                                onPressed: _doc.canUndo
                                    ? () => _change(_doc.undo)
                                    : null,
                              ),
                              PlatformIconButton(
                                tooltip: l10n.skinStudioOnionSkin,
                                isSelected: _onion,
                                icon: const PlatformGlyph(
                                  Icons.auto_awesome_motion_outlined,
                                  size: 18,
                                ),
                                onPressed: () =>
                                    setState(() => _onion = !_onion),
                              ),
                              SizedBox(
                                width: 72,
                                child: PlatformTextFormField(
                                  key: ValueKey((
                                    _doc.selected,
                                    _doc.jiffiesAt(_doc.selected),
                                  )),
                                  initialValue:
                                      "${_doc.jiffiesAt(_doc.selected)}",
                                  decoration: InputDecoration(
                                    isDense: true,
                                    hintText: l10n.skinStudioFrameTime,
                                    suffixText: l10n.skinStudioFrameUnit,
                                    contentPadding: const EdgeInsets.all(6),
                                  ),
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                    LengthLimitingTextInputFormatter(3),
                                  ],
                                  onFieldSubmitted: (value) => _change(
                                    () => _doc.setJiffies(
                                      int.tryParse(value) ?? 0,
                                    ),
                                  ),
                                ),
                              ),
                              PlatformIconButton(
                                tooltip: l10n.skinStudioTimeAll,
                                icon: const PlatformGlyph(
                                  Icons.more_time,
                                  size: 18,
                                ),
                                onPressed: () => _change(_doc.timeAll),
                              ),
                            ],
                          ),
                        ),
                        if (_onion)
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            child: OnionSettings(
                              value: _skin,
                              onChanged: (skin) => setState(() => _skin = skin),
                            ),
                          ),
                      ],
                    )
                  : null,
            ),
          ),
        ),
      ],
    );
    // A pane too short for the frames and the picture scrolls.
    return CallbackShortcuts(
      bindings: {
        if (_doc.animated) ...{
          const SingleActivator(LogicalKeyboardKey.comma): () =>
              _pick(_doc.selected - 1),
          const SingleActivator(LogicalKeyboardKey.period): () =>
              _pick(_doc.selected + 1),
        },
      },
      child: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          child: SizedBox(
            // The frames take their own room under the picture.
            height: max(constraints.maxHeight, _doc.animated ? 520 : 360),
            child: column,
          ),
        ),
      ),
    );
  }
}
