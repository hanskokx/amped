import "dart:async";

import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_preferences/amped_preferences.dart";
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
    this.floatingAdd,
    this.localSources = const [],
    this.localChoices = const [],
    this.folders,
    this.startPicking = false,
    this.pickInSheet = false,
    this.onSheet,
    this.startEditing,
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

  /// The source it opens editing, or null.
  final RemoteSourceConfig? startEditing;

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
  late bool _picking = widget.startPicking && !widget.pickInSheet;

  @override
  void initState() {
    super.initState();
    if (widget.startPicking && widget.pickInSheet) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_showSheet());
      });
    }
  }

  /// Shows the kinds of source in a bottom sheet; picking one closes it and
  /// opens that kind's form in the page.
  Future<void> _showSheet() async {
    widget.onSheet?.call(true);
    final text = AppLocalizations.of(context);
    try {
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        showDragHandle: true,
        builder: (sheet) => SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  text.libraryChooseSourceType,
                  style: Theme.of(sheet).textTheme.titleLarge,
                ),
              ),
              SourceTypePicker(
                handheld: widget.handheld,
                first: _choices(sheet),
                onPicked: (type) {
                  Navigator.of(sheet).pop();
                  if (mounted) _pick(type);
                },
              ),
            ],
          ),
        ),
      );
    } finally {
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
  double get _width => widget.handheld ? maxContentWidth : maxPreferencesWidth;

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
    // Folders and the device's own libraries, then the servers and accounts:
    // the ones that are here, and the ones that are not.
    final local = [
      for (final local in widget.localSources) local,
      if (folders != null)
        for (final path in folders.paths)
          SourcePanel(
            key: ValueKey(path),
            onTap: () => setState(() => _folder = path),
            child: ListTile(
              leading: const Icon(Icons.folder, size: 32),
              title: Text(_folderName(path)),
              subtitle: Text(path),
              trailing: const Icon(Icons.edit_outlined, size: 20),
            ),
          ),
    ];
    final remote = [
      for (final remote in remotes)
        RemoteSourceCard(
          key: ValueKey(remote.id),
          source: remote,
          loading: _sources.isLoading(remote.id),
          error: _sources.errorOf(remote.id),
          cover: () => _sources.sourceCover(remote.id),
          onEdit: () => setState(() => _editing = remote),
        ),
    ];
    void add() => widget.pickInSheet
        ? unawaited(_showSheet())
        : setState(() => _picking = true);
    // A phone adds from a button that floats at the bottom, in reach of the
    // thumb; where there is room it is the first thing on the page.
    final floating = (widget.floatingAdd ?? widget.handheld) && !empty;
    final list = ContentWidthList(
      maxWidth: _width,
      padding: const EdgeInsets.all(12),
      builder: (padding) => ListView(
        padding: floating
            // Room under the last row for the button over the list.
            ? padding + const EdgeInsets.only(bottom: 88)
            : padding,
        children: [
          if (!widget.handheld) ...[
            PreferencesPageHeader(
              icon: Icons.dns_outlined,
              text: localizations.libraryMediaSources,
              hint: localizations.libraryMediaSourcesPageHint,
            ),
            const SizedBox(height: 12),
          ],
          if (empty)
            PreferencesGroup(
              icon: Icons.dns_outlined,
              title: localizations.librarySourcesSection,
              hint: widget.handheld
                  ? localizations.mobileRemoteSourcesHint
                  : null,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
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
                ),
              ),
            )
          else ...[
            if (!floating) ...[
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: FilledButton.icon(
                  onPressed: add,
                  icon: const Icon(Icons.add, size: 18),
                  label: Text(localizations.libraryAddSource),
                ),
              ),
              const SizedBox(height: 16),
            ],
            if (local.isNotEmpty)
              ..._section(
                icon: Icons.folder_outlined,
                title: localizations.libraryLocalSources,
                hint: localizations.libraryLocalSourcesHint,
                rows: local,
              ),
            if (remote.isNotEmpty)
              ..._section(
                icon: Icons.cloud_outlined,
                title: localizations.libraryRemoteSources,
                hint: localizations.libraryRemoteSourcesHint,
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
        onPressed: add,
        icon: const Icon(Icons.add),
        label: Text(localizations.libraryAddSource),
      ),
      body: list,
    );
  }
}

/// A section of sources: its heading, then its rows. One row stands as it
/// is under the heading, as a card around a single card would be two boxes;
/// more are listed in the card the group gives them.
List<Widget> _section({
  required IconData icon,
  required String title,
  required String hint,
  required List<Widget> rows,
}) => [
  if (rows.length == 1) ...[
    PrefsHeading(icon: icon, text: title, hint: hint, section: true),
    const SizedBox(height: 8),
    rows.single,
  ] else
    PreferencesGroup(
      icon: icon,
      title: title,
      hint: hint,
      child: _sourceList(rows),
    ),
  const SizedBox(height: 16),
];

/// The rows of a group of sources, in the card the group gives them.
Widget _sourceList(List<Widget> rows) => Padding(
  padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final row in rows)
        Padding(padding: const EdgeInsets.only(bottom: 8), child: row),
    ],
  ),
);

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
