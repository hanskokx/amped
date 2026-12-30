import "dart:async";
import "dart:math";

import "package:amped_maki/amped_maki_core.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_shared_ui/design.dart" hide StudioPanel;
import "package:amped_skin_project/amped_skin_project.dart";
import "package:amped_theme/amped_theme.dart";
import "package:dockable_toolbar/dockable_toolbar.dart";
import "package:flutter/foundation.dart";
import "package:flutter/services.dart";
import "package:material_ui/material_ui.dart";

import "../commands/command_state.dart";
import "../commands/layer_commands.dart";
import "../commands/studio_command_id.dart";
import "../commands/studio_menus.dart";
import "../contracts/skin_studio_host.dart";
import "../controller/skin_studio_controller.dart";
import "../editor/code_editor.dart";
import "../editor/diff_dialog.dart";
import "../editor/line_diff.dart";
import "../flow/skin_fonts_flow.dart";
import "../generated/skin_studio_localizations.dart";
import "../graphics/bitmap_document.dart";
import "../graphics/bitmap_editor.dart";
import "../graphics/canvas_size_dialog.dart";
import "../graphics/canvas_view.dart";
import "../graphics/color_picker.dart";
import "../graphics/cursor_document.dart";
import "../graphics/cursor_editor.dart";
import "../graphics/cursor_preview.dart";
import "../graphics/drawing_surface.dart";
import "../graphics/layer_panel.dart";
import "../graphics/layer_style_dialog.dart";
import "../graphics/picture_preview.dart";
import "../graphics/properties_panel.dart";
import "../graphics/sprites_panel.dart";
import "../graphics/studio_layout.dart";
import "../graphics/window_view.dart";
import "../panels/console_panel.dart";
import "../panels/convert_panel.dart";
import "../panels/cursor_panel.dart";
import "../panels/debug_panel.dart";
import "../panels/file_dialogs.dart";
import "../panels/file_tree.dart";
import "../panels/image_view.dart";
import "../panels/outline_panel.dart";
import "../panels/preview_panel.dart";
import "../panels/problems_panel.dart";
import "../panels/quick_open.dart";
import "../panels/reference_panel.dart";
import "../panels/references_panel.dart";
import "../panels/search_panel.dart";
import "../reference/reference_library.dart";
import "nothing_open.dart";
import "reveal.dart";
import "split_drop.dart";
import "studio_bottom_panel.dart";
import "studio_dock.dart";
import "studio_file_header.dart";
import "studio_menu_frame.dart";
import "studio_slim_row.dart";

/// A line of the command palette.
typedef _Entry = ({String label, String? key, VoidCallback run});

/// What the field above the workspace is picking.
enum _Picker { commands, symbols, all }

/// The studio window: the skin's files, the open files in tabs, the editor,
/// the problems, and the reference when it is asked for.
class SkinStudioView extends StatefulWidget {
  const SkinStudioView({
    required this.controller,
    required this.host,
    super.key,
  });

  final SkinStudioController controller;
  final SkinStudioHost host;

  @override
  State<SkinStudioView> createState() => _SkinStudioViewState();
}

