import "dart:async";
import "dart:convert";

import "package:amped_core/amped_core.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_preferences/amped_preferences.dart";
import "package:amped_shared_ui/amped_shared_ui.dart";
import "package:amped_storage/amped_storage.dart";
import "package:amped_vis/amped_vis.dart";
import "package:material_ui/material_ui.dart";

import "../contracts/vis_source.dart";
import "../generated/visualization_localizations.dart";
import "../services/preset_store.dart";
import "../services/vis_host.dart";
import "../widgets/vis_about.dart";
import "../widgets/vis_preview.dart";
import "../widgets/vis_settings.dart";

/// The Visualizers page of the Preferences dialog.
const PreferencesPage visualizationPreferences = PreferencesPage(
  "visualization",
);

/// Preferences > Visualizers: the presets, with a check mark by the one the
/// visualization shows, and beside them the selected one running, what it
/// says about itself and its settings. Selecting a preset and changing its
/// settings only previews them, until Apply.
/// The Visualizers page as the Preferences dialog lists it.
PreferencesPageSpec visPageSpec({
  required VisHost vis,
  required VisSource source,
  required void Function([PresetVisPlugin? preset]) onOpenStudio,
  required Future<void> Function() onImport,
  required Future<void> Function(PresetVisPlugin plugin) onExport,
  required Future<void> Function(PresetVisPlugin preset) onRemove,
}) => PreferencesPageSpec(
  page: visualizationPreferences,
  title: (localizations) => lookupVisualizationLocalizations(
    Locale(localizations.localeName.split("_").first),
  ).visualizers,
  icon: Icons.graphic_eq,
  builder: (context, {required active}) => PreferencesColumn(
    child: VisPage(
      vis: vis,
      source: source,
      onOpenStudio: onOpenStudio,
      onImport: onImport,
      onExport: onExport,
      onRemove: onRemove,
      active: active,
    ),
  ),
);

class VisPage extends StatefulWidget {
  const VisPage({
    required this.vis,
    required this.source,
    required this.onOpenStudio,
    required this.onImport,
    required this.onExport,
    required this.onRemove,
    this.active = true,
    super.key,
  });

  final VisHost vis;

  /// What the preview plays along with.
  final VisSource source;

  /// Opens the studio, on [preset] when given.
  final void Function([PresetVisPlugin? preset]) onOpenStudio;
  final Future<void> Function() onImport;
  final Future<void> Function(PresetVisPlugin plugin) onExport;
  final Future<void> Function(PresetVisPlugin preset) onRemove;

  /// Whether the page is the one showing: its preview rests while it isn't.
  final bool active;

  @override
  State<VisPage> createState() => _VisPageState();
}

class _VisPageState extends State<VisPage> {
  late final VisPreviewHost _preview = VisPreviewHost(
    widget.source,
    store: injector<KeyValueStore>(),
  );

  /// How long a setting rests before it is shown: a slider being dragged
  /// changes many times a second, and each change starts the preview anew.
  static const Duration _settle = Duration(milliseconds: 150);

  Timer? _settleTimer;

  /// The ID of the preset selected in the list, or null to go along with the
  /// one the visualization shows, as Random changes it.
  String? _picked;

  /// The settings as changed here and not yet applied, by preset ID.
  final Map<String, _Draft> _drafts = {};

  /// The list's tiles by preset ID, and the one last scrolled to.
  final Map<String, GlobalKey> _tileKeys = {};
  String? _revealed;

  /// The list's closed groups: true for the user's, false for the built-ins.
  final Set<bool> _collapsed = {};

  @override
  void dispose() {
    _settleTimer?.cancel();
    _preview.dispose();
    super.dispose();
  }

  /// [plugin] with the settings as they are here. One that has none changed
  /// follows what is saved.
  PresetVisPlugin _draftOf(PresetVisPlugin plugin) {
    final saved = _configOf(plugin);
    var draft = _drafts[plugin.id];
    if (draft == null ||
        // The studio saved the preset anew.
        !identical(draft.of, plugin) ||
        (draft.base != saved && _configOf(draft.preset) == draft.base)) {
      draft = _drafts[plugin.id] = _Draft(plugin, saved);
    }
    return draft.preset;
  }

