import "dart:async";

import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_preferences/amped_preferences.dart";
import "package:amped_shared_ui/amped_shared_ui.dart";
import "package:material_ui/material_ui.dart";

import "../generated/remote_sources_localizations.dart";
import "../widgets/folder_kind_dialog.dart";
import "../widgets/preferences_subpage_header.dart";
import "../widgets/remote_source_card.dart";
import "../widgets/remove_source_button.dart";
import "../widgets/source_choice.dart";
import "../widgets/source_panel.dart";
import "../widgets/source_type_picker.dart";
import "share_setup_page.dart";
import "source_form.dart";

/// The Media Sources page of the Preferences dialog.
const PreferencesPage mediaSourcesPreferences = PreferencesPage("mediaSources");

/// The Media Sources page as the Preferences dialog lists it.
/// [startEditing] is the source to open on the form of, and [edits] counts
/// the requests for one: each starts the page over.
PreferencesPageSpec libraryPreferencesPageSpec({
  required LibrarySourceManager sources,
  required WatchFolders watchFolders,
  required ValueChanged<FolderKind> onAddFolder,
  required RemoteSourceConfig? Function() startEditing,
  required int Function() edits,
  required LibrarySourceKind? Function() startAdding,
}) => PreferencesPageSpec(
  page: mediaSourcesPreferences,
  title: (localizations) => localizations.libraryMediaSources,
  icon: Icons.dns_outlined,
  builder: (context, {required active}) => LibraryPreferencesPage(
    key: ValueKey(edits()),
    startEditing: startEditing(),
    startAdding: startAdding(),
    sources: sources,
    watchFolders: watchFolders,
    onAddFolder: onAddFolder,
  ),
);

/// Preferences > Media Library > Media Sources: the folders, servers and
/// online accounts in the Media Library's tree.
class LibraryPreferencesPage extends StatelessWidget {
  const LibraryPreferencesPage({
    required this.sources,
    required this.watchFolders,
    required this.onAddFolder,
    this.startEditing,
    this.startAdding,
    super.key,
  });

  /// The source it opens editing, or null.
  final RemoteSourceConfig? startEditing;

  /// The section of the Media Library it opens adding a source to, or null.
  final LibrarySourceKind? startAdding;

  final LibrarySourceManager sources;
  final WatchFolders watchFolders;

  /// Asks for a folder of a kind to add.
  final ValueChanged<FolderKind> onAddFolder;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: watchFolders,
    builder: (context, _) => RemoteSourcesView(
      sources: sources,
      startEditing: startEditing,
      startAdding: startAdding,
      folders: LocalFolders(
        paths: watchFolders.folders,
        onAdd: onAddFolder,
        onRemove: watchFolders.remove,
        kindOf: watchFolders.kindFor,
        onSetKind: watchFolders.setKind,
      ),
    ),
  );
}

/// The folders on this computer that are sources, and how they change.
class LocalFolders {
  const LocalFolders({
    required this.paths,
    required this.onAdd,
    required this.onRemove,
    required this.kindOf,
    required this.onSetKind,
  });

  final List<String> paths;

  /// Asks for a folder of a kind to add.
  final ValueChanged<FolderKind> onAdd;
  final void Function(String path) onRemove;

  /// What the folder at a path holds, and how that is changed.
  final FolderKind Function(String path) kindOf;
  final void Function(String path, FolderKind kind) onSetKind;
}

/// What [RemoteSourcesView] is showing: its list, the kinds of source to
/// pick from, or a source or folder being set up.
enum SourcesStep { list, picking, form }

/// The list of [sources], and the views that add and edit them.
class RemoteSourcesView extends StatefulWidget {
  const RemoteSourcesView({
    required this.sources,
    this.handheld = false,
    this.floatingAdd,
    this.localSources = const [],
    this.localChoices = const [],
    this.folders,
    this.startPicking = false,
    this.onStep,
    this.pickInSheet = false,
    this.onSheet,
    this.startEditing,
    this.startAdding,
    this.onClose,
    super.key,
  });

