import "dart:async";

import "package:amped_core/amped_core.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_remote_sources/amped_remote_sources.dart";
import "package:material_ui/material_ui.dart";

import "device_music.dart";
import "mobile_library_view.dart" show folderName;
import "mobile_preferences_page.dart";
import "mobile_shell.dart";

/// The Media Library's sources: music on the phone and the remote sources
/// (Plex, Jellyfin...), added from one list of choices. The forms are the
/// desktop's.
class MobileSourcesPage extends StatefulWidget {
  const MobileSourcesPage({
    required this.shell,
    this.adding = false,
    this.editing,
    super.key,
  });

  final MobileShell shell;

  /// Whether it is only for adding a source: it opens on the kinds there
  /// are, and closes when done.
  final bool adding;

  /// The server it is only for editing, or null. It closes when done.
  final RemoteSourceConfig? editing;

  @override
  State<MobileSourcesPage> createState() => _MobileSourcesPageState();
}

class _MobileSourcesPageState extends State<MobileSourcesPage> {
  Route<void>? _route;

  /// Whether the screen was wide at the last build, to tell a rotation.
  bool? _wasWide;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final shell = widget.shell;
    if (_route == null) {
      _route = ModalRoute.of(context) as Route<void>?;
      shell.sourcesRoute = _route;
    }
    final wide =
        MediaQuery.sizeOf(context).width >= MobilePreferencesPage.wideWidth;
    if (_wasWide == false && wide) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _widen());
    }
    _wasWide = wide;
  }

  /// With no Preferences under this page to take over, opens them in its
  /// place.
  void _widen() {
    if (!mounted) return;
    final shell = widget.shell;
    final route = _route;
    if (route == null ||
        !route.isActive ||
        shell.sourcesStep == SourcesStep.form ||
        shell.navigator.isOpen(AppDestination.preferences)) {
      return;
    }
    final picking = shell.sourcesStep == SourcesStep.picking;
    final navigator = Navigator.of(context);
    picking ? shell.showAddSource(context) : shell.showMediaSources(context);
    navigator.removeRoute(route);
  }

  @override
  void dispose() {
    if (widget.shell.sourcesRoute == _route) widget.shell.sourcesRoute = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PlatformScaffold(
    appBar: PlatformAppBar(
      title: Text(widget.shell.localizations.mobileMediaSources),
    ),
    body: SafeArea(
      child: MobileSourcesView(
        shell: widget.shell,
        adding: widget.adding,
        editing: widget.editing,
        onStep: (step) => widget.shell.sourcesStep = step,
      ),
    ),
  );
}

/// The sources themselves, without a page around them: what the page shows,
/// and what the wide Preferences screen shows as its Media Sources page.
class MobileSourcesView extends StatelessWidget {
  const MobileSourcesView({
    required this.shell,
    this.adding = false,
    this.editing,
    this.handheld = true,
    this.openPicker = false,
    this.onStep,
    super.key,
  });

  final MobileShell shell;

  /// Whether it opens on the kinds of source to pick from, in the sheet that
  /// a page with room has for them. A page of its own has [adding] instead.
  final bool openPicker;

  /// Told what it shows, as [RemoteSourcesView.onStep] is.
  final ValueChanged<SourcesStep>? onStep;

  /// Whether it is only for adding a source: it opens on the kinds there
  /// are, and closes when done.
  final bool adding;

  /// The server it is only for editing, or null. It closes when done.
  final RemoteSourceConfig? editing;

  /// Whether it fills a page of its own, as on a phone. Off in a page of the
  /// wide Preferences screen, which gives it the heading the other pages have.
  final bool handheld;

