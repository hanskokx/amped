import "dart:async";

import "package:amped_maki/amped_maki_core.dart";
import "package:amped_skin_project/amped_skin_project.dart";
import "package:amped_studio_ui/amped_studio_ui.dart" hide StudioPanel;
import "package:flutter/services.dart";
import "package:material_ui/material_ui.dart";

import "../contracts/skin_studio_host.dart";
import "../controller/skin_studio_controller.dart";
import "../editor/code_editor.dart";
import "../generated/skin_studio_localizations.dart";
import "../graphics/bitmap_editor.dart";
import "../graphics/cursor_editor.dart";
import "../graphics/window_view.dart";
import "../panels/console_panel.dart";
import "../panels/convert_panel.dart";
import "../panels/cursor_panel.dart";
import "../panels/debug_panel.dart";
import "../panels/file_tree.dart";
import "../panels/image_view.dart";
import "../panels/outline_panel.dart";
import "../panels/preview_panel.dart";
import "../panels/problems_panel.dart";
import "../panels/quick_open.dart";
import "../panels/reference_panel.dart";
import "../panels/references_panel.dart";
import "../reference/reference_library.dart";
import "studio_command.dart";

/// What the field above the workspace is picking.
enum _Picker { files, commands, symbols }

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
  bool _reference = false;
  bool _cursors = false;
  bool _debugger = false;
  bool _outline = false;
  _Picker? _picker;
  // What the command palette asked of the editor last.
  EditorRequest? _request;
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

  void _ask(EditorCommand command) {
    final path = _c.activePath;
    if (path == null) return;
    setState(() => _request = EditorRequest(path, command));
  }

  List<StudioCommand> _commands(SkinStudioLocalizations l10n) {
    final script = SkinStudioController.isScript(_c.activePath ?? "");
    final text = SkinStudioController.isText(_c.activePath ?? "");
    return [
      StudioCommand(l10n.skinStudioSave, _save),
      StudioCommand(l10n.skinStudioCompile, () => _compile(l10n)),
      if (script)
        StudioCommand(l10n.skinStudioFormat, () => _c.format(_c.activePath!)),
      StudioCommand(
        _c.previewing ? l10n.skinStudioStopPreview : l10n.skinStudioPreview,
        () => _togglePreview(l10n),
      ),
      StudioCommand(l10n.skinStudioExport, () => _export(l10n)),
      StudioCommand(
        l10n.skinStudioNewKind(l10n.skinStudioKindClassic),
        () => widget.host.create(SkinKind.classic),
      ),
      StudioCommand(
        l10n.skinStudioNewKind(l10n.skinStudioKindModern),
        () => widget.host.create(SkinKind.modern),
      ),
      StudioCommand(l10n.skinStudioOpenFile, widget.host.open),
      StudioCommand(l10n.skinStudioOpenFolder, widget.host.openFolder),
      StudioCommand(l10n.skinStudioGoToFile, () => _pick(_Picker.files)),
      StudioCommand(l10n.skinStudioGoToSymbol, () => _pick(_Picker.symbols)),
      StudioCommand(l10n.skinStudioToggleGraphics, _c.toggleGraphics),
      StudioCommand(
        _c.project.kind == SkinKind.classic
            ? l10n.skinStudioToModern
            : l10n.skinStudioToClassic,
        _switchKind,
      ),
      StudioCommand(
        l10n.skinStudioOutline,
        () => setState(() => _outline = !_outline),
      ),
      StudioCommand(
        l10n.skinStudioCursors,
        () => setState(() => _cursors = !_cursors),
      ),
      StudioCommand(
        l10n.skinStudioDebugger,
        () => setState(() => _debugger = !_debugger),
      ),
      StudioCommand(
        l10n.skinStudioReference,
        () => setState(() => _reference = !_reference),
      ),
      for (final panel in StudioPanel.values)
        StudioCommand(
          l10n.skinStudioOpenInTabNamed(_panelTitle(l10n, panel)),
          () => _c.openPanel(panel),
        ),
      if (text) ...[
        StudioCommand(l10n.skinStudioFind, () => _ask(EditorCommand.find)),
        StudioCommand(
          l10n.skinStudioToggleComment,
          () => _ask(EditorCommand.toggleComment),
        ),
      ],
      if (script) ...[
        StudioCommand(
          l10n.skinStudioGoToDefinition,
          () => _ask(EditorCommand.goToDefinition),
        ),
        StudioCommand(
          l10n.skinStudioFindReferences,
          () => _ask(EditorCommand.findReferences),
        ),
        StudioCommand(
          l10n.skinStudioParameterHints,
          () => _ask(EditorCommand.parameterHints),
        ),
      ],
    ];
  }

  @override
  void initState() {
    super.initState();
    _watch(_c);
  }

  @override
  void didUpdateWidget(SkinStudioView old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) _watch(_c);
  }

  // A script that stops brings the debugger up at its line.
  void _watch(SkinStudioController controller) {
    controller.debug.onPaused = () {
      if (!mounted) return;
      final at = controller.debug.stop?.position;
      if (at != null) controller.revealAt(at.file, at.line, at.column);
      setState(() => _debugger = true);
    };
  }

  String? _status;

  SkinStudioController get _c => widget.controller;

  // The conversion being asked about.
  ConversionResult? _conversion;

  void _switchKind() => setState(
    () => _conversion = _c.project.kind == SkinKind.classic
        ? _c.project.toModern()
        : _c.project.toClassic(),
  );

  Future<void> _putOn() =>
      widget.host.preview(_c.project, onFolder: _c.debug.debugIn);

  /// Writes a drawn bitmap, and shows it in the player when the skin is on.
  Future<void> _drawn(String path) async {
    _c.commit(path);
    if (_c.previewing) await _putOn();
  }

  Future<void> _save() async {
    if (await widget.host.save(_c.snapshot())) _c.markSaved();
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
    final Uint8List bytes = _c.project.exportArchive();
    await widget.host.export(
      bytes,
      "${_c.project.name}${_c.project.archiveSuffix}",
    );
  }

  Future<void> _togglePreview(SkinStudioLocalizations l10n) async {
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
  Widget build(BuildContext context) {
    return Localizations.override(
      context: context,
      delegates: const [SkinStudioLocalizations.delegate],
      child: Builder(
        builder: (context) {
          final l10n = SkinStudioLocalizations.of(context);
          return CallbackShortcuts(
            bindings: {
              for (final meta in const [false, true])
                SingleActivator(
                  LogicalKeyboardKey.keyG,
                  control: !meta,
                  meta: meta,
                  shift: true,
                ): _c.toggleGraphics,
              for (final meta in const [false, true])
                SingleActivator(
                  LogicalKeyboardKey.keyP,
                  control: !meta,
                  meta: meta,
                ): () =>
                    _pick(_Picker.files),
              for (final meta in const [false, true])
                SingleActivator(
                  LogicalKeyboardKey.keyP,
                  control: !meta,
                  meta: meta,
                  shift: true,
                ): () =>
                    _pick(_Picker.commands),
              for (final meta in const [false, true])
                SingleActivator(
                  LogicalKeyboardKey.keyT,
                  control: !meta,
                  meta: meta,
                ): () =>
                    _pick(_Picker.symbols),
              for (final meta in const [false, true])
                SingleActivator(
                  LogicalKeyboardKey.keyO,
                  control: !meta,
                  meta: meta,
                  shift: true,
                ): () =>
                    setState(() => _outline = !_outline),
            },
            child: ListenableBuilder(
              listenable: Listenable.merge([_c, _c.debug]),
              builder: (context, _) => Column(
                children: [
                  _Toolbar(
                    kind: _c.project.kind,
                    name: _c.project.name,
                    status: _status,
                    reference: _reference,
                    outline: _outline,
                    onOutline: () => setState(() => _outline = !_outline),
                    onCommands: () => _pick(_Picker.commands),
                    previewing: _c.previewing,
                    onPreview: () => _togglePreview(l10n),
                    onNew: widget.host.create,
                    onSwitchKind: _switchKind,
                    onToggleGraphics: _c.toggleGraphics,
                    cursors: _cursors,
                    onCursors: () => setState(() => _cursors = !_cursors),
                    debugger: _debugger,
                    onDebugger: () => setState(() => _debugger = !_debugger),
                    onOpen: widget.host.open,
                    onOpenFolder: widget.host.openFolder,
                    split: _c.splitAxis,
                    canSplit: _c.canSplit,
                    onSplit: (axis) =>
                        axis == null ? _c.unsplit() : _c.split(axis),
                    onSave: _save,
                    onCompile: () => _compile(l10n),
                    onFormat: _c.activePath == null
                        ? null
                        : () => _c.format(_c.activePath!),
                    onExport: () => _export(l10n),
                    onReference: () => setState(() => _reference = !_reference),
                    onPreviewPane: () => _c.openPanel(StudioPanel.preview),
                  ),
                  if (_conversion != null)
                    ConvertPanel(
                      result: _conversion!,
                      onConvert: (project) {
                        setState(() => _conversion = null);
                        widget.host.adopt(project);
                      },
                      onClose: () => setState(() => _conversion = null),
                    ),
                  switch (_picker) {
                    null => const SizedBox.shrink(),
                    _Picker.files => QuickOpen(
                      paths: _c.project.files.paths.toList(),
                      onOpen: (path) {
                        _pick(null);
                        _c.open(path);
                      },
                      onClose: () => _pick(null),
                    ),
                    _Picker.commands => QuickPick<StudioCommand>(
                      items: _commands(l10n),
                      label: (command) => command.label,
                      hint: l10n.skinStudioCommandHint,
                      onPick: (command) {
                        _pick(null);
                        command.run();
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
                        _c.revealAt(symbol.path, symbol.line, symbol.column);
                      },
                      onClose: () => _pick(null),
                    ),
                  },
                  if (_c.asking)
                    _LeaveBanner(
                      count: _c.unsavedCount,
                      onAnswer: _c.answerLeave,
                    ),
                  const Divider(height: 1),
                  Expanded(
                    child: Row(
                      children: [
                        SizedBox(
                          width: 220,
                          child: SkinFileTree(
                            files: _c.project.files,
                            activePath: _c.activePath,
                            onOpen: _c.browse,
                          ),
                        ),
                        const VerticalDivider(width: 1),
                        Expanded(
                          child: Column(
                            children: [
                              if (_c.openPaths.isNotEmpty)
                                StudioTabStrip(
                                  tabs: [
                                    for (final path in _c.openPaths)
                                      StudioTab(
                                        id: path,
                                        title: switch (StudioPanel.of(path)) {
                                          final panel? => _panelTitle(
                                            l10n,
                                            panel,
                                          ),
                                          null => path.split("/").last,
                                        },
                                        unsaved: _c.isDirty(path),
                                        preview: _c.isPreviewTab(path),
                                        error: _c.hasError(path),
                                      ),
                                  ],
                                  onMove: _c.move,
                                  errorLabel: l10n.skinStudioFileHasErrors,
                                  activeId: _c.activePath,
                                  markedIds: _c.markedPaths,
                                  onMark: _c.pick,
                                  onActivate: _c.activate,
                                  onClose: _c.close,
                                  unsavedLabel: l10n.skinStudioUnsaved,
                                  closeLabel: l10n.skinStudioCloseTab,
                                ),
                              Expanded(
                                child: _Workspace(
                                  controller: _c,
                                  host: widget.host,
                                  onSave: _save,
                                  onCompile: () => _compile(l10n),
                                  onDrawn: _drawn,
                                  pickImages: widget.host.pickImages,
                                  describe: _library.describe,
                                  request: _request,
                                ),
                              ),
                              const Divider(height: 1),
                              SizedBox(
                                height: 140,
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: switch (_c.references) {
                                        final references? => ReferencesPanel(
                                          references: references,
                                          onGoTo: _c.revealAt,
                                          onClose: _c.closeReferences,
                                        ),
                                        null => ProblemsPanel(
                                          problems: [
                                            ..._c.allProblems,
                                            ..._xmlProblems(
                                              _c,
                                              l10n,
                                              _c.activePath,
                                            ),
                                          ],
                                          issues: _c.issues,
                                          onGoTo: _c.revealAt,
                                        ),
                                      },
                                    ),
                                    const VerticalDivider(width: 1),
                                    Expanded(
                                      child: ConsolePanel(
                                        lines: _c.consoleLines,
                                        onClear: _c.clearConsole,
                                        onOpenInTab: () =>
                                            _c.openPanel(StudioPanel.console),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (_outline) ...[
                          const VerticalDivider(width: 1),
                          SizedBox(
                            width: 220,
                            child: OutlinePanel(
                              symbols: _c.outlineOf(_c.activePath ?? ""),
                              onGoTo: _c.revealAt,
                            ),
                          ),
                        ],
                        if (_cursors) ...[
                          const VerticalDivider(width: 1),
                          SizedBox(
                            width: 220,
                            child: CursorPanel(
                              controller: _c,
                              pickCursor: widget.host.pickCursor,
                            ),
                          ),
                        ],
                        if (_debugger) ...[
                          const VerticalDivider(width: 1),
                          SizedBox(
                            width: 260,
                            child: DebugPanel(
                              session: _c.debug,
                              onGoTo: _c.revealAt,
                            ),
                          ),
                        ],
                        if (_reference) ...[
                          const VerticalDivider(width: 1),
                          SizedBox(
                            width: 320,
                            child: ReferencePanel(
                              onOpenInTab: () {
                                setState(() => _reference = false);
                                _c.openPanel(StudioPanel.reference);
                              },
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// The question about changes that are not saved, above the workspace.
class _LeaveBanner extends StatelessWidget {
  const _LeaveBanner({required this.count, required this.onAnswer});

  final int count;
  final ValueChanged<LeaveAnswer> onAnswer;

  @override
  Widget build(BuildContext context) {
    final l10n = SkinStudioLocalizations.of(context);
    final theme = Theme.of(context);
    return Container(
      color: theme.colorScheme.secondaryContainer,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Row(
        children: [
          Text(l10n.skinStudioLeaveTitle, style: theme.textTheme.titleSmall),
          const SizedBox(width: 12),
          Expanded(child: Text(l10n.skinStudioLeaveBody(count))),
          TextButton(
            onPressed: () => onAnswer(LeaveAnswer.save),
            child: Text(l10n.skinStudioSave),
          ),
          TextButton(
            onPressed: () => onAnswer(LeaveAnswer.discard),
            child: Text(l10n.skinStudioDontSave),
          ),
          TextButton(
            autofocus: true,
            onPressed: () => onAnswer(LeaveAnswer.cancel),
            child: Text(l10n.skinStudioCancel),
          ),
        ],
      ),
    );
  }
}

class _Toolbar extends StatelessWidget {
  const _Toolbar({
    required this.kind,
    required this.name,
    required this.status,
    required this.reference,
    required this.outline,
    required this.onOutline,
    required this.onCommands,
    required this.previewing,
    required this.onPreview,
    required this.onNew,
    required this.onSwitchKind,
    required this.onToggleGraphics,
    required this.cursors,
    required this.onCursors,
    required this.debugger,
    required this.onDebugger,
    required this.onOpen,
    required this.onOpenFolder,
    required this.split,
    required this.canSplit,
    required this.onSplit,
    required this.onSave,
    required this.onCompile,
    required this.onFormat,
    required this.onExport,
    required this.onReference,
    required this.onPreviewPane,
  });

  final SkinKind kind;
  final String name;
  final String? status;
  final bool reference;
  final bool outline;
  final VoidCallback onOutline;
  final VoidCallback onCommands;
  final bool previewing;
  final VoidCallback onPreview;
  final ValueChanged<SkinKind> onNew;
  final VoidCallback onSwitchKind;
  final VoidCallback onToggleGraphics;
  final bool cursors;
  final VoidCallback onCursors;
  final bool debugger;
  final VoidCallback onDebugger;
  final VoidCallback onOpen;
  final VoidCallback onOpenFolder;
  final Axis? split;
  final bool canSplit;
  final ValueChanged<Axis?> onSplit;
  final VoidCallback onSave;
  final VoidCallback onCompile;
  final VoidCallback? onFormat;
  final VoidCallback onExport;
  final VoidCallback onReference;
  final VoidCallback onPreviewPane;

  @override
  Widget build(BuildContext context) {
    final l10n = SkinStudioLocalizations.of(context);
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      // The buttons go to a second line where the window is narrow.
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(name, style: theme.textTheme.titleSmall),
          const SizedBox(width: 8),
          Text(
            kind == SkinKind.classic
                ? l10n.skinStudioKindClassic
                : l10n.skinStudioKindModern,
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(width: 16),
          if (status != null) ...[Text(status!), const SizedBox(width: 16)],
          MenuAnchor(
            menuChildren: [
              MenuItemButton(
                onPressed: () => onNew(SkinKind.classic),
                child: Text(l10n.skinStudioKindClassic),
              ),
              MenuItemButton(
                onPressed: () => onNew(SkinKind.modern),
                child: Text(l10n.skinStudioKindModern),
              ),
            ],
            builder: (context, menu, _) => TextButton(
              onPressed: () => menu.isOpen ? menu.close() : menu.open(),
              child: Text(l10n.skinStudioNew),
            ),
          ),
          MenuAnchor(
            menuChildren: [
              MenuItemButton(
                onPressed: onOpen,
                child: Text(l10n.skinStudioOpenFile),
              ),
              MenuItemButton(
                onPressed: onOpenFolder,
                child: Text(l10n.skinStudioOpenFolder),
              ),
            ],
            builder: (context, menu, _) => TextButton(
              onPressed: () => menu.isOpen ? menu.close() : menu.open(),
              child: Text(l10n.skinStudioOpen),
            ),
          ),
          TextButton(onPressed: onSave, child: Text(l10n.skinStudioSave)),
          TextButton(onPressed: onCompile, child: Text(l10n.skinStudioCompile)),
          TextButton(onPressed: onFormat, child: Text(l10n.skinStudioFormat)),
          TextButton(
            onPressed: onPreview,
            child: Text(
              previewing ? l10n.skinStudioStopPreview : l10n.skinStudioPreview,
            ),
          ),
          TextButton(onPressed: onExport, child: Text(l10n.skinStudioExport)),
          IconButton(
            tooltip: l10n.skinStudioToggleGraphics,
            icon: const Icon(Icons.brush_outlined),
            onPressed: onToggleGraphics,
          ),
          IconButton(
            tooltip: kind == SkinKind.classic
                ? l10n.skinStudioToModern
                : l10n.skinStudioToClassic,
            icon: const Icon(Icons.swap_horiz),
            onPressed: onSwitchKind,
          ),
          IconButton(
            tooltip: split == Axis.horizontal
                ? l10n.skinStudioUnsplit
                : canSplit
                ? l10n.skinStudioSplitRight
                : l10n.skinStudioSplitHint,
            isSelected: split == Axis.horizontal,
            icon: const Icon(Icons.vertical_split_outlined),
            onPressed: canSplit
                ? () =>
                      onSplit(split == Axis.horizontal ? null : Axis.horizontal)
                : null,
          ),
          IconButton(
            tooltip: split == Axis.vertical
                ? l10n.skinStudioUnsplit
                : canSplit
                ? l10n.skinStudioSplitDown
                : l10n.skinStudioSplitHint,
            isSelected: split == Axis.vertical,
            icon: const Icon(Icons.horizontal_split_outlined),
            onPressed: canSplit
                ? () => onSplit(split == Axis.vertical ? null : Axis.vertical)
                : null,
          ),
          IconButton(
            tooltip: l10n.skinStudioPreviewPane,
            icon: const Icon(Icons.preview_outlined),
            onPressed: onPreviewPane,
          ),
          IconButton(
            tooltip: l10n.skinStudioCommands,
            icon: const Icon(Icons.terminal),
            onPressed: onCommands,
          ),
          IconButton(
            tooltip: l10n.skinStudioOutline,
            isSelected: outline,
            icon: const Icon(Icons.segment),
            onPressed: onOutline,
          ),
          IconButton(
            tooltip: l10n.skinStudioCursors,
            isSelected: cursors,
            icon: const Icon(Icons.mouse_outlined),
            onPressed: onCursors,
          ),
          IconButton(
            tooltip: l10n.skinStudioDebugger,
            isSelected: debugger,
            icon: const Icon(Icons.bug_report_outlined),
            onPressed: onDebugger,
          ),
          IconButton(
            tooltip: l10n.skinStudioReference,
            isSelected: reference,
            icon: const Icon(Icons.menu_book_outlined),
            onPressed: onReference,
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
    required this.controller,
    required this.host,
    required this.onSave,
    required this.onCompile,
    required this.onDrawn,
    required this.pickImages,
    required this.describe,
    required this.request,
  });

  final SkinStudioController controller;
  final SkinStudioHost host;
  final VoidCallback onSave;
  final VoidCallback onCompile;
  final ValueChanged<String> onDrawn;
  final Future<List<Uint8List>> Function() pickImages;
  final String? Function(String className, String member) describe;
  final EditorRequest? request;

  @override
  Widget build(BuildContext context) {
    final pair = controller.splitPair;
    final axis = controller.splitAxis;
    if (pair == null || axis == null) {
      return _FileArea(
        controller: controller,
        host: host,
        path: controller.activePath,
        onSave: onSave,
        onCompile: onCompile,
        onDrawn: onDrawn,
        pickImages: pickImages,
        describe: describe,
        request: request,
      );
    }
    // Working in a pane makes its file the active one.
    final [first, second] = [
      for (final path in [pair.$1, pair.$2])
        Listener(
          onPointerDown: (_) => controller.activate(path),
          child: _FileArea(
            controller: controller,
            host: host,
            path: path,
            onSave: onSave,
            onCompile: onCompile,
            onDrawn: onDrawn,
            pickImages: pickImages,
            describe: describe,
            request: request,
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

/// The title of the tab of [panel].
String _panelTitle(SkinStudioLocalizations l10n, StudioPanel panel) =>
    switch (panel) {
      StudioPanel.preview => l10n.skinStudioPreview,
      StudioPanel.console => l10n.skinStudioConsole,
      StudioPanel.reference => l10n.skinStudioReference,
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
    required this.onSave,
    required this.onCompile,
    required this.onDrawn,
    required this.pickImages,
    required this.describe,
    required this.request,
  });

  final SkinStudioController controller;
  final SkinStudioHost host;
  final String? path;
  final String? Function(String className, String member) describe;
  final EditorRequest? request;
  final VoidCallback onSave;
  final VoidCallback onCompile;
  final ValueChanged<String> onDrawn;
  final Future<List<Uint8List>> Function() pickImages;

  @override
  Widget build(BuildContext context) {
    final l10n = SkinStudioLocalizations.of(context);
    final path = this.path;
    if (path == null) {
      return Center(child: Text(l10n.skinStudioNothingOpen));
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
        return const ReferencePanel();
      case null:
    }
    if (SkinStudioController.isText(path)) {
      final script = SkinStudioController.isScript(path);
      final debug = controller.debug;
      final stopped = debug.stop?.position;
      return MakiCodeEditor(
        key: ValueKey(path),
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
        onSave: onSave,
        onCompile: onCompile,
        onFormat: () => controller.format(path),
        onGoTo: controller.revealAt,
        onCaret: controller.isSkinXml(path)
            ? (offset) => controller.followCaret(path, offset)
            : null,
        onFindReferences: (offset) => controller.findReferences(path, offset),
        describe: describe,
        request: request,
      );
    }
    final document = controller.bitmapFor(path);
    if (document != null) {
      final sheet = _sheetName(path);
      final windows = controller.project.kind == SkinKind.classic
          ? windowsOf(sheet)
          : const <ClassicWindow>[];
      final editor = BitmapEditor(
        key: ValueKey(path),
        path: path,
        document: document,
        regions: controller.regionsOf(path),
        picked: controller.linkedRegion(path),
        onPick: (id) => controller.pickRegion(path, id),
        onShowSource: controller.project.kind == SkinKind.modern
            ? (id) => controller.showSource(path, id)
            : null,
        windowShown: controller.windowShown,
        onToggleWindow: windows.isEmpty ? null : controller.toggleWindow,
        clipboard: controller.clipboard,
        onCopy: (patch) => controller.clipboard = patch,
        onChanged: () => onDrawn(path),
        onSave: onSave,
        layers: true,
      );
      if (!controller.windowShown || windows.isEmpty) return editor;
      return SplitPane(
        axis: Axis.horizontal,
        resizeLabel: l10n.skinStudioResizeSplit,
        first: editor,
        second: ClassicWindowView(
          windows: windows,
          sheet: (name) {
            final at = controller.sheetPath(name);
            return at == null ? null : controller.bitmapFor(at);
          },
          picked: controller.linkedRegion(path),
          onPick: (sprite) {
            final at = controller.sheetPath(sprite.sheet);
            if (at == null) return;
            controller
              ..open(at)
              ..pickRegion(at, sprite.id);
          },
        ),
      );
    }
    final cursor = controller.cursorFor(path);
    if (cursor != null) {
      return CursorEditor(
        key: ValueKey(path),
        path: path,
        document: cursor,
        clipboard: controller.clipboard,
        onCopy: (patch) => controller.clipboard = patch,
        onChanged: () => onDrawn(path),
        onAnimate: () => controller.animateCursor(path),
        pickImages: pickImages,
        onSave: onSave,
      );
    }
    final bytes = controller.project.files.read(path);
    if (bytes != null && SkinStudioController.isImage(path)) {
      return SkinImageView(bytes: bytes);
    }
    return Center(child: Text(l10n.skinStudioCannotShow));
  }
}