  /// Whether the kinds of source are picked from a bottom sheet over the list,
  /// not in a view of their own, which suits a screen with room to spare.
  final bool pickInSheet;

  /// Told when that sheet opens and closes.
  final ValueChanged<bool>? onSheet;

  /// Whether it opens on the kinds of source to pick from.
  final bool startPicking;

  /// Told what it shows each time it builds.
  final ValueChanged<SourcesStep>? onStep;

  /// The source it opens editing, or null.
  final RemoteSourceConfig? startEditing;

  /// The section of the Media Library it opens adding a source to: only what
  /// feeds it is offered until the list is shown again. For the local section
  /// that is a folder, so it asks what the folder holds.
  final LibrarySourceKind? startAdding;

  /// Where leaving a view goes; the list of sources when null.
  final VoidCallback? onClose;

  final LibrarySourceManager sources;

  /// Whether it is shown on a phone or tablet, which plays no video.
  final bool handheld;

  /// Whether "Add source" is a button floating at the bottom, in reach of the
  /// thumb, instead of one above the list. Defaults to [handheld]: a wide
  /// handheld screen shows the page without its phone chrome but keeps it.
  final bool? floatingAdd;

  /// The added sources on this device, listed with the remote ones, and the
  /// kinds of them that can be added, offered with the remote kinds.
  final List<Widget> localSources;
  final List<Widget> localChoices;

  /// The folders that are sources, added and removed here, or null when there
  /// are none to add.
  final LocalFolders? folders;

  @override
  State<RemoteSourcesView> createState() => _RemoteSourcesViewState();
}

class _RemoteSourcesViewState extends State<RemoteSourcesView> {
  /// Whether the kinds of source are shown to pick from. With no sources they
  /// are part of the list instead.
  late bool _picking =
      (widget.startPicking && !widget.pickInSheet) ||
      (_addingTo != null && _addingTo != LibrarySourceKind.local);

  /// The section a source is being added to, which narrows what is offered.
  late LibrarySourceKind? _addingTo = widget.startAdding;