class _SkinStudioViewState extends State<SkinStudioView> {
  // The panel asked for at the right; it shows while it applies.
  DockPanel? _dock;
  late final StudioLayout _layout = StudioLayout(widget.host.store);
  // What the pane with the panels shows of its picture.
  final CanvasView _view = CanvasView();
  double _dockWidth = 300;
  bool _bottomOpen = true;
  double _bottomHeight = 160;
  int _bottomTab = 0;
  // The references last listed, to bring their tab up when they are new.
  Object? _references;
  _Picker? _picker;
  // What a command asked of the editor last.
  EditorRequest? _request;
  // What the drawing editor worked in can do.
  final EditorCommands _editor = EditorCommands();
  ReferenceLibrary _library = const ReferenceLibrary.empty();
  String? _language;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final language = Localizations.localeOf(context).languageCode;
    if (language == _language) return;
    _language = language;
    unawaited(() async {
      final library = await ReferenceLibrary.load(
        DefaultAssetBundle.of(context),
        language,
      );
      if (mounted) setState(() => _library = library);
    }());
  }

  void _pick(_Picker? picker) => setState(() => _picker = picker);

  // Brings the search across files up.
  void _searchFiles() => setState(() {
    _bottomOpen = true;
    _bottomTab = 2;
  });

  void _ask(EditorCommand command) {
    final path = _c.activePath;
    if (path == null) return;
    setState(() => _request = EditorRequest(path, command));
  }

  // What the view itself can do now. The pane worked in adds its own.
  CommandStates _viewStates(SkinStudioLocalizations l10n) {
    final shown = _c.activePath ?? "";
    final script = SkinStudioController.isScript(shown);
    final text = SkinStudioController.isText(shown);
    final drawing = _panelPath != null;
    CommandState run(VoidCallback run, {bool when = true, bool? checked}) =>
        CommandState(when ? run : null, checked: checked);
    CommandState dock(DockPanel panel) => run(
      () => _toggle(panel),
      when: _applies(panel),
      checked: _shownDock == panel,
    );
    CommandState panel(String id) => run(
      () => _layout.setOpen(id, open: !_layout.isOpen(id)),
      when: drawing,
      checked: _layout.isOpen(id),
    );
    CommandState tab(int index) => run(
      () => setState(() {
        _bottomOpen = true;
        _bottomTab = index;
      }),
      when: !_drawingOnly,
    );
    CommandState ask(EditorCommand command, {required bool when}) =>
        run(() => _ask(command), when: when);
    return {
      StudioCommandId.newClassic: run(
        () => widget.host.create(SkinKind.classic),
      ),
      StudioCommandId.newModern: run(
        () => widget.host.create(SkinKind.modern),
      ),
      StudioCommandId.open: run(widget.host.open),
      StudioCommandId.openFolder: run(widget.host.openFolder),
      StudioCommandId.closeTab: run(
        () => unawaited(_closeTab(l10n, shown)),
        when: _c.activePath != null,
      ),
      StudioCommandId.closeSkin: run(widget.host.close),
      StudioCommandId.save: run(_save),
      StudioCommandId.saveAll: run(_saveAll),
      StudioCommandId.convert: CommandState(
        _switchKind,
        label: _c.project.kind == SkinKind.classic
            ? l10n.skinStudioToModern
            : l10n.skinStudioToClassic,
      ),
      StudioCommandId.export: run(() => unawaited(_export(l10n))),
      StudioCommandId.find: ask(EditorCommand.find, when: text),
      StudioCommandId.findInFiles: run(_searchFiles, when: !_drawingOnly),
      StudioCommandId.toggleComment: ask(
        EditorCommand.toggleComment,
        when: text,
      ),
      StudioCommandId.rename: ask(EditorCommand.renameSymbol, when: script),
      StudioCommandId.run: CommandState(
        script || _c.running ? () => unawaited(_toggleRun(l10n)) : null,
        label: _c.running ? l10n.skinStudioStopRun : null,
      ),
      StudioCommandId.compile: run(() => _compile(l10n), when: script),
      StudioCommandId.format: run(
        () => _c.format(shown),
        when: SkinStudioController.canFormat(shown),
      ),
      StudioCommandId.compareSaved: run(
        () => _compareSaved(l10n),
        when: text && _c.savedText(shown) != null,
      ),
      StudioCommandId.goToFile: run(() => _pick(_Picker.all)),
      StudioCommandId.goToSymbol: run(() => _pick(_Picker.symbols)),
      StudioCommandId.goToLine: ask(EditorCommand.goToLine, when: text),
      StudioCommandId.goToDefinition: ask(
        EditorCommand.goToDefinition,
        when: script || _c.isSkinXml(shown),
      ),
      StudioCommandId.findReferences: ask(
        EditorCommand.findReferences,
        when: script,
      ),
      StudioCommandId.parameterHints: ask(
        EditorCommand.parameterHints,
        when: script,
      ),
      StudioCommandId.wrapLines: run(
        () => _c.wrapLines = !_c.wrapLines,
        when: text,
        checked: _c.wrapLines,
      ),
      StudioCommandId.toggleGraphics: run(_c.toggleGraphics),
      StudioCommandId.palette: run(() => _pick(_Picker.commands)),
      StudioCommandId.files: run(
        () => setState(() => _filesOpen = !_filesOpen),
        checked: _filesOpen,
      ),
      StudioCommandId.problems: tab(0),
      StudioCommandId.console: tab(1),
      StudioCommandId.search: run(_searchFiles, when: !_drawingOnly),
      StudioCommandId.colorPanel: panel("color"),
      StudioCommandId.propertiesPanel: panel("properties"),
      StudioCommandId.layersPanel: panel("layers"),
      StudioCommandId.picturePanel: panel("preview"),
      StudioCommandId.reference: dock(DockPanel.reference),
      StudioCommandId.outline: dock(DockPanel.outline),
      StudioCommandId.debugger: dock(DockPanel.debugger),
      StudioCommandId.cursors: dock(DockPanel.cursors),
      StudioCommandId.previewPane: run(
        () => _c.togglePanel(StudioPanel.preview),
        checked: _c.openPaths.contains(StudioPanel.preview.tabId),
      ),
      StudioCommandId.splitRight: run(
        () => _c.split(Axis.horizontal),
        when: _c.canSplit,
      ),
      StudioCommandId.splitDown: run(
        () => _c.split(Axis.vertical),
        when: _c.canSplit,
      ),
      StudioCommandId.unsplit: run(_c.unsplit, when: _c.splitPair != null),
      StudioCommandId.guide: run(() => _show(DockPanel.reference)),
      StudioCommandId.preview: CommandState(
        () => unawaited(_togglePreview(l10n)),
        label: _c.previewing ? l10n.skinStudioStopPreview : null,
      ),
      StudioCommandId.editWindows: run(
        () => _c.openPanel(StudioPanel.windows),
        when: _c.project.kind == SkinKind.classic,
      ),
      StudioCommandId.consoleTab: run(
        () => _c.openPanel(StudioPanel.console),
      ),
      StudioCommandId.referenceTab: run(
        () => _c.openPanel(StudioPanel.reference),
      ),
    };
  }

  // Every command as it is now, the pane worked in having the last word.
  CommandStates _states(SkinStudioLocalizations l10n) {
    final layered = _layered;
    return {
      ..._viewStates(l10n),
      if (layered != null)
        ...layerCommands(
          layered,
          l10n,
          onChange: (change) {
            setState(change);
            unawaited(_drawn(_drawnPath!));
          },
          // The name is typed in the layer list.
          onRename: () => setState(
            () => _layout.setOpen("layers", open: true),
          ),
          onStyle: () => unawaited(
            showLayerStyle(
              context,
              document: layered,
              onPreview: setState,
              name: layerName(l10n, layered.layers[layered.active]),
              onChange: (change) {
                setState(change);
                unawaited(_drawn(_drawnPath!));
              },
            ),
          ),
        ),
      ..._editor.states,
    };
  }

  DocumentKind get _documentKind {
    final path = _c.activePath;
    if (path == null || !_holdsFile(path)) return DocumentKind.none;
    if (SkinStudioController.isText(path)) return DocumentKind.code;
    if (_c.bitmapFor(path) != null) return DocumentKind.picture;
    if (_c.cursorFor(path) != null) return DocumentKind.cursor;
    return DocumentKind.none;
  }

  void _compareSaved(SkinStudioLocalizations l10n) {
    final shown = _c.activePath!;
    unawaited(
      showDiff(
        context,
        title: l10n.skinStudioCompareSaved,
        body: l10n.skinStudioCompareBody,
        close: l10n.skinStudioClose,
        lines: lineDiff(_c.savedText(shown)!, _c.textOf(shown)),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _c.keepIn(widget.host.store);
    _watch(_c);
  }

  @override
  void dispose() {
    _layout.dispose();
    _view.dispose();
    _editor.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(SkinStudioView old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      _c.keepIn(widget.host.store);
      _watch(_c);
    }
  }

  // A script that stops brings the debugger up at its line.
  void _watch(SkinStudioController controller) {
    controller.debug.onOutput = controller.log;
    controller.debug.onPaused = () {
      if (!mounted) return;
      final at = controller.debug.stop?.position;
      if (at != null) controller.revealAt(at.file, at.line, at.column);
      setState(() => _dock = DockPanel.debugger);
    };
  }

  String? _status;
  bool _filesOpen = true;
  // Whether the bar saying that saving does not export is up.
  bool _explaining = false;

  SkinStudioController get _c => widget.controller;

  // The conversion being asked about.
  ConversionResult? _conversion;

  void _switchKind() => setState(
    () => _conversion = _c.project.kind == SkinKind.classic
        ? _c.project.toModern()
        : _c.project.toClassic(),
  );

  // The file shown, when it is one that is drawn.
  String? get _drawnPath {
    final path = _c.activePath;
    return path == null ||
            !_holdsFile(path) ||
            SkinStudioController.isText(path)
        ? null
        : path;
  }

  // The picture that has layers: the bitmap shown, or the cursor's frame.
  BitmapDocument? get _layered {
    final path = _drawnPath;
    if (path == null) return null;
    return _c.bitmapFor(path) ?? _c.cursorFor(path)?.art.picture;
  }

  bool _applies(DockPanel panel) => switch (panel) {
    DockPanel.outline => SkinStudioController.isScript(_c.activePath ?? ""),
    DockPanel.debugger => _c.project.kind == SkinKind.modern,
    DockPanel.reference || DockPanel.cursors => true,
  };

  DockPanel? get _shownDock {
    final dock = _dock;
    return dock != null && _applies(dock) ? dock : null;
  }

  // Opens [panel], or closes it if it is the one shown.
  void _toggle(DockPanel panel) =>
      _shownDock == panel ? setState(() => _dock = null) : _show(panel);

  // Once the reference has been opened, nothing points at it again.
  void _show(DockPanel panel) {
    if (panel == DockPanel.reference) {
      _layout.setOn(_referenceSeen, on: true);
    }
    setState(() => _dock = panel);
  }

  static const String _referenceSeen = "reference seen";

  // The pane the panels are in: the last one that shows a drawing.
  String? get _panelPath {
    bool drawn(String? path) =>
        path != null &&
        _holdsFile(path) &&
        !SkinStudioController.isText(path) &&
        (_c.bitmapFor(path) != null || _c.cursorFor(path) != null);
    final pair = _c.splitPair;
    if (pair == null) return drawn(_c.activePath) ? _c.activePath : null;
    return drawn(pair.$2) ? pair.$2 : (drawn(pair.$1) ? pair.$1 : null);
  }

  // Whether every pane shows a drawing, so that there is nothing for the
  // problems and console panel to say.
  bool get _drawingOnly {
    final pair = _c.splitPair;
    final shown = pair == null ? [_c.activePath] : [pair.$1, pair.$2];
    return shown.every(
      (path) =>
          path != null &&
          _holdsFile(path) &&
          !SkinStudioController.isText(path) &&
          (_c.bitmapFor(path) != null || _c.cursorFor(path) != null),
    );
  }

  // The panels about the drawing in the pane at [path], following the active
  // file where that is drawn too.
  List<EditorPanel> _editorPanels(SkinStudioLocalizations l10n, String path) {
    final shown = _layered == null ? path : _drawnPath!;
    final cursor = _c.cursorFor(shown);
    final picture = _c.bitmapFor(shown) ?? cursor!.art.picture;
    EditorPanel panel(
      String id,
      String title,
      IconData icon,
      WidgetBuilder builder, {
      double height = 220,
      double? contentHeight,
      DockableToolbarDockEdge edge = DockableToolbarDockEdge.right,
      bool Function()? when,
      double? share,
    }) => EditorPanel(
      when: when,
      share: share,
      edge: edge,
      id: id,
      title: title,
      icon: icon,
      height: height,
      contentHeight: contentHeight,
      open: _layout.isOpen(id),
      onToggle: () => _layout.setOpen(id, open: !_layout.isOpen(id)),
      builder: builder,
    );
    final windows = _c.project.kind == SkinKind.classic
        ? windowsOf(_sheetName(shown))
        : const <ClassicWindow>[];
    // The layers are given their rows and buttons before the preview grows,
    // which in a short window is left little more than its heading. Both are
    // about how tall the side is.
    final room = max(96.0, MediaQuery.sizeOf(context).height - 230);
    final previewRoom = max(48.0, min(room - 340, room / 2));
    return [
      panel(
        "color",
        l10n.skinStudioColor,
        Icons.palette_outlined,
        height: 400,
        contentHeight: ColorPicker.minSize.height,
        // A column of its own: panels docked to a side share its height.
        edge: DockableToolbarDockEdge.left,
        (context) => ColorPicker(paint: _c.paint, palette: picture.palette()),
      ),
      panel(
        "properties",
        l10n.skinStudioProperties,
        Icons.tune,
        height: 260,
        // Beside the color, and clear of the layers.
        edge: DockableToolbarDockEdge.left,
        // A shape, a gradient and a mask being edited have properties.
        when: () =>
            picture.art != null || picture.editingMask || picture.editingVector,
        (context) => PropertiesPanel(
          document: picture,
          onChange: (change) {
            setState(change);
            unawaited(_drawn(shown));
          },
        ),
      ),
      panel(
        "layers",
        l10n.skinStudioLayers,
        Icons.layers_outlined,
        share: room - previewRoom,
        (context) => LayerPanel(
          document: picture,
          onPreview: setState,
          onChange: (change) {
            setState(change);
            unawaited(_drawn(shown));
          },
        ),
      ),
      if (shown == StudioPanel.windows.tabId)
        panel(
          "sprites",
          l10n.skinStudioSprites,
          Icons.grid_view_outlined,
          height: 360,
          share: previewRoom * 2,
          (context) => SpritesPanel(
            windows: _c.artWindows,
            shown: _c.artChosen,
            onWindow: _c.setArtWindow,
            onSet: _c.setArtParts,
          ),
        )
      else
        panel(
          "preview",
          l10n.skinStudioPicturePreview,
          Icons.visibility_outlined,
          height: windows.isNotEmpty && _c.windowShown ? 300 : 160,
          share: previewRoom,
          (context) => _PicturePanel(
            controller: _c,
            view: _view,
            picture: picture,
            cursor: cursor,
            sheet: shown,
            windows: windows,
          ),
        ),
    ];
  }

  List<BottomTab> _bottomTabs(SkinStudioLocalizations l10n) {
    final problems = [
      ..._c.allProblems,
      ..._xmlProblems(_c, l10n, _c.activePath),
    ];
    final count = ProblemsPanel.count(problems, _c.issues);
    final references = _c.references;
    return [
      BottomTab(
        label: count == 0
            ? l10n.skinStudioProblems
            : l10n.skinStudioProblemsCount(count),
        body: ProblemsPanel(
          problems: problems,
          issues: _c.issues,
          onGoTo: _c.revealAt,
        ),
      ),
      BottomTab(
        label: l10n.skinStudioConsole,
        actions: [
          PlatformIconButton(
            tooltip: l10n.skinStudioOpenInTab,
            icon: const PlatformGlyph(Icons.open_in_new, size: 16),
            visualDensity: VisualDensity.compact,
            onPressed: () => _c.openPanel(StudioPanel.console),
          ),
          PlatformTextButton(
            onPressed: _c.consoleLines.isEmpty ? null : _c.clearConsole,
            child: Text(l10n.skinStudioClearConsole),
          ),
        ],
        body: ConsolePanel(
          lines: _c.consoleLines,
          onClear: _c.clearConsole,
          heading: false,
        ),
      ),
      BottomTab(
        label: l10n.skinStudioSearchTab,
        body: SearchPanel(controller: _c),
      ),
      if (references != null)
        BottomTab(
          label: l10n.skinStudioReferencesTab,
          body: ReferencesPanel(
            references: references,
            onGoTo: _c.revealAt,
            onClose: _c.closeReferences,
          ),
        ),
    ];
  }

  // New references bring their tab up; closing them goes back to problems.
  void _followReferences() {
    final references = _c.references;
    if (identical(references, _references)) return;
    _references = references;
    if (references != null) {
      _bottomOpen = true;
      _bottomTab = 3;
    } else if (_bottomTab == 3) {
      _bottomTab = 0;
    }
  }

  Future<void> _fileAction(
    SkinStudioLocalizations l10n,
    FileAction action,
    String? path,
    String folder,
  ) async {
    switch (action) {
      case FileAction.newScript:
        await _newFile(
          l10n,
          l10n.skinStudioNewScript,
          folder.isEmpty ? "scripts/new.m" : "$folder/new.m",
        );
      case FileAction.newXml:
        await _newFile(
          l10n,
          l10n.skinStudioNewXml,
          folder.isEmpty ? "new.xml" : "$folder/new.xml",
        );
      case FileAction.newClassic:
        final name = path!;
        final sheet = classicSheet(name.split(".").first);
        _c.createFile(
          name,
          size: sheet == null ? (64, 64) : (sheet.width, sheet.height),
        );
      case FileAction.newFile:
        await _newFile(
          l10n,
          l10n.skinStudioNewFile,
          folder.isEmpty ? "" : "$folder/",
        );
      case FileAction.addFont:
        final controller = _c;
        final picked = await widget.host.pickFonts();
        if (!mounted || _c != controller) return;
        addSkinFonts(controller, l10n, picked, folder: folder);
      case FileAction.newReadme:
      case FileAction.newLicense:
        final name = action == FileAction.newReadme
            ? SkinStudioController.readmeName
            : SkinStudioController.licenseName;
        _c.createFile(folder.isEmpty ? name : "$folder/$name");
      case FileAction.duplicate:
        _c.duplicateFile(path!);
      case FileAction.copy:
        _c.copyFile(path!);
      case FileAction.paste:
        _c.pasteFile(folder);
      case FileAction.rename:
        final name = await askFileName(
          context,
          title: l10n.skinStudioRename,
          body: l10n.skinStudioFilePath,
          confirm: l10n.skinStudioRename,
          cancel: l10n.skinStudioCancel,
          initial: path!,
        );
        if (name == null || !mounted) return;
        if (!_c.renameFile(path, name)) {
          setState(() => _status = l10n.skinStudioNameTaken(name));
        }
      case FileAction.delete:
        final yes = await askToConfirm(
          context,
          title: l10n.skinStudioDeleteTitle(path!.split("/").last),
          body: l10n.skinStudioDeleteBody,
          confirm: l10n.skinStudioDelete,
          cancel: l10n.skinStudioCancel,
          danger: true,
        );
        if (yes && mounted) _c.deleteFile(path);
    }
  }

  Future<void> _newFile(
    SkinStudioLocalizations l10n,
    String title,
    String initial,
  ) async {
    final name = await askFileName(
      context,
      title: title,
      body: l10n.skinStudioFilePath,
      confirm: l10n.skinStudioCreate,
      cancel: l10n.skinStudioCancel,
      initial: initial,
    );
    if (name == null || name.isEmpty || !mounted) return;
    var size = (64, 64);
    final lower = name.toLowerCase();
    if (lower.endsWith(".png") || lower.endsWith(".bmp")) {
      final asked = await askCanvasSize(
        context,
        width: size.$1,
        height: size.$2,
        anchored: false,
      );
      if (asked == null || !mounted) return;
      size = (asked.width, asked.height);
    }
    if (_c.createFile(name, size: size) == null) {
      setState(() => _status = l10n.skinStudioNameTaken(name));
    }
  }

  Future<void> _openRecent(SkinStudioLocalizations l10n, String path) async {
    final failed = await widget.host.openPath(path);
    if (failed == null || !mounted) return;
    setState(() => _status = l10n.skinStudioWelcomeOpenFailed(failed));
  }

  Future<void> _putOn() =>
      widget.host.preview(_c.project, onFolder: _c.debug.debugIn);

  /// Writes a drawn bitmap, and shows it in the player when the skin is on.
  Future<void> _drawn(String path) async {
    _c.commit(path);
    if (_c.previewing) await _putOn();
  }

  // Saves [path], the file shown unless said otherwise. A project in no file
  // yet can only be written whole.
  Future<void> _save([String? path]) async {
    if (_c.neverSaved) return _saveAll();
    var file = path ?? _c.activePath;
    // The windows are cut into many bitmaps, saved together with them.
    if (file == StudioPanel.windows.tabId) return _saveAll();
    if (file != null && !_c.isDirty(file)) file = null;
    if (file == null && !_c.hasMovedFiles) return;
    if (await _write(() => _c.snapshotSaving(file))) _c.markFileSaved(file);
  }

  Future<void> _saveAll() async {
    if (await _write(_c.snapshot)) _c.markSaved();
  }

  // Whether the host saved [snapshot]. The first save of a skin never exported
  // says that saving does not export it, and the file keeps that it was said.
  Future<bool> _write(SkinStudioFile Function() snapshot) async {
    final controller = _c;
    final explain =
        !controller.saveExplained &&
        controller.exportState == ExportState.never;
    if (explain) controller.saveExplained = true;
    final saved = await widget.host.save(snapshot());
    if (explain) {
      if (!saved) {
        controller.saveExplained = false;
      } else if (mounted) {
        setState(() => _explaining = true);
      }
    }
    return saved;
  }

  // Closes the tab of [path], asking first what to do with its changes.
  Future<void> _closeTab(SkinStudioLocalizations l10n, String path) async {
    if (!_c.isDirty(path)) return _c.close(path);
    final answer = await askAboutChanges(
      context,
      title: l10n.skinStudioCloseFileTitle(path.split("/").last),
      body: l10n.skinStudioCloseFileBody,
      save: l10n.skinStudioSave,
      discard: l10n.skinStudioDontSave,
      cancel: l10n.skinStudioCancel,
    );
    if (!mounted) return;
    switch (answer) {
      case LeaveAnswer.cancel:
        return;
      case LeaveAnswer.discard:
        _c.revert(path);
      case LeaveAnswer.save:
        await _save(path);
        // The save dialog of a project in no file yet was cancelled.
        if (_c.isDirty(path)) return;
    }
    _c.close(path);
  }

  Future<void> _export(SkinStudioLocalizations l10n) async {
    final errors = _c.check();
    if (errors > 0) {
      final message = l10n.skinStudioExportBlocked(errors);
      _c.log(message, ConsoleSeverity.error);
      setState(() => _status = message);
      return;
    }
    setState(() => _status = null);
    final controller = _c;
    final Uint8List bytes = controller.project.exportArchive(onlyUsed: true);
    final unused = controller.project.unusedFiles();
    // Of what is packed: the skin can change while the dialog is open.
    final packed = controller.project.fingerprint;
    final exported = await widget.host.export(
      bytes,
      "${controller.project.name}${controller.project.archiveSuffix}",
    );
    // Another project may have opened while the dialog was up.
    if (!exported || !mounted || _c != controller) return;
    controller.markExported(packed);
    if (unused.isNotEmpty) {
      controller.log(
        l10n.skinStudioLeftOut(unused.length, unused.join(", ")),
      );
    }
    // With changes unsaved, the next save carries it.
    if (!controller.hasUnsavedChanges) {
      await widget.host.keep(controller.snapshot());
    }
  }

  // Runs the script shown, loading it into a copy of the skin where the skin
  // doesn't, and shows what it says in the console; or ends that run.
  Future<void> _toggleRun(SkinStudioLocalizations l10n) async {
    if (_c.running) {
      await _stopRun();
      _c.log(l10n.skinStudioRunStopped);
      return;
    }
    final path = _c.activePath;
    if (path == null || !path.toLowerCase().endsWith(".m")) return;
    if (_c.previewing) await _togglePreview(l10n);
    final errors = _c.compileAll();
    if (errors > 0) {
      final message = l10n.skinStudioCompileFailed(errors);
      _c.log(message, ConsoleSeverity.error);
      setState(() => _status = message);
      return;
    }
    final maki = "${path.substring(0, path.length - 2)}.maki";
    _c.debug
      ..detach()
      ..attach();
    _c.running = true;
    _c.log(l10n.skinStudioRunStarted(path.split("/").last));
    setState(() {
      _status = null;
      _bottomOpen = true;
      _bottomTab = 1;
    });
    try {
      await widget.host.runScripts(
        _c.project.loading(maki),
        onFolder: _c.debug.debugIn,
      );
    } on Object catch (error) {
      _c.log(l10n.skinStudioRunFailed("$error"), ConsoleSeverity.error);
      await _stopRun();
    }
  }

  // Takes away the message shown: the studio's own, or else what could not be
  // read.
  void _dismiss(Object? problem) {
    if (_status == null && problem != null) return _c.dismissProblem();
    setState(() => _status = null);
  }

  Future<void> _stopRun() async {
    _c.debug.detach();
    await widget.host.stopScripts();
    _c.running = false;
  }

  Future<void> _togglePreview(SkinStudioLocalizations l10n) async {
    if (_c.running) await _stopRun();
    if (_c.previewing) {
      _c.debug.detach();
      await widget.host.stopPreview();
      _c.previewing = false;
      _c.log(l10n.skinStudioPreviewStopped);
      return;
    }
    final errors = _c.compileAll();
    if (errors > 0) {
      final message = l10n.skinStudioCompileFailed(errors);
      _c.log(message, ConsoleSeverity.error);
      setState(() => _status = message);
      return;
    }
    _c.debug.attach();
    await _putOn();
    _c.previewing = true;
    _c.log(l10n.skinStudioPreviewStarted);
    setState(() => _status = null);
  }

  // Shows the tab [by] places along from the one in front, going round.
  void _cycleTabs(int by) {
    final tabs = _c.openPaths;
    final at = tabs.indexOf(_c.activePath ?? "");
    if (at >= 0) _c.activate(tabs[(at + by) % tabs.length]);
  }

  void _compile(SkinStudioLocalizations l10n) {
    final outcome = _c.compileActive();
    final (message, severity) = switch (outcome) {
      Compiled(:final file) => (
        l10n.skinStudioCompiled(file.split("/").last),
        ConsoleSeverity.info,
      ),
      CompileFailed(:final errors) => (
        l10n.skinStudioCompileFailed(errors),
        ConsoleSeverity.error,
      ),
      NotAScript() => (l10n.skinStudioNotAScript, ConsoleSeverity.warning),
    };
    _c.log(message, severity);
    setState(() => _status = message);
  }

  @override
  Widget build(BuildContext context) => StudioTheme(
    // Under the theme, so that dialogs and menus opened from here take it.
    child: Builder(
      builder: (context) {
        return Localizations.override(
          context: context,
          delegates: const [SkinStudioLocalizations.delegate],
          child: Builder(
            builder: (context) {
              final l10n = SkinStudioLocalizations.of(context);
              return CallbackShortcuts(
                bindings: {
                  const SingleActivator(
                    LogicalKeyboardKey.tab,
                    control: true,
                  ): () =>
                      _cycleTabs(1),
                  const SingleActivator(
                    LogicalKeyboardKey.tab,
                    control: true,
                    shift: true,
                  ): () =>
                      _cycleTabs(-1),
                },
                child: ListenableBuilder(
                  listenable: Listenable.merge([
                    _c,
                    _c.debug,
                    _layout,
                    _editor,
                  ]),
                  builder: (context, _) {
                    _followReferences();
                    final script = SkinStudioController.isScript(
                      _c.activePath ?? "",
                    );
                    return PlatformMaterial(
                      color: context.amped.background,
                      child: Stack(
                        children: [
                          StudioMenuFrame(
                            host: widget.host,
                            states: () => _states(l10n),
                            onOpenRecent: (path) => _openRecent(l10n, path),
                            document: _documentKind,
                            child: Stack(
                              children: [
                                Column(
                                  children: [
                                    StudioSlimRow(
                                      kind: _c.project.kind,
                                      name: _c.project.name,
                                      previewing: _c.previewing,
                                      exportState: _c.exportState,
                                      onPreview: () => _togglePreview(l10n),
                                      onExport: () => _export(l10n),
                                    ),
                                    if (_conversion != null)
                                      ConvertPanel(
                                        result: _conversion!,
                                        onConvert: (project) {
                                          setState(() => _conversion = null);
                                          widget.host.adopt(project);
                                        },
                                        onClose: () =>
                                            setState(() => _conversion = null),
                                      ),
                                    if (_explaining &&
                                        _c.exportState != ExportState.current)
                                      _ExportBanner(
                                        onExport: () => _export(l10n),
                                        onClose: () =>
                                            setState(() => _explaining = false),
                                      ),
                                    const PlatformDivider(height: 1),
                                    Expanded(
                                      child: Row(
                                        children: [
                                          Reveal(
                                            open: _filesOpen,
                                            axis: Axis.horizontal,
                                            child: SizedBox(
                                              width: 220,
                                              child: SkinFileTree(
                                                files: _c.project.files,
                                                activePath: _c.activePath,
                                                onOpen: _c.browse,
                                                onHide: () => setState(
                                                  () => _filesOpen = false,
                                                ),
                                                scripts:
                                                    _c.project.kind ==
                                                    SkinKind.modern,
                                                classic:
                                                    _c.project.kind ==
                                                    SkinKind.classic,
                                                canPaste: _c.canPasteFile,
                                                onAction:
                                                    (
                                                      action, {
                                                      path,
                                                      folder = "",
                                                    }) => unawaited(
                                                      _fileAction(
                                                        l10n,
                                                        action,
                                                        path,
                                                        folder,
                                                      ),
                                                    ),
                                              ),
                                            ),
                                          ),
                                          if (!_filesOpen)
                                            Align(
                                              alignment: Alignment.topCenter,
                                              child: PlatformIconButton(
                                                tooltip:
                                                    l10n.skinStudioShowFiles,
                                                icon: const PlatformGlyph(
                                                  Icons.chevron_right,
                                                  size: 18,
                                                ),
                                                visualDensity:
                                                    VisualDensity.compact,
                                                onPressed: () => setState(
                                                  () => _filesOpen = true,
                                                ),
                                              ),
                                            ),
                                          const PlatformVerticalDivider(
                                            width: 1,
                                          ),
                                          Expanded(
                                            child: Column(
                                              children: [
                                                if (_c.openPaths.isNotEmpty)
                                                  DragTarget<String>(
                                                    onWillAcceptWithDetails:
                                                        (drag) =>
                                                            drag.data ==
                                                                _c
                                                                    .splitPair
                                                                    ?.$1 ||
                                                            drag.data ==
                                                                _c
                                                                    .splitPair
                                                                    ?.$2,
                                                    onAcceptWithDetails: (
                                                      drag,
                                                    ) => _c.undock(drag.data),
                                                    builder: (context, _, _) => ColoredBox(
                                                      color: Colors.transparent,
                                                      child: StudioTabStrip(
                                                        tabs: [
                                                          for (final path
                                                              in _c.openPaths)
                                                            if (path !=
                                                                _c.dockedPath)
                                                              StudioTab(
                                                                id: path,
                                                                title: switch (StudioPanel.of(
                                                                  path,
                                                                )) {
                                                                  final panel? =>
                                                                    _panelTitle(
                                                                      l10n,
                                                                      panel,
                                                                    ),
                                                                  null =>
                                                                    path
                                                                        .split(
                                                                          "/",
                                                                        )
                                                                        .last,
                                                                },
                                                                unsaved: _c
                                                                    .isDirty(
                                                                      path,
                                                                    ),
                                                                preview: _c
                                                                    .isPreviewTab(
                                                                      path,
                                                                    ),
                                                                error: _c
                                                                    .hasError(
                                                                      path,
                                                                    ),
                                                              ),
                                                        ],
                                                        onMove: _c.move,
                                                        errorLabel: l10n
                                                            .skinStudioFileHasErrors,
                                                        activeId:
                                                            _c.dockedPath ==
                                                                _c.activePath
                                                            ? (_c.splitPair!.$1 ==
                                                                      _c.dockedPath
                                                                  ? _c
                                                                        .splitPair!
                                                                        .$2
                                                                  : _c
                                                                        .splitPair!
                                                                        .$1)
                                                            : _c.activePath,
                                                        markedIds:
                                                            _c.markedPaths,
                                                        onMark: _c.pick,
                                                        onActivate: _c.activate,
                                                        onClose: (path) =>
                                                            _closeTab(
                                                              l10n,
                                                              path,
                                                            ),
                                                        unsavedLabel: l10n
                                                            .skinStudioUnsaved,
                                                        closeLabel: l10n
                                                            .skinStudioCloseTab,
                                                      ),
                                                    ),
                                                  ),
                                                ValueListenableBuilder(
                                                  valueListenable: _c.problem,
                                                  builder: (context, problem, _) {
                                                    final status =
                                                        _status ??
                                                        (problem == null ||
                                                                problem.path !=
                                                                    _c.activePath
                                                            ? null
                                                            : problem.unread
                                                            ? l10n.skinStudioLayersUnread(
                                                                problem.file,
                                                              )
                                                            : problem
                                                                  .file
                                                                  .isEmpty
                                                            ? l10n.skinStudioPickFailed
                                                            : l10n.skinStudioPlaceFailed(
                                                                problem.file,
                                                              ));
                                                    if (!SkinStudioController.isText(
                                                          _c.activePath ?? "",
                                                        ) &&
                                                        (status ?? "")
                                                            .isEmpty) {
                                                      return const SizedBox.shrink();
                                                    }
                                                    return StudioFileHeader(
                                                      status: status,
                                                      onDismiss:
                                                          (status ?? "").isEmpty
                                                          ? null
                                                          : () => _dismiss(
                                                              problem,
                                                            ),
                                                      running: _c.running,
                                                      wrap: _c.wrapLines,
                                                      onWrap:
                                                          SkinStudioController.isText(
                                                            _c.activePath ?? "",
                                                          )
                                                          ? () => _c.wrapLines =
                                                                !_c.wrapLines
                                                          : null,
                                                      onRun:
                                                          script || _c.running
                                                          ? () =>
                                                                _toggleRun(l10n)
                                                          : null,
                                                      onCompile: script
                                                          ? () => _compile(l10n)
                                                          : null,
                                                      onFormat:
                                                          SkinStudioController.canFormat(
                                                            _c.activePath ?? "",
                                                          )
                                                          ? () => _c.format(
                                                              _c.activePath!,
                                                            )
                                                          : null,
                                                    );
                                                  },
                                                ),
                                                Expanded(
                                                  child: SplitDrop(
                                                    accepts: _c.canDock,
                                                    onDrop: _c.dock,
                                                    child: _Workspace(
                                                      titleOf: (panel) =>
                                                          _panelTitle(
                                                            l10n,
                                                            panel,
                                                          ),
                                                      controller: _c,
                                                      host: widget.host,
                                                      commands: _editor,
                                                      onSave: _save,
                                                      onCompile: () =>
                                                          _compile(l10n),
                                                      onDrawn: _drawn,
                                                      pointAtReference:
                                                          _shownDock == null &&
                                                          !_layout.isOn(
                                                            _referenceSeen,
                                                          ),
                                                      pickImages: widget
                                                          .host
                                                          .pickImages,
                                                      pickPicture: widget
                                                          .host
                                                          .pickPicture,
                                                      describe:
                                                          _library.describe,
                                                      describeClass: _library
                                                          .describeClass,
                                                      request: _request,
                                                      onFrame: () =>
                                                          setState(() {}),
                                                      onShowColors: () =>
                                                          _layout.setOpen(
                                                            "color",
                                                            open: true,
                                                          ),
                                                      layout: _layout,
                                                      view: _view,
                                                      panelPath: _panelPath,
                                                      panels: _panelPath == null
                                                          ? const []
                                                          : _editorPanels(
                                                              l10n,
                                                              _panelPath!,
                                                            ),
                                                    ),
                                                  ),
                                                ),
                                                Reveal(
                                                  open: !_drawingOnly,
                                                  axis: Axis.vertical,
                                                  child: StudioBottomPanel(
                                                    tabs: _bottomTabs(l10n),
                                                    selected: _bottomTab,
                                                    open: _bottomOpen,
                                                    height: _bottomHeight,
                                                    onSelect: (i) =>
                                                        setState(() {
                                                          _bottomTab = i;
                                                          _bottomOpen = true;
                                                        }),
                                                    onToggle: () => setState(
                                                      () => _bottomOpen =
                                                          !_bottomOpen,
                                                    ),
                                                    onResize: (by) => setState(
                                                      () => _bottomHeight =
                                                          (_bottomHeight + by)
                                                              .clamp(
                                                                60,
                                                                500,
                                                              ),
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          StudioDock(
                                            panels: [
                                              for (final panel
                                                  in DockPanel.values)
                                                if (_applies(panel)) panel,
                                            ],
                                            shown: _shownDock,
                                            width: _dockWidth,
                                            body: _shownDock == null
                                                ? null
                                                : _DockBody(
                                                    panel: _shownDock!,
                                                    controller: _c,
                                                    host: widget.host,
                                                    onReferenceTab: () {
                                                      setState(
                                                        () => _dock = null,
                                                      );
                                                      _c.openPanel(
                                                        StudioPanel.reference,
                                                      );
                                                    },
                                                  ),
                                            onToggle: _toggle,
                                            onResize: (by) => setState(
                                              () => _dockWidth =
                                                  (_dockWidth + by).clamp(
                                                    200,
                                                    600,
                                                  ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                if (_picker case final picker?)
                                  _Palette(
                                    onClose: () => _pick(null),
                                    child: switch (picker) {
                                      _Picker.commands ||
                                      _Picker.all => QuickPick<_Entry>(
                                        items: [
                                          for (final (id, state)
                                              in paletteCommands(
                                                _states(l10n),
                                              ))
                                            if (id != StudioCommandId.palette)
                                              (
                                                label:
                                                    state.label ??
                                                    id.label(l10n),
                                                key: id.keyText(
                                                  defaultTargetPlatform,
                                                  MaterialLocalizations.of(
                                                    context,
                                                  ),
                                                ),
                                                run: state.run!,
                                              ),
                                          if (picker == _Picker.all)
                                            for (final path
                                                in _c.project.files.paths)
                                              (
                                                label: path,
                                                key: null,
                                                run: () => _c.open(path),
                                              ),
                                        ],
                                        label: (entry) => entry.label,
                                        detail: (entry) => entry.key ?? "",
                                        hint: l10n.skinStudioCommandHint,
                                        onPick: (entry) {
                                          _pick(null);
                                          entry.run();
                                        },
                                        onClose: () => _pick(null),
                                      ),
                                      _Picker.symbols => QuickPick<MakiSymbol>(
                                        items: _c.projectSymbols(),
                                        label: (symbol) => symbol.name,
                                        detail: (symbol) => symbol.path,
                                        hint: l10n.skinStudioGoToSymbol,
                                        onPick: (symbol) {
                                          _pick(null);
                                          _c.revealAt(
                                            symbol.path,
                                            symbol.line,
                                            symbol.column,
                                          );
                                        },
                                        onClose: () => _pick(null),
                                      ),
                                    },
                                  ),
                              ],
                            ),
                          ),
                          if (_c.asking)
                            Positioned.fill(
                              child: _LeaveDialog(
                                count: _c.unsavedCount,
                                onAnswer: _c.answerLeave,
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                ),
              );
            },
          ),
        );
      },
    ),
  );
}

/// The picture as it is, or the whole windows it is a part of, with every
/// layer.
class _PicturePanel extends StatelessWidget {
  const _PicturePanel({
    required this.controller,
    required this.view,
    required this.picture,
    required this.cursor,
    required this.sheet,
    required this.windows,
  });

  final SkinStudioController controller;
  final CanvasView view;
  final BitmapDocument picture;
  final CursorDocument? cursor;

  /// The path of the picture's file.
  final String sheet;

  /// The classic windows the picture builds; none for other pictures.
  final List<ClassicWindow> windows;

  // A cursor moves as it will, until the editor shows only part of it.
  @override
  Widget build(BuildContext context) {
    final l10n = SkinStudioLocalizations.of(context);
    final whole = windows.isNotEmpty && controller.windowShown;
    final cursor = this.cursor;
    return LayoutBuilder(
      // Given way to the panels above it, there is no room for anything.
      builder: (context, constraints) => constraints.maxHeight < 64
          ? const SizedBox.shrink()
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (windows.isNotEmpty)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      PlatformIconButton(
                        tooltip: l10n.skinStudioEditWindows,
                        icon: const PlatformGlyph(
                          Icons.wallpaper_outlined,
                          size: 18,
                        ),
                        visualDensity: VisualDensity.compact,
                        onPressed: () =>
                            controller.openPanel(StudioPanel.windows),
                      ),
                      PlatformIconButton(
                        tooltip: l10n.skinStudioShowWindow,
                        isSelected: whole,
                        icon: const PlatformGlyph(Icons.web_asset, size: 18),
                        visualDensity: VisualDensity.compact,
                        onPressed: controller.toggleWindow,
                      ),
                    ],
                  ),
                Expanded(
                  child: whole
                      ? ClassicWindowView(
                          listColors: controller.listColors,
                          windows: windows,
                          sheet: (name) {
                            final at = controller.sheetPath(name);
                            return at == null ? null : controller.bitmapFor(at);
                          },
                          picked: controller.linkedRegion(sheet),
                          cursor: (name) {
                            final files = controller.project.files;
                            final at =
                                files.resolve("$name.ani") ??
                                files.resolve("$name.cur");
                            final art = at == null
                                ? null
                                : controller.cursorFor(at)?.art;
                            return art == null
                                ? null
                                : (
                                    picture: art.picture,
                                    x: art.hotspotX,
                                    y: art.hotspotY,
                                  );
                          },
                          onPick: (sprite) {
                            final at = controller.sheetPath(sprite.sheet);
                            if (at == null) return;
                            controller
                              ..open(at)
                              ..pickRegion(at, sprite.id);
                          },
                        )
                      : ListenableBuilder(
                          listenable: view,
                          builder: (context, _) =>
                              cursor == null ||
                                  ViewportPainter(view.visible, picture).zoomed
                              ? PicturePreview(picture: picture, view: view)
                              : Padding(
                                  padding: const EdgeInsets.all(8),
                                  child: FittedBox(
                                    child: CursorPreview(
                                      frames: [
                                        for (var i = 0; i < cursor.length; i++)
                                          (
                                            cursor.artAt(i).picture,
                                            cursor.jiffiesAt(i),
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                        ),
                ),
              ],
            ),
    );
  }
}

/// The command palette, floating over the studio; a press beside it closes it.
class _Palette extends StatelessWidget {
  const _Palette({required this.onClose, required this.child});

  final VoidCallback onClose;
  final Widget child;

  @override
  Widget build(BuildContext context) => Positioned.fill(
    child: Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onTap: onClose,
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 48, 16, 16),
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: PlatformMaterial(
                elevation: 12,
                borderRadius: BorderRadius.circular(8),
                clipBehavior: Clip.antiAlias,
                child: child,
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

/// What is in the dock's shown panel.
class _DockBody extends StatelessWidget {
  const _DockBody({
    required this.panel,
    required this.controller,
    required this.host,
    required this.onReferenceTab,
  });

  final DockPanel panel;
  final SkinStudioController controller;
  final SkinStudioHost host;
  final VoidCallback onReferenceTab;

  @override
  Widget build(BuildContext context) {
    final path = controller.activePath ?? "";
    return switch (panel) {
      DockPanel.reference => ReferencePanel(
        kind: controller.project.kind,
        onOpenInTab: onReferenceTab,
        request: controller.referenceRequest,
      ),
      DockPanel.outline => OutlinePanel(
        symbols: controller.outlineOf(path),
        onGoTo: controller.revealAt,
      ),
      DockPanel.debugger => DebugPanel(
        session: controller.debug,
        onGoTo: controller.revealAt,
      ),
      DockPanel.cursors => CursorPanel(
        controller: controller,
        pickCursor: host.pickCursor,
      ),
    };
  }
}

/// The question about changes that are not saved, over the dimmed window.
class _LeaveDialog extends StatelessWidget {
  const _LeaveDialog({required this.count, required this.onAnswer});

  final int count;
  final ValueChanged<LeaveAnswer> onAnswer;

  @override
  Widget build(BuildContext context) {
    final l10n = SkinStudioLocalizations.of(context);
    final theme = Theme.of(context);
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            onAnswer(LeaveAnswer.cancel),
      },
      // The keyboard stays with the question.
      child: FocusScope(
        autofocus: true,
        child: Stack(
          children: [
            const ModalBarrier(color: Color(0x99000000), dismissible: false),
            Center(
              child: Semantics(
                scopesRoute: true,
                namesRoute: true,
                explicitChildNodes: true,
                label: l10n.skinStudioLeaveTitle,
                child: PlatformMaterial(
                  key: const ValueKey("leave dialog"),
                  elevation: 16,
                  borderRadius: BorderRadius.circular(10),
                  color: theme.colorScheme.surfaceContainerHighest,
                  child: SizedBox(
                    width: 360,
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: 12,
                        children: [
                          Text(
                            l10n.skinStudioLeaveTitle,
                            style: theme.textTheme.titleMedium,
                          ),
                          Text(l10n.skinStudioLeaveBody(count)),
                          OverflowBar(
                            alignment: MainAxisAlignment.end,
                            spacing: 8,
                            children: [
                              StudioButton(
                                label: l10n.skinStudioDontSave,
                                onPressed: () => onAnswer(LeaveAnswer.discard),
                              ),
                              StudioButton(
                                label: l10n.skinStudioCancel,
                                onPressed: () => onAnswer(LeaveAnswer.cancel),
                              ),
                              StudioButton(
                                label: l10n.skinStudioSave,
                                autofocus: true,
                                onPressed: () => onAnswer(LeaveAnswer.save),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Says once that saving keeps the project and does not export the skin.
class _ExportBanner extends StatelessWidget {
  const _ExportBanner({required this.onExport, required this.onClose});

  final VoidCallback onExport;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final l10n = SkinStudioLocalizations.of(context);
    return Container(
      color: Theme.of(context).colorScheme.secondaryContainer,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Row(
        spacing: 12,
        children: [
          Expanded(child: Text(l10n.skinStudioExportHint)),
          StudioButton(label: l10n.skinStudioExport, onPressed: onExport),
          PlatformIconButton(
            tooltip: l10n.skinStudioClose,
            icon: const PlatformGlyph(Icons.close, size: 16),
            visualDensity: VisualDensity.compact,
            onPressed: onClose,
          ),
        ],
      ),
    );
  }
}

/// The files shown: one, or two in a split, the second with a menu to pick
/// which open file it shows.
class _Workspace extends StatelessWidget {
  const _Workspace({
    required this.titleOf,
    required this.controller,
    required this.host,
    required this.commands,
    required this.onSave,
    required this.onCompile,
    required this.onDrawn,
    required this.pickImages,
    required this.pickPicture,
    required this.pointAtReference,
    required this.describe,
    required this.describeClass,
    required this.request,
    required this.onFrame,
    required this.onShowColors,
    required this.layout,
    required this.panelPath,
    required this.panels,
    required this.view,
  });

  final SkinStudioController controller;

  /// What a panel's tab is called.
  final String Function(StudioPanel panel) titleOf;
  final SkinStudioHost host;

  /// Where the editor worked in says what it can do.
  final EditorCommands commands;
  final void Function(String path) onSave;
  final VoidCallback onCompile;
  final ValueChanged<String> onDrawn;
  final Future<List<Uint8List>> Function() pickImages;
  final Future<(String, Uint8List)?> Function() pickPicture;

  /// Whether an empty pane points at the reference's button.
  final bool pointAtReference;
  final String? Function(String className, String member) describe;
  final String? Function(String className) describeClass;
  final EditorRequest? request;

  /// Another frame of a cursor is shown.
  final VoidCallback onFrame;
  final VoidCallback onShowColors;
  final StudioLayout layout;

  /// The pane that has [panels].
  final String? panelPath;
  final List<EditorPanel> panels;
  final CanvasView view;

  @override
  Widget build(BuildContext context) {
    final pair = controller.splitPair;
    final axis = controller.splitAxis;
    if (pair == null || axis == null) {
      return _FileArea(
        controller: controller,
        host: host,
        path: controller.activePath,
        commands: commands,
        onSave: onSave,
        onCompile: onCompile,
        onDrawn: onDrawn,
        pickImages: pickImages,
        pickPicture: pickPicture,
        pointAtReference: pointAtReference,
        describe: describe,
        describeClass: describeClass,
        request: request,
        onFrame: onFrame,
        onShowColors: onShowColors,
        layout: layout,
        panelPath: panelPath,
        panels: panels,
        view: view,
      );
    }
    // Working in a pane makes its file the active one.
    final [first, second] = [
      for (final path in [pair.$1, pair.$2])
        Listener(
          onPointerDown: (_) => controller.activate(path),
          child: Column(
            children: [
              PaneHeader(
                path: path,
                title: StudioPanel.of(path) == null
                    ? path.split("/").last
                    : titleOf(StudioPanel.of(path)!),
                closeLabel: SkinStudioLocalizations.of(
                  context,
                ).skinStudioUnsplit,
                onClose: () => controller.undock(path),
              ),
              Expanded(
                child: _FileArea(
                  controller: controller,
                  host: host,
                  path: path,
                  commands: commands,
                  onSave: onSave,
                  onCompile: onCompile,
                  onDrawn: onDrawn,
                  pickImages: pickImages,
                  pickPicture: pickPicture,
                  pointAtReference: pointAtReference,
                  describe: describe,
                  describeClass: describeClass,
                  request: request,
                  onFrame: onFrame,
                  onShowColors: onShowColors,
                  layout: layout,
                  panelPath: panelPath,
                  panels: panels,
                  view: view,
                ),
              ),
            ],
          ),
        ),
    ];
    return SplitPane(
      axis: axis,
      resizeLabel: SkinStudioLocalizations.of(context).skinStudioResizeSplit,
      first: first,
      second: second,
    );
  }
}

/// The files the XML [path] names that are not there, as problems of it: a
/// script's is an error, as is anything else the skin cannot load without.
List<MakiDiagnostic> _xmlProblems(
  SkinStudioController controller,
  SkinStudioLocalizations l10n,
  String? path,
) => [
  if (path != null && path.toLowerCase().endsWith(".xml"))
    for (final fault in checkXml(
      controller.textOf(path),
      oneRoot: path.toLowerCase() == "skin.xml",
    ))
      MakiDiagnostic(
        severity: MakiSeverity.error,
        message: switch (fault.kind) {
          XmlFaultKind.declarationNotFirst =>
            l10n.skinStudioIssueXmlDeclaration,
          XmlFaultKind.secondRoot => l10n.skinStudioIssueXmlSecondRoot(
            fault.name!,
          ),
          XmlFaultKind.unclosed => l10n.skinStudioIssueXmlUnclosed(fault.name!),
          XmlFaultKind.unopened => l10n.skinStudioIssueXmlUnopened(fault.name!),
          XmlFaultKind.unterminated => l10n.skinStudioIssueXmlUnterminated,
        },
        path: path,
        line: fault.line,
        column: fault.column,
        length: fault.length,
      ),
  for (final missing in controller.missingFiles(path ?? ""))
    MakiDiagnostic(
      severity: SkinStudioController.isRequiredFile(missing.tag)
          ? MakiSeverity.error
          : MakiSeverity.warning,
      message: l10n.skinStudioIssueMissingFile(missing.file),
      path: path,
      line: missing.line,
      column: missing.column,
      length: missing.file.length,
    ),
];

// Whether the tab [path] holds something to edit: a file, or the windows.
bool _holdsFile(String path) => StudioPanel.of(path)?.isDrawn ?? true;

/// The title of the tab of [panel].
String _panelTitle(SkinStudioLocalizations l10n, StudioPanel panel) =>
    switch (panel) {
      StudioPanel.preview => l10n.skinStudioPreview,
      StudioPanel.console => l10n.skinStudioConsole,
      StudioPanel.reference => l10n.skinStudioReference,
      StudioPanel.windows => l10n.skinStudioWindowsTab,
    };

/// The name of a bitmap without its folder and suffix.
String _sheetName(String path) {
  final name = path.split("/").last.toLowerCase();
  final dot = name.lastIndexOf(".");
  return dot < 0 ? name : name.substring(0, dot);
}

/// What fills a pane: the code or drawing editor of the shown file, its
/// image, or a word that there is nothing to show.
class _FileArea extends StatelessWidget {
  const _FileArea({
    required this.controller,
    required this.host,
    required this.path,
    required this.commands,
    required this.onSave,
    required this.onCompile,
    required this.onDrawn,
    required this.pickImages,
    required this.pickPicture,
    required this.pointAtReference,
    required this.describe,
    required this.describeClass,
    required this.request,
    required this.onFrame,
    required this.onShowColors,
    required this.layout,
    required this.panelPath,
    required this.panels,
    required this.view,
  });

  final SkinStudioController controller;
  final SkinStudioHost host;
  final String? path;
  final String? Function(String className, String member) describe;
  final String? Function(String className) describeClass;
  final EditorRequest? request;

  /// Another frame of a cursor is shown.
  final VoidCallback onFrame;
  final VoidCallback onShowColors;
  final StudioLayout layout;

  /// The pane that has [panels].
  final String? panelPath;
  final List<EditorPanel> panels;
  final CanvasView view;

  /// Where the editor worked in says what it can do.
  final EditorCommands commands;
  final void Function(String path) onSave;
  final VoidCallback onCompile;
  final ValueChanged<String> onDrawn;
  final Future<List<Uint8List>> Function() pickImages;
  final Future<(String, Uint8List)?> Function() pickPicture;

  /// Whether an empty pane points at the reference's button.
  final bool pointAtReference;

  @override
  Widget build(BuildContext context) {
    final l10n = SkinStudioLocalizations.of(context);
    final path = this.path;
    if (path == null) {
      return NothingOpen(pointAtReference: pointAtReference);
    }
    switch (StudioPanel.of(path)) {
      case StudioPanel.preview:
        return PreviewPanel(
          key: ValueKey(controller),
          controller: controller,
          host: host,
        );
      case StudioPanel.console:
        return ConsolePanel(
          lines: controller.consoleLines,
          onClear: controller.clearConsole,
        );
      case StudioPanel.reference:
        return ReferencePanel(
          kind: controller.project.kind,
          request: controller.referenceRequest,
        );
      case StudioPanel.windows:
      case null:
    }
    if (SkinStudioController.isText(path)) {
      final script = SkinStudioController.isScript(path);
      final debug = controller.debug;
      final stopped = debug.stop?.position;
      return MakiCodeEditor(
        key: ValueKey(path),
        paint: controller.paint,
        breakpoints: {
          for (final b in debug.breakpoints)
            if (b.file == path) b.line,
        },
        onToggleBreakpoint: script
            ? (line) => debug.toggleBreakpoint(path, line)
            : null,
        currentLine: stopped != null && stopped.file == path
            ? stopped.line
            : null,
        path: path,
        text: controller.textOf(path),
        onChanged: (text) => controller.setText(path, text),
        problems: [
          ...controller.problemsIn(path),
          ..._xmlProblems(controller, l10n, path),
        ],
        xml: controller.isSkinXml(path)
            ? (text, offset) => controller.completeXml(path, text, offset)
            : null,
        service: () => controller.languageFor(path),
        isScript: SkinStudioController.isScript(path),
        reveal: controller.reveal,
        onSave: () => onSave(path),
        onCompile: onCompile,
        onFormat: () => controller.format(path),
        onGoTo: controller.revealAt,
        onShowReference: controller.showReference,
        linkAt: controller.isSkinXml(path)
            ? (offset) => skinXmlLinkAt(controller.project.files, path, offset)
            : null,
        onFollow: controller.follow,
        wrap: controller.wrapLines,
        describeLink: (link) => skinXmlDoc(controller.project.files, link),
        onCaret: controller.isSkinXml(path)
            ? (offset) => controller.followCaret(path, offset)
            : null,
        onFindReferences: (offset) => controller.findReferences(path, offset),
        renameable: (offset) => controller.renameable(path, offset),
        onRename: (offset, to) => controller.rename(path, offset, to),
        describe: describe,
        describeClass: describeClass,
        request: request,
      );
    }
    final document = controller.bitmapFor(path);
    if (document != null) {
      final windows = path == StudioPanel.windows.tabId;
      return BitmapEditor(
        fixedSize: windows,
        seen: windows
            ? controller.seenWindows(title: l10n.skinStudioExampleSong)
            : null,
        layout: layout,
        view: path == panelPath ? view : null,
        panels: path == panelPath ? panels : const [],
        key: ValueKey(path),
        path: path,
        document: document,
        regions: controller.regionsOf(path),
        marks: controller.marksOf(path),
        onMarks: (marks) => controller.setMarks(path, marks),
        picked: controller.linkedRegion(path),
        onPick: (id) => controller.pickRegion(path, id),
        onShowSource: controller.project.kind == SkinKind.modern
            ? (id) => controller.showSource(path, id)
            : null,
        clipboard: controller.clipboard,
        onCopy: (patch) => controller.clipboard = patch,
        pickPicture: pickPicture,
        onPlaceFailed: (file) => controller.placeFailed(path, file),
        onPlaced: controller.placed,
        paint: controller.paint,
        onShowColors: onShowColors,
        onChanged: () => onDrawn(path),
        commands: path == controller.activePath ? commands : null,
      );
    }
    final cursor = controller.cursorFor(path);
    if (cursor != null) {
      return CursorEditor(
        layout: layout,
        view: path == panelPath ? view : null,
        panels: path == panelPath ? panels : const [],
        key: ValueKey(path),
        path: path,
        document: cursor,
        clipboard: controller.clipboard,
        onCopy: (patch) => controller.clipboard = patch,
        onChanged: () => onDrawn(path),
        onFrame: onFrame,
        paint: controller.paint,
        onShowColors: onShowColors,
        onAnimate: () => controller.animateCursor(path),
        marks: controller.marksOf(path),
        onMarks: (marks) => controller.setMarks(path, marks),
        pickImages: pickImages,
        commands: path == controller.activePath ? commands : null,
      );
    }
    final bytes = controller.project.files.read(path);
    if (bytes != null && SkinStudioController.isImage(path)) {
      return SkinImageView(bytes: bytes);
    }
    return Center(child: Text(l10n.skinStudioCannotShow));
  }
}
