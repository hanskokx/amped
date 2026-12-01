import "dart:async";
import "dart:math";

import "package:amped_l10n/amped_l10n.dart";
import "package:amped_vis/amped_vis.dart";
import "package:flutter/services.dart";
import "package:material_ui/material_ui.dart";

import "../dialogs/release_notes.dart";
import "../player/player_state.dart";
import "preset_code_editor.dart";
import "vis_about.dart";
import "vis_preview.dart";
import "vis_settings.dart";
import "vis_studio.dart";

/// The language's reference, which the preset engine's package carries.
const String visReferenceAsset = "packages/amped_preset/doc/preset-language.md";

/// The visualizer studio: a preset's code beside the preset running, with
/// its settings.
class VisStudioPage extends StatefulWidget {
  const VisStudioPage({
    required this.studio,
    required this.player,
    required this.onOpenFile,
    required this.onExport,
    required this.onOpenLink,
    super.key,
  });

  final VisStudio studio;
  final PlayerState player;

  /// Puts the contents of a file the user picks in the editor.
  final VoidCallback onOpenFile;

  /// Saves a copy of the preset's file where the user says.
  final Future<void> Function(PresetVisPlugin preset) onExport;
  final ValueChanged<Uri> onOpenLink;

  @override
  State<VisStudioPage> createState() => _VisStudioPageState();
}

class _VisStudioPageState extends State<VisStudioPage> {
  late final VisPreviewHost _preview = VisPreviewHost(
    widget.player,
  );
  final FocusNode _editorFocus = FocusNode(debugLabel: "Preset code");
  final ScrollController _editorScroll = ScrollController();
  late final TextEditingController _sampleTitle = TextEditingController(
    text: _preview.sampleTitle,
  );

  /// The reference's text, once it is first asked for.
  Future<String>? _reference;
  bool _showReference = false;

  /// Why the code couldn't be formatted, or that it already was.
  String? _notice;

  /// The text [_notice] is about: it goes once the text changes.
  String? _noticeText;

  VisStudio get studio => widget.studio;

  @override
  void dispose() {
    _preview.dispose();
    _editorFocus.dispose();
    _editorScroll.dispose();
    _sampleTitle.dispose();
    super.dispose();
  }

  void _save() => unawaited(studio.save());

  void _format() {
    final localizations = AppLocalizations.of(context);
    final before = studio.code.text;
    final formatted = studio.format();
    setState(() {
      _noticeText = studio.code.text;
      _notice = !formatted
          ? localizations.visStudioFormatNeedsNoErrors
          : (before == studio.code.text
                ? localizations.visStudioAlreadyFormatted
                : null);
    });
  }