  @override
  void initState() {
    super.initState();
    if (widget.startPicking && widget.pickInSheet) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_showSheet());
      });
    }
    if (_addingTo == LibrarySourceKind.local && widget.folders != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _addingTo = null;
        unawaited(_addFolder());
      });
    }
  }

  /// The sheet of kinds while it is up.
  ModalRoute<Object?>? _sheet;

  void _closeSheet() {
    final sheet = _sheet;
    _sheet = null;
    if (sheet != null && sheet.isActive) sheet.navigator?.removeRoute(sheet);
  }

  @override
  void didUpdateWidget(RemoteSourcesView old) {
    super.didUpdateWidget(old);
    // A source added from the sheet, such as a folder, has done its job.
    if (widget.localSources.length > old.localSources.length) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _closeSheet());
    }
  }

  /// Shows the kinds of source in a bottom sheet; picking one closes it and
  /// opens that kind's form in the page.
  Future<void> _showSheet() async {
    widget.onSheet?.call(true);
    try {
      await showPlatformSheet<void>(
        context: context,
        showDragHandle: true,
        // The sheet is a route of its own, so the page's override does not
        // reach into it: it brings its own, the way the picker inside does.
        builder: (sheet) => SingleChildScrollView(
          key: const ValueKey("source-kind-sheet"),
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Localizations.override(
            context: sheet,
            delegates: const [RemoteSourcesLocalizations.delegate],
            child: Builder(
              builder: (sheet) {
                _sheet = ModalRoute.of(sheet);
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(
                        RemoteSourcesLocalizations.of(
                          sheet,
                        ).libraryChooseSourceType,
                        style: Theme.of(sheet).textTheme.titleLarge,
                      ),
                    ),
                    _SourcePicker(
                      handheld: widget.handheld,
                      localChoices: widget.localChoices,
                      folders: widget.folders,
                      onFolderAdd: () => unawaited(_addFolder()),
                      onPicked: (type) {
                        Navigator.of(sheet).pop();
                        if (mounted) _pick(type);
                      },
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      );
    } finally {
      _sheet = null;
      widget.onSheet?.call(false);
    }
  }

  /// The type of the source being added, or null when none is.
  RemoteSourceType? _adding;

  /// The source being edited, or null when none is.
  late RemoteSourceConfig? _editing = widget.startEditing;

  /// The folder whose settings are shown, or null when none is.
  String? _folder;

  LibrarySourceManager get _sources => widget.sources;

  void _showList() {
    if (widget.onClose case final close?) return close();
    setState(() {
      _picking = false;
      _addingTo = null;
      _adding = null;
      _editing = null;
      _folder = null;
    });
  }

  void _pick(RemoteSourceType type) => setState(() => _adding = type);

  /// Whether the back button of the page around this steps back within it:
  /// from a form to the kinds, or from the kinds or an edit to the list.
  bool get _stepsBack =>
      _adding != null ||
      (widget.onClose == null &&
          (_picking || _editing != null || _folder != null));

  void _back() {
    if (_adding != null && _editing == null) {
      setState(() => _adding = null);
    } else {
      _showList();
    }
  }

  Future<void> _addFolder() async {
    final kind = await pickFolderKind(context);
    if (kind == null || !mounted) return;
    _closeSheet();
    setState(() => _picking = false);
    widget.folders!.onAdd(kind);
  }

  Future<void> _changeKind(String folder) async {
    final folders = widget.folders!;
    final kind = await pickFolderKind(
      context,
      selected: folders.kindOf(folder),
    );
    if (kind == null || !mounted) return;
    folders.onSetKind(folder, kind);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Localizations.override(
      context: context,
      delegates: const [RemoteSourcesLocalizations.delegate],
      child: Builder(
        builder: (context) {
          final Widget inner;
          widget.onStep?.call(
            _folder != null || _adding != null || _editing != null
                ? SourcesStep.form
                : _picking
                ? SourcesStep.picking
                : SourcesStep.list,
          );
          if (_folder case final folder? when widget.folders != null) {
            inner = _LocalFolderView(
              path: folder,
              kind: widget.folders!.kindOf(folder),
              onKind: () => unawaited(_changeKind(folder)),
              showBack: !widget.handheld,
              onBack: _showList,
              onRemove: () {
                widget.folders!.onRemove(folder);
                _showList();
              },
            );
          } else if (_editing?.type ?? _adding case final type?
              when type.isShare) {
            final editing = _editing;
            // Back from a new source returns to where its type was picked;
            // an edit with a page of its own leaves by closing that page.
            final VoidCallback? back = editing == null
                ? () => setState(() => _adding = null)
                : widget.onClose == null
                ? _showList
                : null;
            inner = ShareSetupPage(
              key: ValueKey(editing?.id ?? "new-${type.name}"),
              sources: _sources,
              editing: editing,
              type: type,
              onBack: back,
              onDone: _showList,
              showBack: !widget.handheld,
            );
          } else if (_editing?.type ?? _adding case final type?) {
            final editing = _editing;
            inner = SourceForm(
              key: ValueKey(editing?.id ?? "new-${type.name}"),
              sources: _sources,
              editing: editing,
              type: type,
              // Back from a new source returns to where its type was picked.
              onBack: editing == null
                  ? () => setState(() => _adding = null)
                  : _showList,
              onDone: _showList,
              showBack: !widget.handheld,
            );
          } else {
            inner = ListenableBuilder(
              listenable: _sources,
              builder: (context, _) => _picking
                  ? _SourceTypeStep(
                      addingTo: _addingTo,
                      width: _width,
                      handheld: widget.handheld,
                      localChoices: widget.localChoices,
                      folders: widget.folders,
                      onBack: _showList,
                      onPicked: _pick,
                      onFolderAdd: () => unawaited(_addFolder()),
                    )
                  : _SourcesList(
                      sources: _sources,
                      width: _width,
                      handheld: widget.handheld,
                      floatingAdd: widget.floatingAdd,
                      localSources: widget.localSources,
                      localChoices: widget.localChoices,
                      folders: widget.folders,
                      onPicked: _pick,
                      onFolderAdd: () => unawaited(_addFolder()),
                      onFolder: (path) => setState(() => _folder = path),
                      onEdit: (remote) => setState(() => _editing = remote),
                      onAdd: () => widget.pickInSheet
                          ? unawaited(_showSheet())
                          : setState(() => _picking = true),
                    ),
            );
          }
          if (!widget.handheld) return inner;
          // The page's own back button is the only one: it steps back here first.
          // A share's setup takes its own steps back.
          final sharing =
              _folder == null &&
              ((_editing?.type ?? _adding)?.isShare ?? false);
          return PopScope(
            canPop: sharing || !_stepsBack,
            onPopInvokedWithResult: (didPop, _) {
              if (!didPop && !sharing) _back();
            },
            child: inner,
          );
        },
      ),
    );
  }

  /// How wide the page's contents get: the window's width on a desktop, a
  /// readable column on a phone or tablet.
  double get _width => widget.handheld ? maxContentWidth : maxPreferencesWidth;
}

/// The kinds of source to pick from: this device's, then the remote ones.
class _SourcePicker extends StatelessWidget {
  const _SourcePicker({
    required this.handheld,
    required this.localChoices,
    required this.folders,
    required this.onPicked,
    required this.onFolderAdd,
    this.addingTo,
  });

  final bool handheld;
  final LibrarySourceKind? addingTo;
  final List<Widget> localChoices;
  final LocalFolders? folders;
  final ValueChanged<RemoteSourceType> onPicked;
  final VoidCallback onFolderAdd;

  @override
  Widget build(BuildContext context) {
    return Localizations.override(
      context: context,
      delegates: const [RemoteSourcesLocalizations.delegate],
      child: Builder(
        builder: (context) {
          final l10n = RemoteSourcesLocalizations.of(context);
          return SourceTypePicker(
            onPicked: onPicked,
            handheld: handheld,
            types: switch (addingTo) {
              final kind? => sourceTypesFor(kind),
              null => null,
            },
            first: [
              if (addingTo == null) ...localChoices,
              // A folder holds anything but what only a server serves.
              if (folders != null && addingTo != LibrarySourceKind.remote)
                SourceChoice.icon(
                  key: const ValueKey("local-folder"),
                  icon: Icons.folder,
                  title: l10n.libraryLocalFolder,
                  description: l10n.libraryLocalFolderRowHint,
                  onTap: onFolderAdd,
                ),
            ],
          );
        },
      ),
    );
  }
}

/// The view of the kinds of source, to pick one to add.
class _SourceTypeStep extends StatelessWidget {
  const _SourceTypeStep({
    required this.width,
    required this.handheld,
    required this.addingTo,
    required this.localChoices,
    required this.folders,
    required this.onBack,
    required this.onPicked,
    required this.onFolderAdd,
  });

  final double width;
  final bool handheld;
  final LibrarySourceKind? addingTo;
  final List<Widget> localChoices;
  final LocalFolders? folders;
  final VoidCallback onBack;
  final ValueChanged<RemoteSourceType> onPicked;
  final VoidCallback onFolderAdd;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      ContentWidth(
        maxWidth: width,
        child: PreferencesSubpageHeader(
          title: RemoteSourcesLocalizations.of(context).libraryChooseSourceType,
          onBack: onBack,
          showBack: !handheld,
        ),
      ),
      Expanded(
        child: ContentWidthList(
          maxWidth: width,
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          builder: (padding) => ListView(
            padding: padding,
            children: [
              _SourcePicker(
                onPicked: onPicked,
                handheld: handheld,
                addingTo: addingTo,
                localChoices: localChoices,
                folders: folders,
                onFolderAdd: onFolderAdd,
              ),
            ],
          ),
        ),
      ),
    ],
  );
}

/// The sources, by where they are, and the way to add one.
class _SourcesList extends StatelessWidget {
  const _SourcesList({
    required this.sources,
    required this.width,
    required this.handheld,
    required this.floatingAdd,
    required this.localSources,
    required this.localChoices,
    required this.folders,
    required this.onPicked,
    required this.onFolderAdd,
    required this.onFolder,
    required this.onEdit,
    required this.onAdd,
  });

  final LibrarySourceManager sources;
  final double width;
  final bool handheld;
  final bool? floatingAdd;
  final List<Widget> localSources;
  final List<Widget> localChoices;
  final LocalFolders? folders;
  final ValueChanged<RemoteSourceType> onPicked;
  final VoidCallback onFolderAdd;
  final ValueChanged<String> onFolder;
  final ValueChanged<RemoteSourceConfig> onEdit;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final l10n = RemoteSourcesLocalizations.of(context);
    final theme = Theme.of(context);
    final remotes = sources.remotes;
    final folders = this.folders;
    final empty =
        remotes.isEmpty &&
        localSources.isEmpty &&
        (folders?.paths.isEmpty ?? true);
    // Folders and the device's own libraries, then the servers and accounts:
    // the ones that are here, and the ones that are not.
    final local = [
      for (final local in localSources) local,
      if (folders != null)
        for (final path in folders.paths)
          SourcePanel(
            key: ValueKey(path),
            onTap: () => onFolder(path),
            child: ListTile(
              leading: PlatformGlyph(
                folderKindIcon(folders.kindOf(path)),
                size: 32,
              ),
              title: Text(_folderName(path)),
              subtitle: Text(path),
              trailing: const PlatformGlyph(Icons.edit_outlined, size: 20),
            ),
          ),
    ];
    final remote = [
      for (final remote in remotes)
        RemoteSourceCard(
          key: ValueKey(remote.id),
          source: remote,
          loading: sources.isLoading(remote.id),
          error: sources.errorOf(remote.id),
          cover: () => sources.sourceCover(remote.id),
          onEdit: () => onEdit(remote),
        ),
    ];
    // A phone adds from a button that floats at the bottom, in reach of the
    // thumb; where there is room it is the first thing on the page.
    final floating = (floatingAdd ?? handheld) && !empty;
    final list = ContentWidthList(
      maxWidth: width,
      padding: const EdgeInsets.all(12),
      builder: (padding) => ListView(
        padding: floating
            // Room under the last row for the button over the list.
            ? padding + const EdgeInsets.only(bottom: 88)
            : padding,
        children: [
          if (!handheld) ...[
            PreferencesPageHeader(
              icon: Icons.dns_outlined,
              text: localizations.libraryMediaSources,
              hint: l10n.libraryMediaSourcesPageHint,
            ),
            const SizedBox(height: 12),
          ],
          if (empty) ...[
            // A phone has no page header to say what these are.
            if (handheld) ...[
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text(
                  localizations.mobileRemoteSourcesHint,
                  style: theme.textTheme.bodySmall,
                ),
              ),
              const SizedBox(height: 12),
            ],
            _SourcePicker(
              onPicked: onPicked,
              handheld: handheld,
              localChoices: localChoices,
              folders: folders,
              onFolderAdd: onFolderAdd,
            ),
          ] else ...[
            if (!floating) ...[
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: PlatformFilledButton.icon(
                  onPressed: onAdd,
                  icon: const PlatformGlyph(Icons.add, size: 18),
                  label: Text(l10n.libraryAddSource),
                ),
              ),
              const SizedBox(height: 16),
            ],
            if (local.isNotEmpty)
              _SourceSection(
                icon: Icons.folder_outlined,
                title: l10n.libraryLocalSources,
                hint: l10n.libraryLocalSourcesHint,
                rows: local,
              ),
            if (remote.isNotEmpty)
              _SourceSection(
                icon: Icons.cloud_outlined,
                title: l10n.libraryRemoteSources,
                hint: l10n.libraryRemoteSourcesHint,
                rows: remote,
              ),
          ],
        ],
      ),
    );
    if (!floating) return list;
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: onAdd,
        icon: const PlatformGlyph(Icons.add),
        label: Text(l10n.libraryAddSource),
      ),
      body: list,
    );
  }
}