  @override
  Widget build(BuildContext context) {
    final text = shell.localizations;
    return ListenableBuilder(
      listenable: Listenable.merge([?shell.music, shell.videoFolders]),
      builder: (context, _) {
        final music = shell.music;
        final direct = adding || editing != null;
        return RemoteSourcesView(
          sources: shell.sources,
          handheld: handheld,
          floatingAdd: true,
          startPicking: adding || openPicker,
          onStep: onStep,
          // With room, the kinds are picked in a sheet over the page; a
          // phone's page is the whole screen, and has them in it.
          pickInSheet: !handheld,
          onSheet: (open) {
            shell.sourceSheetOpen = open;
            if (open) shell.addSourceShown = shell.addSourceRequests;
          },
          startEditing: editing,
          onClose: direct ? () => Navigator.of(context).pop() : null,
          localSources: [
            // The Music library is a source without being added.
            if (music is MusicAppLibrary)
              SourcePanel(
                key: const ValueKey("music-library"),
                onTap: () => unawaited(
                  music.allowed ?? false
                      ? shell.bridge.openSettings()
                      : _allow(music),
                ),
                child: PlatformListTile(
                  leading: const PlatformGlyph(Icons.smartphone),
                  title: Text(text.mobileMusicLibrary),
                  subtitle: Text(
                    music.allowed ?? false
                        ? text.mobileMusicLibraryHint
                        : text.mobileAllowMusic,
                  ),
                  // Where access is given and taken back.
                  trailing: PlatformIconButton(
                    tooltip: text.mobileSettings,
                    icon: const PlatformGlyph(Icons.settings_outlined),
                    onPressed: () => unawaited(shell.bridge.openSettings()),
                  ),
                ),
              ),
            if (music is FolderMusic)
              for (final folder in music.folders)
                SourcePanel(
                  key: ValueKey(folder),
                  child: PlatformListTile(
                    leading: PlatformGlyph(
                      folderKindIcon(music.watched.kindFor(folder)),
                    ),
                    title: Text(folderName(folder)),
                    subtitle: Text(folder),
                    onTap: () => unawaited(_changeKind(context, music, folder)),
                    trailing: PlatformIconButton(
                      tooltip: text.delete,
                      icon: const PlatformGlyph(Icons.delete_outline),
                      onPressed: () => unawaited(
                        _confirmRemove(
                          context,
                          text.mobileRemoveFolderConfirm(folderName(folder)),
                          () => music.remove(folder),
                        ),
                      ),
                    ),
                  ),
                ),
            for (final folder in shell.videoFolders.folders)
              SourcePanel(
                key: ValueKey("$videoSourcePrefix${folder.id}"),
                child: PlatformListTile(
                  leading: const PlatformGlyph(Icons.video_library),
                  title: Text(folder.name),
                  subtitle: Text(
                    folder.reachable
                        ? text.mobileVideoFolder
                        : text.mobileVideoFolderUnreachable,
                  ),
                  trailing: PlatformIconButton(
                    tooltip: text.delete,
                    icon: const PlatformGlyph(Icons.delete_outline),
                    onPressed: () => unawaited(
                      _confirmRemove(
                        context,
                        text.mobileRemoveFolderConfirm(folder.name),
                        () => shell.videoFolders.remove(folder.id),
                      ),
                    ),
                  ),
                ),
              ),
          ],
          localChoices: [
            // Also when only adding: with no source yet, this is the way in.
            if (editing == null && music is FolderMusic)
              SourceChoice.icon(
                icon: Icons.folder,
                title: text.mobileFolderSource,
                description: text.mobileFolderSourceHint,
                onTap: () => unawaited(_addFolder(context)),
              ),
            // iOS keeps the system's folder picker for videos; Android adds
            // them as folders, through the kind dialog the folder opens.
            if (editing == null && music is! FolderMusic)
              SourceChoice.icon(
                icon: Icons.video_library,
                title: text.mobileVideoFolder,
                description: text.mobileVideoFolderHint,
                onTap: () => unawaited(_addVideoFolder(context)),
              ),
          ],
        );
      },
    );
  }

  /// Adds a folder. A page that is only for adding closes once it has one.
  Future<void> _addFolder(BuildContext context) async {
    final added = await shell.addMediaFolder();
    if (added && adding && context.mounted) Navigator.of(context).pop();
  }

  Future<void> _addVideoFolder(BuildContext context) async {
    final added = await shell.videoFolders.add();
    if (added && adding && context.mounted) Navigator.of(context).pop();
  }

  /// Asks what [folder] holds now.
  Future<void> _changeKind(
    BuildContext context,
    FolderMusic music,
    String folder,
  ) async {
    final kind = await pickFolderKind(
      context,
      kinds: handheldFolderKinds,
      selected: music.watched.kindFor(folder),
    );
    if (kind != null) await music.watched.setKind(folder, kind);
  }

  /// Asks [question], and calls [remove] once it is confirmed: a folder is
  /// too much to lose to one stray tap.
  Future<void> _confirmRemove(
    BuildContext context,
    String question,
    Future<void> Function() remove,
  ) async {
    final text = shell.localizations;
    final confirmed = await showPlatformDialog<bool>(
      context: context,
      builder: (context) => PlatformDialog(
        content: Text(question),
        actions: [
          PlatformTextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(text.cancel),
          ),
          PlatformFilledButton(
            key: const ValueKey("source-remove-confirm"),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(text.libraryRemoveSource),
          ),
        ],
      ),
    );
    if (confirmed ?? false) await remove();
  }

  /// Asks for the Music library; the system asks only once, after which its
  /// settings are where it is allowed.
  Future<void> _allow(MusicAppLibrary music) async {
    await music.load();
    if (music.allowed == false) await shell.bridge.openSettings();
  }
}
