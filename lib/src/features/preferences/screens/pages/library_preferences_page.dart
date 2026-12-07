import "dart:async";

import "package:amped_l10n/amped_l10n.dart";
import "package:material_ui/material_ui.dart";

import "../../../../app/amped_shell.dart";
import "../../../../app/content_width.dart";
import "../../../../library/library_source_manager.dart";
import "../../../remote_source/classes/remote_source_type.dart";
import "../../../remote_source/widgets/preferences_subpage_header.dart";
import "../../../remote_source/widgets/remote_source_card.dart";
import "../../../remote_source/widgets/source_type_picker.dart";
import "../../widgets/remote_sources/remote_source.dart";

/// Preferences > General Preferences > Remote sources: the servers and online
/// accounts in the Media Library's tree.
class LibraryPreferencesPage extends StatelessWidget {
  const LibraryPreferencesPage({required this.shell, super.key});

  final AmpedShell shell;

  @override
  Widget build(BuildContext context) =>
      RemoteSourcesView(sources: shell.sources);
}

/// The list of [sources], and the views that add and edit them.
class RemoteSourcesView extends StatefulWidget {
  const RemoteSourcesView({
    required this.sources,
    this.handheld = false,
    this.localSources = const [],
    this.localChoices = const [],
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

  LibrarySourceManager get _sources => widget.sources;

  void _showList() {
    if (widget.onClose case final close?) return close();
    setState(() {
      _picking = false;
      _adding = null;
      _editing = null;
    });
  }

  void _pick(RemoteSourceType type) => setState(() => _adding = type);

  /// Whether the back button of the page around this steps back within it:
  /// from a form to the kinds, or from the kinds or an edit to the list.
  bool get _stepsBack =>
      _adding != null ||
      (widget.onClose == null && (_picking || _editing != null));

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

  Widget _buildPicker(BuildContext context) {
    return Column(
      children: [
        ContentWidth(
          child: PreferencesSubpageHeader(
            title: AppLocalizations.of(context).libraryChooseSourceType,
            onBack: _showList,
            showBack: !widget.handheld,
          ),
        ),
        Expanded(
          child: ContentWidthList(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            builder: (padding) => ListView(
              padding: padding,
              children: [
                SourceTypePicker(
                  onPicked: _pick,
                  handheld: widget.handheld,
                  first: widget.localChoices,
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
    final empty = remotes.isEmpty && widget.localSources.isEmpty;
    final quiet = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return ContentWidthList(
      padding: const EdgeInsets.all(12),
      builder: (padding) => ListView(
        padding: padding,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.handheld
                          ? localizations.mobileMediaSources
                          : localizations.libraryRemoteSources,
                      style: theme.textTheme.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      widget.handheld
                          ? localizations.mobileRemoteSourcesHint
                          : localizations.libraryRemoteSourcesHint,
                      style: quiet,
                    ),
                  ],
                ),
              ),
              if (!empty) ...[
                const SizedBox(width: 12),
                FilledButton.icon(
                  onPressed: () => setState(() => _picking = true),
                  icon: const Icon(Icons.add, size: 18),
                  label: Text(localizations.libraryAddSource),
                ),
              ],
            ],
          ),
          const SizedBox(height: 16),
          for (final local in widget.localSources)
            Padding(padding: const EdgeInsets.only(bottom: 8), child: local),
          if (empty) ...[
            if (!widget.handheld) ...[
              Text(localizations.libraryNoRemoteSources),
              const SizedBox(height: 16),
            ],
            Text(
              localizations.libraryChooseSourceType,
              style: theme.textTheme.titleSmall,
            ),
            const SizedBox(height: 8),
            SourceTypePicker(
              onPicked: _pick,
              handheld: widget.handheld,
              first: widget.localChoices,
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
                onRemove: () => unawaited(_sources.remove(remote.id)),
              ),
            ),
        ],
      ),
    );
  }
}