/// A section of sources: its heading, then its rows. One row stands as it
/// is under the heading, as a card around a single card would be two boxes;
/// more are listed in the card the group gives them.
class _SourceSection extends StatelessWidget {
  const _SourceSection({
    required this.icon,
    required this.title,
    required this.hint,
    required this.rows,
  });

  final IconData icon;
  final String title;
  final String hint;
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (rows.length == 1) ...[
        PrefsHeading(icon: icon, text: title, hint: hint, section: true),
        const SizedBox(height: 8),
        rows.single,
      ] else
        PreferencesGroup(
          icon: icon,
          title: title,
          hint: hint,
          child: _SourceList(rows),
        ),
      const SizedBox(height: 16),
    ],
  );
}

/// The rows of a group of sources, in the card the group gives them.
class _SourceList extends StatelessWidget {
  const _SourceList(this.rows);

  final List<Widget> rows;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final row in rows)
          Padding(padding: const EdgeInsets.only(bottom: 8), child: row),
      ],
    ),
  );
}

/// The last part of a folder's [path], as its name.
String _folderName(String path) {
  final parts = path.split(RegExp(r"[\\/]")).where((part) => part.isNotEmpty);
  return parts.isEmpty ? path : parts.last;
}

/// What is known of a folder that is a source, and the way to remove it.
class _LocalFolderView extends StatelessWidget {
  const _LocalFolderView({
    required this.path,
    required this.kind,
    required this.onKind,
    required this.showBack,
    required this.onBack,
    required this.onRemove,
  });