  static String _configOf(PresetVisPlugin plugin) =>
      jsonEncode(plugin.saveConfig());

  /// A setting of [plugin]'s draft changed.
  void _changed(PresetVisPlugin plugin) {
    // Random must not take the preset away while it is being set up.
    _picked = plugin.id;
    _settleTimer?.cancel();
    _settleTimer = Timer(_settle, () {
      if (mounted) setState(() {});
    });
  }

  /// Saves [plugin]'s settings as they are here, and has the visualization
  /// show it.
  Future<void> _apply(PresetVisPlugin plugin) async {
    plugin.loadConfig(_draftOf(plugin).saveConfig());
    _drafts.remove(plugin.id);
    // Saved before it is selected, so that a running visualization starts
    // only once.
    await widget.vis.saveConfig(plugin);
    if (!mounted || !widget.vis.plugins.contains(plugin)) return;
    if (!identical(plugin, widget.vis.plugin)) widget.vis.select(plugin, 0);
    setState(() => _picked = null);
  }

  /// Makes a copy of [plugin], with the settings as they are here, and
  /// selects it. [context] is one below this state's own widget, where the
  /// feature's delegates resolve.
  Future<void> _copy(BuildContext context, PresetVisPlugin plugin) async {
    final copy = await widget.vis.copyPreset(
      _draftOf(plugin),
      VisualizationLocalizations.of(context).visPresetCopyName(
        plugin.description,
      ),
    );
    if (mounted && copy != null) setState(() => _picked = copy.id);
  }

  void _pick(PresetVisPlugin plugin) => setState(() {
    // Picking the one that is shown goes back to following it.
    final unchanged = _configOf(_draftOf(plugin)) == _configOf(plugin);
    _picked = identical(plugin, widget.vis.plugin) && unchanged
        ? null
        : plugin.id;
  });

  /// Asks for another name for [preset], one of the user's, and saves it.
  Future<void> _rename(BuildContext context, PresetVisPlugin preset) async {
    final l10n = VisualizationLocalizations.of(context);
    // A DialogRoute, not showDialog: see [_confirmRemoval].
    final name = await Navigator.of(context).push(
      DialogRoute<String>(
        context: context,
        builder: platformDialogBuilder(
          context,
          (context) => _NameDialog(
            initial: preset.description,
            title: l10n.renameVisPreset,
          ),
        ),
      ),
    );
    if (name == null || !mounted) return;
    final renamed = await widget.vis.nameOwn(preset, name);
    if (mounted && renamed != null) {
      _drafts.remove(preset.id);
      setState(() => _picked = renamed.id);
    }
  }

  Future<void> _import() async {
    await widget.onImport();
    // What was added is the one shown now.
    if (mounted) setState(() => _picked = null);
  }