  void _goTo(PresetError error) {
    final offset = PresetCodeController.offsetOf(
      studio.code.text,
      error.line,
      error.column,
    );
    _editorFocus.requestFocus();
    studio.code.selection = TextSelection.collapsed(offset: offset);
    if (!_editorScroll.hasClients) return;
    final position = _editorScroll.position;
    final line = (error.line - 1) * PresetCodeEditor.lineHeight;
    _editorScroll.jumpTo(
      (line - position.viewportDimension / 3).clamp(
        0,
        position.maxScrollExtent,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyS, meta: true): _save,
        const SingleActivator(LogicalKeyboardKey.keyS, control: true): _save,
        const SingleActivator(
          LogicalKeyboardKey.keyF,
          shift: true,
          alt: true,
        ): _format,
      },
      child: ListenableBuilder(
        listenable: studio,
        builder: (context, _) => Stack(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _toolbar(context),
                const Divider(height: 1),
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: _editor(context)),
                      const VerticalDivider(width: 1),
                      SizedBox(
                        width: 380,
                        child: IndexedStack(
                          index: _showReference ? 1 : 0,
                          sizing: StackFit.expand,
                          children: [
                            _side(context),
                            _referencePanel(context),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (studio.asking) ...[
              const ModalBarrier(dismissible: false, color: Colors.black54),
              Center(
                child: AlertDialog(
                  title: Text(localizations.visStudioUnsavedTitle),
                  content: Text(
                    localizations.visStudioUnsavedQuestion(
                      studio.saved.description,
                    ),
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => unawaited(
                        studio.answer(VisStudioAnswer.cancel),
                      ),
                      child: Text(localizations.cancel),
                    ),
                    TextButton(
                      onPressed: () => unawaited(
                        studio.answer(VisStudioAnswer.discard),
                      ),
                      child: Text(localizations.visStudioDiscard),
                    ),
                    FilledButton(
                      onPressed: () =>
                          unawaited(studio.answer(VisStudioAnswer.save)),
                      child: Text(localizations.save),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _toolbar(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.all(8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              studio.dirty
                  ? localizations.visStudioUnsavedName(
                      studio.working.description,
                    )
                  : studio.working.description,
              style: theme.textTheme.titleMedium,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: widget.onOpenFile,
                icon: const Icon(Icons.folder_open, size: 18),
                label: Text(localizations.visStudioOpenFile),
              ),
              OutlinedButton.icon(
                onPressed: _format,
                icon: const Icon(Icons.format_align_left, size: 18),
                label: Text(localizations.visStudioFormat),
              ),
              OutlinedButton.icon(
                onPressed: studio.dirty ? studio.revert : null,
                icon: const Icon(Icons.undo, size: 18),
                label: Text(localizations.visStudioRevert),
              ),
              OutlinedButton.icon(
                onPressed: () => unawaited(widget.onExport(studio.working)),
                icon: const Icon(Icons.file_upload_outlined, size: 18),
                label: Text(localizations.exportVisPreset),
              ),
              OutlinedButton.icon(
                onPressed: () => setState(() {
                  _showReference = !_showReference;
                  _reference ??= rootBundle.loadString(visReferenceAsset);
                }),
                icon: Icon(
                  _showReference ? Icons.close : Icons.menu_book_outlined,
                  size: 18,
                ),
                label: Text(localizations.visStudioReference),
              ),
              FilledButton.icon(
                onPressed: studio.dirty ? _save : null,
                icon: const Icon(Icons.save_outlined, size: 18),
                label: Text(localizations.save),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _editor(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final error = studio.error;
    final problem = studio.saveProblem;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: PresetCodeEditor(
            controller: studio.code,
            focusNode: _editorFocus,
            scroll: _editorScroll,
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
          child: problem != null
              ? SelectableText(
                  problem,
                  style: TextStyle(color: theme.colorScheme.error),
                )
              : error != null
              ? _errorPanel(context, error)
              : Text(
                  (_noticeText == studio.code.text ? _notice : null) ??
                      localizations.visStudioLoads(
                        studio.working.preset.operations,
                        Preset.maxOperations,
                      ),
                  style: theme.textTheme.bodySmall,
                ),
        ),
      ],
    );
  }

  Widget _errorPanel(BuildContext context, PresetError error) {
    final localizations = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final help = presetErrorHelp(error, studio.code.text);
    // A long explanation scrolls, and leaves the code its room.
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: max(80, MediaQuery.sizeOf(context).height * 0.25),
      ),
      child: SingleChildScrollView(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: [
            Expanded(
              child: SelectionArea(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 4,
                  children: [
                    Text(
                      "$error",
                      style: TextStyle(color: theme.colorScheme.error),
                    ),
                    if (help != null)
                      Text(help, style: theme.textTheme.bodySmall),
                  ],
                ),
              ),
            ),
            TextButton.icon(
              onPressed: () => _goTo(error),
              icon: const Icon(Icons.my_location, size: 18),
              label: Text(localizations.visStudioGoToLine),
            ),
          ],
        ),
      ),
    );
  }

  Widget _side(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final working = studio.working;
    final module = working.modules.single;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
          child: AspectRatio(
            aspectRatio: 16 / 9,
            child: VisPreview(host: _preview, plugin: working),
          ),
        ),
        ListenableBuilder(
          listenable: _preview,
          builder: (context, _) => Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                IconButton(
                  tooltip: localizations.visStudioRestart,
                  onPressed: _preview.restart,
                  icon: const Icon(Icons.replay),
                ),
                IconButton(
                  tooltip: _preview.held
                      ? localizations.play
                      : localizations.pause,
                  onPressed: () => _preview.setHeld(!_preview.held),
                  icon: Icon(_preview.held ? Icons.play_arrow : Icons.pause),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    localizations.visStudioSoundHint,
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ),
        ),
        const Divider(height: 8),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(12),
            children: [
              VisAbout(preset: working.preset),
              const Divider(height: 24),
              VisSettings(
                key: ObjectKey(module),
                module: module,
                onChanged: studio.settingsChanged,
              ),
              const SizedBox(height: 8),
              Row(
                spacing: 8,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _sampleTitle,
                      maxLength: 200,
                      decoration: InputDecoration(
                        labelText: localizations.visStudioSampleTitle,
                        counterText: "",
                      ),
                      onChanged: (title) {
                        _preview
                          ..sampleTitle = title
                          ..replayTitle();
                      },
                    ),
                  ),
                  TextButton(
                    onPressed: _preview.replayTitle,
                    child: Text(localizations.visStudioShowTitleAgain),
                  ),
                ],
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: studio.resetSettings,
                  icon: const Icon(Icons.restart_alt, size: 18),
                  label: Text(localizations.visResetSettings),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _referencePanel(BuildContext context) {
    return FutureBuilder<String>(
      future: _reference,
      builder: (context, snapshot) {
        final text = snapshot.data;
        if (text == null) return const SizedBox.shrink();
        return SingleChildScrollView(
          padding: const EdgeInsets.all(12),
          child: ReleaseNotesView(
            releases: [(version: "", notes: text)],
            onOpenLink: widget.onOpenLink,
          ),
        );
      },
    );
  }
}