  final String path;
  final FolderKind kind;

  /// Asks what the folder holds.
  final VoidCallback onKind;
  final bool showBack;
  final VoidCallback onBack;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final l10n = RemoteSourcesLocalizations.of(context);
    final theme = Theme.of(context);
    return Column(
      children: [
        ContentWidth(
          maxWidth: showBack ? double.infinity : maxContentWidth,
          child: PreferencesSubpageHeader(
            title: _folderName(path),
            leading: PlatformGlyph(folderKindIcon(kind), size: 32),
            showBack: showBack,
            onBack: onBack,
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: ContentWidth(
              maxWidth: showBack ? double.infinity : maxContentWidth,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    l10n.libraryLocalFolder,
                    style: theme.textTheme.titleSmall,
                  ),
                  const SizedBox(height: 4),
                  Text(path),
                  const SizedBox(height: 16),
                  SourcePanel(
                    key: const ValueKey("folder-kind"),
                    onTap: onKind,
                    child: ListTile(
                      leading: PlatformGlyph(folderKindIcon(kind)),
                      title: Text(l10n.libraryFolderKind),
                      subtitle: Text(folderKindName(l10n, kind)),
                      trailing: const PlatformGlyph(
                        Icons.edit_outlined,
                        size: 20,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    l10n.libraryLocalFolderHint,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 24),
                  RemoveSourceButton(
                    confirmation: l10n.libraryRemoveFolderConfirm(
                      _folderName(path),
                    ),
                    onRemove: onRemove,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