  @override
  Widget build(BuildContext context) {
    return Localizations.override(
      context: context,
      delegates: const [VisualizationLocalizations.delegate],
      child: Builder(
        builder: (context) {
          final l10n = VisualizationLocalizations.of(context);
          final theme = Theme.of(context);
          final vis = widget.vis;
          return ListenableBuilder(
            listenable: vis,
            builder: (context, _) {
              final active = vis.plugin;
              final selected =
                  vis.plugins.where((p) => p.id == _picked).firstOrNull ??
                  active;
              final draft = selected == null ? null : _draftOf(selected);
              _reveal(selected);
              // Whether Apply would change anything.
              final pending =
                  selected != null &&
                  (!identical(selected, active) ||
                      _configOf(draft!) != _configOf(selected));
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: PreferencesPageHeader(
                      icon: Icons.graphic_eq,
                      text: l10n.visualizers,
                      hint: l10n.visualizersHint,
                      trailing: PreferencesStudioButton(
                        label: l10n.launchVisStudio,
                        icon: Icons.code,
                        onPressed: widget.onOpenStudio,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: PlatformCard(
                        margin: EdgeInsets.zero,
                        clipBehavior: Clip.antiAlias,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            SizedBox(
                              width: 250,
                              child: _PresetList(
                                plugins: vis.listedPlugins,
                                selected: selected,
                                active: active,
                                collapsed: _collapsed,
                                tileKeys: _tileKeys,
                                onToggle: (own) => setState(() {
                                  if (!_collapsed.remove(own))
                                    _collapsed.add(own);
                                }),
                                onPick: _pick,
                                onRemove: (plugin) =>
                                    unawaited(_confirmRemoval(context, plugin)),
                              ),
                            ),
                            const PlatformVerticalDivider(width: 1),
                            Expanded(
                              child: selected == null
                                  ? const SizedBox.shrink()
                                  : _PresetDetails(
                                      plugin: selected,
                                      draft: draft!,
                                      preview: _preview,
                                      active: widget.active,
                                      onEdit: widget.onOpenStudio,
                                      onRename: (plugin) => unawaited(
                                        _rename(context, plugin),
                                      ),
                                      onCopy: _copy,
                                      onExport: widget.onExport,
                                      onRemove: (plugin) => unawaited(
                                        _confirmRemoval(context, plugin),
                                      ),
                                      onChanged: _changed,
                                      onReset: (plugin) {
                                        // With nothing to load, settings are at
                                        // defaults.
                                        draft.loadConfig(
                                          const <String, Object?>{},
                                        );
                                        _changed(plugin);
                                        setState(() {});
                                      },
                                    ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (vis.presetProblem case final problem?)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                      child: PlatformSelectableText(
                        problem,
                        style: TextStyle(color: theme.colorScheme.error),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        PlatformOutlinedButton.icon(
                          onPressed: () => unawaited(_import()),
                          icon: const PlatformGlyph(
                            Icons.file_download_outlined,
                            size: 18,
                          ),
                          label: Text(l10n.importVisPreset),
                        ),
                        PlatformFilledButton.icon(
                          onPressed: pending
                              ? () => unawaited(_apply(selected))
                              : null,
                          icon: const PlatformGlyph(Icons.check, size: 18),
                          label: Text(l10n.applyAction),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }

  /// Scrolls the list to [selected] when it becomes the selected one, such as
  /// a new copy, which may be out of sight. A group the user closed is opened
  /// for a preset picked here or the first shown, not for each that Random
  /// moves to.
  void _reveal(PresetVisPlugin? selected) {
    final id = selected?.id;
    if (id == null || id == _revealed) return;
    if (_revealed == null || id == _picked) {
      _collapsed.remove(PresetStore.isUserPreset(selected!));
    }
    _revealed = id;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final tile = _tileKeys[id]?.currentContext;
      if (!mounted || tile == null || !tile.mounted) return;
      // Each moves the list only if the tile is out of sight that way.
      for (final policy in const [
        ScrollPositionAlignmentPolicy.keepVisibleAtStart,
        ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      ]) {
        unawaited(Scrollable.ensureVisible(tile, alignmentPolicy: policy));
      }
    });
  }

  /// Asks before deleting [preset]'s file.
  Future<void> _confirmRemoval(
    BuildContext context,
    PresetVisPlugin preset,
  ) async {
    final localizations = AppLocalizations.of(context);
    // A DialogRoute, not showDialog: with windowing on, showDialog opens a
    // native window that macOS leaves at 0x0, an invisible modal.
    final remove = await Navigator.of(context).push(
      DialogRoute<bool>(
        context: context,
        builder: platformDialogBuilder(
          context,
          (context) => PlatformDialog(
            content: Text(
              localizations.removeVisPresetQuestion(preset.description),
            ),
            actions: [
              PlatformDialogButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(localizations.cancel),
              ),
              PlatformDialogButton(
                primary: true,
                onPressed: () => Navigator.pop(context, true),
                child: Text(localizations.removeAction),
              ),
            ],
          ),
        ),
      ),
    );
    if (remove ?? false) await widget.onRemove(preset);
  }
}

/// The presets that come with the app, then the user's, each group by name.
/// Once the user has any, each group has a heading.
class _PresetList extends StatelessWidget {
  const _PresetList({
    required this.plugins,
    required this.selected,
    required this.active,
    required this.collapsed,
    required this.tileKeys,
    required this.onToggle,
    required this.onPick,
    required this.onRemove,
  });

  final List<PresetVisPlugin> plugins;
  final PresetVisPlugin? selected;
  final PresetVisPlugin? active;

  /// The groups the user closed: true for the user's own.
  final Set<bool> collapsed;

  /// The key of each tile by preset, which the page scrolls to.
  final Map<String, GlobalKey> tileKeys;
  final ValueChanged<bool> onToggle;
  final ValueChanged<PresetVisPlugin> onPick;
  final ValueChanged<PresetVisPlugin> onRemove;

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final builtIn = <PresetVisPlugin>[], custom = <PresetVisPlugin>[];
    for (final plugin in plugins) {
      (PresetStore.isUserPreset(plugin) ? custom : builtIn).add(plugin);
    }
    // With nothing of the user's, there is nothing to tell apart.
    final headed = custom.isNotEmpty;
    return InkClip(
      // Not a lazy list: the selected tile must be there to scroll to.
      child: SingleChildScrollView(
        // Room beside the rows, as the other pages' options have.
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (own, heading, presets) in [
              (false, localizations.visBuiltInHeading, builtIn),
              (true, localizations.visCustomHeading, custom),
            ]) ...[
              if (headed)
                _ListHeading(
                  heading,
                  expanded: !collapsed.contains(own),
                  onTap: () => onToggle(own),
                ),
              // Without its heading, a group can't be opened again.
              if (!headed || !collapsed.contains(own))
                for (final plugin in presets)
                  _PresetTile(
                    plugin,
                    key: tileKeys.putIfAbsent(plugin.id, GlobalKey.new),
                    selected: identical(plugin, selected),
                    active: identical(plugin, active),
                    indented: headed,
                    onPick: onPick,
                    onRemove: onRemove,
                  ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PresetTile extends StatelessWidget {
  const _PresetTile(
    this.plugin, {
    required this.selected,
    required this.active,
    required this.indented,
    required this.onPick,
    required this.onRemove,
    super.key,
  });

  final PresetVisPlugin plugin;
  final bool selected;
  final bool active;
  final bool indented;
  final ValueChanged<PresetVisPlugin> onPick;
  final ValueChanged<PresetVisPlugin> onRemove;

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final l10n = VisualizationLocalizations.of(context);
    return PlatformListTile(
      dense: true,
      selected: selected,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      // Set in under a heading, to tell the two apart.
      contentPadding: EdgeInsets.only(left: indented ? 32 : 16, right: 16),
      title: Text(
        plugin.description,
        style: const TextStyle(fontWeight: FontWeight.normal),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (active)
            PlatformGlyph(
              Icons.check,
              size: 18,
              semanticLabel: l10n.visActive,
            ),
          if (PresetStore.isUserPreset(plugin))
            PlatformIconButton(
              onPressed: () => onRemove(plugin),
              icon: const PlatformGlyph(Icons.delete_outline, size: 18),
              tooltip: localizations.removeVisPreset,
              visualDensity: VisualDensity.compact,
            ),
        ],
      ),
      onTap: () => onPick(plugin),
    );
  }
}

/// A preset's preview and settings.
class _PresetDetails extends StatelessWidget {
  const _PresetDetails({
    required this.plugin,
    required this.draft,
    required this.preview,
    required this.active,
    required this.onEdit,
    required this.onRename,
    required this.onCopy,
    required this.onExport,
    required this.onRemove,
    required this.onChanged,
    required this.onReset,
  });

  final PresetVisPlugin plugin;
  final PresetVisPlugin draft;
  final VisPreviewHost preview;
  final bool active;
  final ValueChanged<PresetVisPlugin> onEdit;
  final ValueChanged<PresetVisPlugin> onRename;
  final Future<void> Function(BuildContext context, PresetVisPlugin plugin)
  onCopy;
  final ValueChanged<PresetVisPlugin> onExport;
  final ValueChanged<PresetVisPlugin> onRemove;
  final ValueChanged<PresetVisPlugin> onChanged;
  final ValueChanged<PresetVisPlugin> onReset;

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final l10n = VisualizationLocalizations.of(context);
    final own = PresetStore.isUserPreset(plugin);
    final module = draft.modules.single;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 190),
              child: AspectRatio(
                aspectRatio: 16 / 9,
                child: VisPreview(
                  host: preview,
                  plugin: draft,
                  active: active,
                ),
              ),
            ),
          ),
        ),
        Expanded(
          child: ListView(
            key: ValueKey("details ${plugin.id}"),
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            children: [
              VisAbout(preset: plugin.preset),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  PlatformOutlinedButton.icon(
                    onPressed: () => onEdit(plugin),
                    icon: const PlatformGlyph(Icons.edit_outlined, size: 18),
                    label: Text(l10n.editVisPreset),
                  ),
                  if (own)
                    PlatformOutlinedButton.icon(
                      onPressed: () => onRename(plugin),
                      icon: const PlatformGlyph(
                        Icons.drive_file_rename_outline,
                        size: 18,
                      ),
                      label: Text(l10n.renameVisPreset),
                    ),
                  if (!own)
                    PlatformOutlinedButton.icon(
                      onPressed: () => unawaited(onCopy(context, plugin)),
                      icon: const PlatformGlyph(Icons.copy, size: 18),
                      label: Text(l10n.copyVisPreset),
                    ),
                  PlatformOutlinedButton.icon(
                    onPressed: () => onExport(plugin),
                    icon: const PlatformGlyph(
                      Icons.file_upload_outlined,
                      size: 18,
                    ),
                    label: Text(localizations.exportVisPreset),
                  ),
                  if (own)
                    PlatformOutlinedButton.icon(
                      onPressed: () => onRemove(plugin),
                      icon: const PlatformGlyph(Icons.delete_outline, size: 18),
                      label: Text(localizations.removeVisPreset),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              PrefsHeading(
                icon: Icons.settings_outlined,
                text: localizations.visSettingsFor(plugin.description),
                section: true,
              ),
              const SizedBox(height: 8),
              PlatformCard(
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      VisSettings(
                        key: ObjectKey(module),
                        module: module,
                        onChanged: () => onChanged(plugin),
                      ),
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: PlatformTextButton.icon(
                          onPressed: () {
                            // With nothing to load, settings are at defaults.
                            onReset(plugin);
                          },
                          icon: const PlatformGlyph(
                            Icons.restart_alt,
                            size: 18,
                          ),
                          label: Text(localizations.visResetSettings),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// A preset's settings being changed, apart from the saved ones.
class _Draft {
  _Draft(this.of, this.base)
    : preset = PresetVisPlugin(of.id, of.preset)..loadConfig(of.saveConfig());

  /// The preset they are the settings of.
  final PresetVisPlugin of;

  /// What was saved when they were taken up.
  final String base;

  final PresetVisPlugin preset;
}

/// The heading over a group of the list's presets, which opens and closes
/// it.
class _ListHeading extends StatelessWidget {
  const _ListHeading(
    this.title, {
    required this.expanded,
    required this.onTap,
  });

  final String title;
  final bool expanded;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      header: true,
      button: true,
      expanded: expanded,
      child: PlatformInkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              PlatformGlyph(
                expanded ? Icons.expand_less : Icons.expand_more,
                size: 18,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Asks for a name, starting from [initial]; pops it, or nothing.
class _NameDialog extends StatefulWidget {
  const _NameDialog({required this.initial, required this.title});

  final String initial;
  final String title;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final _name = TextEditingController(text: widget.initial)
    ..selection = TextSelection(
      baseOffset: 0,
      extentOffset: widget.initial.length,
    );

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    return PlatformDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 260,
        child: PlatformTextField(
          controller: _name,
          decoration: const InputDecoration(),
          autofocus: true,
          onSubmitted: (name) => Navigator.pop(context, name),
        ),
      ),
      actions: [
        PlatformDialogButton(
          onPressed: () => Navigator.pop(context),
          child: Text(localizations.cancel),
        ),
        PlatformDialogButton(
          primary: true,
          onPressed: () => Navigator.pop(context, _name.text),
          child: Text(localizations.ok),
        ),
      ],
    );
  }
}
