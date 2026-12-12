import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_shared_ui/amped_shared_ui.dart";
import "package:material_ui/material_ui.dart";

import "../widgets/preferences_subpage_header.dart";
import "../widgets/remote_source_card.dart";
import "../widgets/remove_source_button.dart";
import "../widgets/source_choice.dart";
import "../widgets/source_panel.dart";
import "../widgets/source_type_picker.dart";
import "source_form.dart";

/// The Media Sources page of the Preferences dialog.
const PreferencesPage mediaSourcesPreferences = PreferencesPage("mediaSources");

/// Preferences > Media Library > Media Sources: the folders, servers and
/// online accounts in the Media Library's tree.
class LibraryPreferencesPage extends StatelessWidget {
  const LibraryPreferencesPage({
    required this.sources,
    required this.watchFolders,
    required this.onAddFolder,
    this.startEditing,
    super.key,
  });

  /// The source it opens editing, or null.
  final RemoteSourceConfig? startEditing;

  final LibrarySourceManager sources;
  final WatchFolders watchFolders;

  /// Asks for a folder to add.
  final VoidCallback onAddFolder;

  /// The page as the Preferences dialog lists it. [startEditing] is the
  /// source to open on the form of, and [edits] counts the requests for one:
  /// each starts the page over.
  static PreferencesPageSpec spec({
    required LibrarySourceManager sources,
    required WatchFolders watchFolders,
    required VoidCallback onAddFolder,
    required RemoteSourceConfig? Function() startEditing,
    required int Function() edits,
  }) => PreferencesPageSpec(
    page: mediaSourcesPreferences,
    title: (localizations) => localizations.libraryMediaSources,
    icon: Icons.dns_outlined,
    builder: (context, {required active}) => LibraryPreferencesPage(
      key: ValueKey(edits()),
      startEditing: startEditing(),
      sources: sources,
      watchFolders: watchFolders,
      onAddFolder: onAddFolder,
    ),
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: watchFolders,
    builder: (context, _) => RemoteSourcesView(
      sources: sources,
      startEditing: startEditing,
      folders: LocalFolders(
        paths: watchFolders.folders,
        onAdd: onAddFolder,
        onRemove: watchFolders.remove,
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
  });

  final List<String> paths;

  /// Asks for a folder to add.
  final VoidCallback onAdd;
  final void Function(String path) onRemove;
}

/// The list of [sources], and the views that add and edit them.
class RemoteSourcesView extends StatefulWidget {
  const RemoteSourcesView({
    required this.sources,
    this.handheld = false,
    this.localSources = const [],
    this.localChoices = const [],
    this.folders,
    this.startPicking = false,
    this.startEditing,
    this.onClose,
    super.key,
  });

  /// Whether it opens on the kinds of source to pick from.
  final bool startPicking;

  /// The source it opens editing, or null.
  final RemoteSourceConfig? startEditing;

  /// Where leaving a view goes; the list of sources when null.
  final VoidCallback? onClose;

  final LibrarySourceManager sources;

  /// Whether it is shown on a phone or tablet, which plays no video.
  final bool handheld;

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
  late bool _picking = widget.startPicking;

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

  @override
  Widget build(BuildContext context) {
    final inner = _buildStep(context);
    if (!widget.handheld) return inner;
    // The page's own back button is the only one: it steps back here first.
    return PopScope(
      canPop: !_stepsBack,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: inner,
    );
  }

  Widget _buildStep(BuildContext context) {
    if (_folder case final folder? when widget.folders != null) {
      return _LocalFolderView(
        path: folder,
        showBack: !widget.handheld,
        onBack: _showList,
        onRemove: () {
          widget.folders!.onRemove(folder);
          _showList();
        },
      );
    }
    final editing = _editing;
    final type = editing?.type ?? _adding;
    if (type != null) {
      return SourceForm(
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
    }
    return ListenableBuilder(
      listenable: _sources,
      builder: (context, _) =>
          _picking ? _buildPicker(context) : _buildList(context),
    );
  }

  /// How wide the page's contents get: the window's width on a desktop, a
  /// readable column on a phone or tablet.
  double get _width => widget.handheld ? maxContentWidth : double.infinity;

  /// The kinds of source on this device to pick from, before the remote ones.
  List<Widget> _choices(BuildContext context) {
    final folders = widget.folders;
    final localizations = AppLocalizations.of(context);
    return [
      ...widget.localChoices,
      if (folders != null)
        SourceChoice.icon(
          key: const ValueKey("local-folder"),
          icon: Icons.folder,
          title: localizations.libraryLocalFolder,
          description: localizations.libraryLocalFolderHint,
          onTap: () {
            setState(() => _picking = false);
            folders.onAdd();
          },
        ),
    ];
  }

  Widget _buildPicker(BuildContext context) {
    return Column(
      children: [
        ContentWidth(
          maxWidth: _width,
          child: PreferencesSubpageHeader(
            title: AppLocalizations.of(context).libraryChooseSourceType,
            onBack: _showList,
            showBack: !widget.handheld,
          ),
        ),
        Expanded(
          child: ContentWidthList(
            maxWidth: _width,
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            builder: (padding) => ListView(
              padding: padding,
              children: [
                SourceTypePicker(
                  onPicked: _pick,
                  handheld: widget.handheld,
                  first: _choices(context),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildList(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final remotes = _sources.remotes;
    final folders = widget.folders;
    final empty =
        remotes.isEmpty &&
        widget.localSources.isEmpty &&
        (folders?.paths.isEmpty ?? true);
    return ContentWidthList(
      maxWidth: _width,
      padding: const EdgeInsets.all(12),
      builder: (padding) => ListView(
        padding: padding,
        children: [
          PreferencesGroup(
            icon: Icons.dns_outlined,
            title: widget.handheld
                ? localizations.mobileMediaSources
                : localizations.libraryMediaSources,
            hint: widget.handheld
                ? localizations.mobileRemoteSourcesHint
                : localizations.libraryMediaSourcesHint,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!empty) ...[
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: FilledButton.icon(
                        onPressed: () => setState(() => _picking = true),
                        icon: const Icon(Icons.add, size: 18),
                        label: Text(localizations.libraryAddSource),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  for (final local in widget.localSources)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: local,
                    ),
                  if (folders != null)
                    for (final path in folders.paths)
                      Padding(
                        key: ValueKey(path),
                        padding: const EdgeInsets.only(bottom: 8),
                        child: SourcePanel(
                          onTap: () => setState(() => _folder = path),
                          child: ListTile(
                            leading: const Icon(Icons.folder, size: 32),
                            title: Text(_folderName(path)),
                            subtitle: Text(path),
                            trailing: const Icon(
                              Icons.edit_outlined,
                              size: 20,
                            ),
                          ),
                        ),
                      ),
                  if (empty) ...[
                    Text(
                      localizations.libraryChooseSourceType,
                      style: theme.textTheme.titleSmall,
                    ),
                    const SizedBox(height: 8),
                    SourceTypePicker(
                      onPicked: _pick,
                      handheld: widget.handheld,
                      first: _choices(context),
                    ),
                  ],
                  for (final remote in remotes)
                    Padding(
                      key: ValueKey(remote.id),
                      padding: const EdgeInsets.only(bottom: 8),
                      child: RemoteSourceCard(
                        source: remote,
                        loading: _sources.isLoading(remote.id),
                        error: _sources.errorOf(remote.id),
                        onEdit: () => setState(() => _editing = remote),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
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
    required this.showBack,
    required this.onBack,
    required this.onRemove,
  });

  final String path;
  final bool showBack;
  final VoidCallback onBack;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Column(
      children: [
        ContentWidth(
          maxWidth: showBack ? double.infinity : maxContentWidth,
          child: PreferencesSubpageHeader(
            title: _folderName(path),
            leading: const Icon(Icons.folder, size: 32),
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
                    localizations.libraryLocalFolder,
                    style: theme.textTheme.titleSmall,
                  ),
                  const SizedBox(height: 4),
                  Text(path),
                  const SizedBox(height: 8),
                  Text(
                    localizations.libraryLocalFolderHint,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 24),
                  RemoveSourceButton(
                    confirmation: localizations.libraryRemoveFolderConfirm(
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
