import "dart:async";

import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:amped_skin/amped_skin.dart";
import "package:material_ui/material_ui.dart";
import "package:window_dock/window_dock.dart" show NativeMenuItem;

import "../features/remote_source/classes/remote_source_type.dart";
import "../library/library_sources.dart";
import "../library/library_view.dart";
import "../library/library_view_settings.dart";
import "../library/watch_folders.dart";
import "device_music.dart";
import "mobile_library_frame.dart";
import "mobile_library_menus.dart";
import "mobile_shell.dart";
import "mobile_sources_page.dart";

/// The id of the tree's section of the music on the phone itself.
const deviceSectionId = "device";

/// The sections of a phone's Media Library: the music on the phone (the
/// Music library on iOS, the added folders on Android) and the remote
/// sources. The library view adds the playlists and statistics. With
/// [onAddSource], each section of servers ends in a row that calls it, and
/// the "Remote" one is there even with none. [onAddFolder] does the same for
/// the folders of an Android phone; iOS has no folders in its library.
List<LibrarySourceSection> mobileSections(
  MobileShell shell, {
  VoidCallback? onAddSource,
  VoidCallback? onAddFolder,
}) {
  final music = shell.music;
  final device = <LibrarySource>[
    if (music is MusicAppLibrary && (music.allowed ?? false))
      LibrarySource(
        id: musicSourceId,
        label: shell.localizations.mobileOnThisDevice,
        library: music.library,
        icon: Icons.smartphone,
        emptyMessage: music.reading
            ? shell.localizations.mlTrackCount(0)
            : shell.localizations.mobileMusicLibraryEmpty,
        onOpen: () => unawaited(music.load()),
      ),
    if (music is FolderMusic)
      for (final folder in music.folders)
        LibrarySource(
          id: "$folderSourcePrefix$folder",
          label: folderName(folder),
          library: music.libraryOf(folder),
          icon: Icons.folder,
          hasMenu: true,
          emptyMessage: shell.localizations.mobileNoMusicInFolder,
        ),
  ];
  final denied = music is MusicAppLibrary && music.allowed == false;
  final addFolder = music is FolderMusic ? onAddFolder : null;
  return [
    if (device.isNotEmpty || denied || addFolder != null)
      LibrarySourceSection(
        id: deviceSectionId,
        kind: LibrarySourceKind.local,
        sources: device,
        actions: [
          // Where the Music library would be: the way to let Amped read it.
          if (denied)
            LibrarySectionAction(
              shell.localizations.mobileAllowMusic,
              () => unawaited(shell.bridge.openSettings()),
              icon: Icons.lock_open,
            ),
          if (addFolder != null)
            LibrarySectionAction(
              shell.localizations.mobileAddFolderRow,
              addFolder,
              icon: Icons.add,
            ),
        ],
      ),
    ..._serverSections(shell, onAddSource),
  ];
}

List<LibrarySourceSection> _serverSections(
  MobileShell shell,
  VoidCallback? onAddSource,
) {
  final servers = [
    for (final section in shell.sources.sections(
      localLabel: shell.localizations.mlSourceLocal,
    ))
      if (section.kind == LibrarySourceKind.remote ||
          section.kind == LibrarySourceKind.podcasts ||
          section.kind == LibrarySourceKind.audiobooks)
        section,
  ];
  if (onAddSource == null) return servers;
  final add = LibrarySectionAction(
    shell.localizations.mobileAddSourceRow,
    onAddSource,
    icon: Icons.add,
  );
  return [
    // Where the first server is added from.
    if (!servers.any((s) => s.kind == LibrarySourceKind.remote))
      LibrarySourceSection(
        id: remoteSectionId,
        kind: LibrarySourceKind.remote,
        sources: const [],
        actions: [add],
      ),
    for (final section in servers)
      LibrarySourceSection(
        id: section.id,
        kind: section.kind,
        label: section.label,
        sources: section.sources,
        actions: [...section.actions, add],
      ),
  ];
}

/// The sources of [mobileSections].
List<LibrarySource> mobileSources(MobileShell shell) => [
  for (final section in mobileSections(shell)) ...section.sources,
];

/// What a folder's source is called: the folder's own name.
String folderName(String folder) => folder
    .split("/")
    .lastWhere((part) => part.isNotEmpty, orElse: () => folder);

/// How a phone's library starts, before anything was changed: the title
/// first, where a narrow screen shows it, and the details folded away.
const phoneLibrarySettings = LibraryViewSettings(
  musicColumns: [
    LibraryColumn.title,
    LibraryColumn.artist,
    LibraryColumn.length,
    LibraryColumn.rating,
    LibraryColumn.album,
    LibraryColumn.number,
    LibraryColumn.genre,
  ],
  columns: [
    LibraryColumn.title,
    LibraryColumn.published,
    LibraryColumn.length,
    LibraryColumn.progress,
    LibraryColumn.rating,
    LibraryColumn.number,
    LibraryColumn.album,
  ],
  // Episodes and parts are listed, with the picture of their podcast or book.
  podcastLayout: MusicLayout.tracks,
  bookLayout: MusicLayout.tracks,
  coverCollapsed: true,
);

/// The Media Library of a phone or tablet: the desktop's, for touch, in the
/// skin's library window frame and colors. It fills the box it is given,
/// wherever that is (it needs no page of its own, only a MaterialApp with the
/// shell's navigator and messenger above it). The sections are tabs above it,
/// with the sources of the open one below them, in a box of any size: a
/// tablet has the phone's layout too.
class MobileLibraryView extends StatefulWidget {
  const MobileLibraryView({required this.shell, this.onClose, super.key});

  final MobileShell shell;

  /// What the frame's close button does; without it, it closes the shell's
  /// library window.
  final VoidCallback? onClose;

  @override
  State<MobileLibraryView> createState() => _MobileLibraryViewState();
}

class _MobileLibraryViewState extends State<MobileLibraryView> {
  MobileShell get shell => widget.shell;

  /// The settings the view starts with, when none were saved.
  LibraryViewSettings? _settings;

  /// The search, kept here so that it outlives the view inside, which a
  /// change of the window's size may build anew.
  final TextEditingController _search = TextEditingController();

  late final MobileLibraryActions _actions = MobileLibraryActions(
    shell,
    tagsOf: _tagsOf,
  );

  @override
  void initState() {
    super.initState();
    if (!shell.libraryViewSettingsRead) {
      unawaited(
        shell.readLibraryViewSettings().then((_) {
          if (mounted) setState(() {});
        }),
      );
    }
    // The Music library is part of the Media Library without being added:
    // the system asks whether it may be, the first time.
    if (shell.music case final MusicAppLibrary music) unawaited(music.load());
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  TrackTags? _tagsOf(String location) {
    for (final source in mobileSources(shell)) {
      if (source.library?.tagsOf(location) case final tags?) return tags;
    }
    return null;
  }

  /// A menu in the skin's list colors, headed by [title] (what it is of).
  void _menu(List<NativeMenuItem> items, {String? title}) {
    final colors = _colors;
    unawaited(
      shell.showItems(
        items,
        colors: (background: colors.normalBg, text: colors.normal),
        title: title,
      ),
    );
  }

  /// What a menu of the tracks at [paths] says it is of: the track, or how
  /// many there are.
  String _tracksTitle(List<String> paths) {
    if (paths.length != 1) {
      return shell.localizations.mlSelectedTrackCount(paths.length);
    }
    final path = paths.single;
    final title = _tagsOf(path)?.title;
    if (title != null && title.trim().isNotEmpty) return title;
    final name = path.split(RegExp(r"[\\/]")).last;
    final dot = name.lastIndexOf(".");
    return dot > 0 ? name.substring(0, dot) : name;
  }

  PlEditConfig get _colors => shell.skin?.pledit ?? const PlEditConfig();

  void _close() {
    final close = widget.onClose;
    if (close != null) return close();
    shell.setOpen(SkinWindow.library, false);
  }

  /// What the Material parts (the ways to add a source, the music's access)
  /// wear of the skin.
  ThemeData _theme(ThemeData base, PlEditConfig colors) {
    final font = colors.fontName.isEmpty ? "Arial" : colors.fontName;
    return base.copyWith(
      colorScheme: base.colorScheme.copyWith(
        primary: colors.current,
        onPrimary: colors.selectedBg,
        surface: colors.normalBg,
        onSurface: colors.normal,
      ),
      textTheme: base.textTheme.apply(
        bodyColor: colors.normal,
        displayColor: colors.normal,
        fontFamily: font,
      ),
      iconTheme: base.iconTheme.copyWith(color: colors.normal),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: colors.selectedBg,
          foregroundColor: colors.current,
          shape: const RoundedRectangleBorder(),
        ),
      ),
    );
  }

  void _manage() => _openSources(MobileSourcesPage(shell: shell));

  void _addSource() =>
      _openSources(MobileSourcesPage(shell: shell, adding: true));

  void _openSources(MobileSourcesPage page) => unawaited(
    shell.navigatorKey.currentState?.push(
      MaterialPageRoute<void>(builder: (_) => page),
    ),
  );

  /// The menu of [source] (a long press): removing a folder; editing and
  /// removing the server a source is of.
  void _sourceMenu(LibrarySource source) {
    final text = shell.localizations;
    final music = shell.music;
    if (music is FolderMusic && source.id.startsWith(folderSourcePrefix)) {
      final folder = source.id.substring(folderSourcePrefix.length);
      _menu([
        NativeMenuItem(
          label: text.libraryRemoveSource,
          onSelected: () => unawaited(
            _confirmRemove(
              text.mobileRemoveFolderConfirm(source.label),
              () => music.remove(folder),
            ),
          ),
        ),
      ], title: source.label);
      return;
    }
    // A server's audiobooks are a source of their own.
    final id = source.id.startsWith(bookSourcePrefix)
        ? source.id.substring(bookSourcePrefix.length)
        : source.id;
    final server = shell.sources.remotes.where((r) => r.id == id).firstOrNull;
    if (server == null) return;
    _menu([
      NativeMenuItem(
        label: text.libraryEditSource,
        onSelected: () =>
            _openSources(MobileSourcesPage(shell: shell, editing: server)),
      ),
      NativeMenuItem(
        label: text.libraryRemoveSource,
        onSelected: () => unawaited(
          _confirmRemove(
            text.libraryRemoveConfirm(server.name),
            () => shell.sources.remove(server.id),
          ),
        ),
      ),
    ], title: source.label);
  }

  /// Asks [question], and calls [remove] once it is confirmed.
  Future<void> _confirmRemove(
    String question,
    Future<void> Function() remove,
  ) async {
    final text = shell.localizations;
    final confirmed = await showDialog<bool>(
      context: shell.navigatorKey.currentContext ?? context,
      builder: (context) => AlertDialog(
        content: Text(question),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(text.cancel),
          ),
          FilledButton(
            key: const ValueKey("source-remove-confirm"),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(text.libraryRemoveSource),
          ),
        ],
      ),
    );
    if (confirmed ?? false) await remove();
  }

  /// Reads the source [id] anew: the phone's music, or from its server.
  Future<void> _refresh(String id) async {
    final isBooks = id.startsWith(bookSourcePrefix);
    final server = isBooks ? id.substring(bookSourcePrefix.length) : id;
    if (id == musicSourceId || id.startsWith(folderSourcePrefix)) {
      final music = shell.music;
      if (music is MusicAppLibrary && !(music.allowed ?? false)) {
        await music.load();
      } else {
        await music?.rescan();
      }
    } else if (shell.sources.needsLogin(server)) {
      await _reauthenticate(server);
      if (isBooks) await shell.sources.openBooks(server);
    } else if (isBooks) {
      await shell.sources.reload(server);
      await shell.sources.openBooks(server);
    } else {
      await shell.sources.reload(id);
    }
  }

  /// Signs the source [id] in again: in the browser for the ones that signed
  /// in there (Plex), else with a secret asked for here.
  Future<void> _reauthenticate(String id) async {
    final text = shell.localizations;
    String? secret;
    if (!await shell.sources.reauthenticatesInBrowser(id)) {
      if (!mounted) return;
      final label = switch (shell.sources.typeOf(id)) {
        RemoteSourceType.soundcloud => text.librarySoundCloudClientSecret,
        RemoteSourceType.audiobookshelf => text.librarySourceApiToken,
        _ => text.remoteLoginPassword,
      };
      secret = await showDialog<String>(
        context: shell.navigatorKey.currentContext ?? context,
        builder: (_) => _SecretDialog(
          title: shell.sources.nameOf(id) ?? "",
          label: label,
          text: text,
        ),
      );
      if (secret == null || secret.isEmpty) return;
    }
    try {
      await shell.sources.reauthenticate(id, secret: secret);
    } on Object catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(
        context,
      )?.showSnackBar(
        SnackBar(content: Text(text.remoteLoginFailed("$error"))),
      );
    }
  }

  void _showArtwork(String title, ImageProvider image) => unawaited(
    showDialog<void>(
      context: shell.navigatorKey.currentContext ?? context,
      builder: (context) => GestureDetector(
        onTap: () => Navigator.of(context).pop(),
        child: InteractiveViewer(
          child: Image(image: image, semanticLabel: title),
        ),
      ),
    ),
  );

  Future<void> _playAt(String path, Duration at) async {
    await shell.playTracks([path]);
    shell.player.seekTo(at);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    // A change of skin changes the frame and the colors.
    listenable: Listenable.merge([
      shell.skins,
      shell.sources,
      shell.savedPlaylists,
      ?shell.music,
    ]),
    builder: (context, _) {
      final colors = _colors;
      final skin = shell.skin;
      final Widget content = Theme(
        data: _theme(Theme.of(context), colors),
        child: Material(
          color: colors.normalBg,
          textStyle: TextStyle(
            color: colors.normal,
            fontFamily: colors.fontName.isEmpty ? "Arial" : colors.fontName,
          ),
          child: !shell.libraryViewSettingsRead
              ? const SizedBox.expand()
              : LayoutBuilder(
                  builder: (context, box) => _library(box, colors),
                ),
        ),
      );
      if (skin == null || skin.image("gen.bmp") == null) return content;
      return MobileLibraryFrame(
        skin: skin,
        title: shell.localizations.ampedLibraryWindow,
        closeLabel: shell.localizations.mlTouchClose,
        onClose: _close,
        child: content,
      );
    },
  );

  Widget _library(BoxConstraints box, PlEditConfig colors) {
    final text = shell.localizations;
    final settings = _settings ??=
        shell.libraryViewSettings ?? phoneLibrarySettings;
    final sections = mobileSections(
      shell,
      onAddSource: _addSource,
      onAddFolder: () => unawaited(shell.addMusicFolder()),
    );
    final music = shell.music;
    final denied = music is MusicAppLibrary && music.allowed == false;
    // One line: the library may have little height.
    final allow = InkWell(
      onTap: () => unawaited(shell.bridge.openSettings()),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Row(
          children: [
            const Icon(Icons.lock_open, size: 16),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                text.mobileAllowMusic,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const Icon(Icons.chevron_right, size: 16),
          ],
        ),
      ),
    );
    if (sections.every((section) => section.sources.isEmpty) &&
        shell.savedPlaylists.playlists.isEmpty) {
      return Column(
        children: [
          if (denied) allow,
          Expanded(
            child: Center(
              child: FilledButton.icon(
                onPressed: _manage,
                icon: const Icon(Icons.add),
                label: Text(text.mobileAddMediaSource),
              ),
            ),
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (music is MusicAppLibrary && music.reading)
          const LinearProgressIndicator(minHeight: 2),
        Expanded(
          // Android's folders say which of them can't be reached now.
          child: music is FolderMusic
              ? OfflineFolders(
                  notifier: music.watched,
                  child: _view(settings, sections, colors),
                )
              : _view(settings, sections, colors),
        ),
      ],
    );
  }

  Widget _view(
    LibraryViewSettings settings,
    List<LibrarySourceSection> sections,
    PlEditConfig colors,
  ) {
    final text = shell.localizations;
    return LibraryView(
      searchController: _search,
      touch: true,
      sourcesOnTop: true,
      // Where a phone has no local library of its own, the view
      // never shows this one: it lists the sources of [sections].
      library: shell.sources.local,
      sections: sections,
      colors: colors,
      skin: shell.skin,
      localizations: text,
      settings: shell.libraryViewSettings ?? settings,
      onSettingsChanged: shell.saveLibraryViewSettings,
      coverLoader: shell.readCover,
      onOpenArtwork: _showArtwork,
      onPlayAt: (path, at) => unawaited(_playAt(path, at)),
      onPlay: (paths) => unawaited(shell.playTracks(paths)),
      onEnqueue: (paths) => unawaited(shell.addToPlaylist(paths)),
      onSourceMenu: _sourceMenu,
      onContextMenu: (paths) =>
          _menu(_actions.trackMenu(paths), title: _tracksTitle(paths)),
      onShowChoices: _menu,
      onRefresh: _refresh,
      playlists: shell.savedPlaylists,
      playStats: shell.playStats,
      ratings: shell.ratings,
      onSavePlaylist: () => unawaited(shell.saveList()),
      onNewPlaylist: () => unawaited(_actions.newPlaylist()),
      onImportPlaylists: () => unawaited(_actions.importPlaylist()),
      onRemoveFromPlaylist: (id, indices) =>
          unawaited(shell.savedPlaylists.removeAt(id, indices)),
      onMoveInPlaylist: (id, indices, to) =>
          unawaited(shell.savedPlaylists.move(id, indices, to)),
      onPlaylistMenu: (id) => _menu(
        _actions.playlistMenu(id),
        title: shell.savedPlaylists.byId(id)?.name,
      ),
      onPlaylistTrackMenu: (id, indices, paths) => _menu(
        _actions.playlistTrackMenu(id, indices, paths),
        title: _tracksTitle(paths),
      ),
    );
  }
}

/// Asks for the password, token or client secret of a remote source.
class _SecretDialog extends StatefulWidget {
  const _SecretDialog({
    required this.title,
    required this.label,
    required this.text,
  });

  final String title;
  final String label;
  final AppLocalizations text;

  @override
  State<_SecretDialog> createState() => _SecretDialogState();
}

class _SecretDialogState extends State<_SecretDialog> {
  final TextEditingController _password = TextEditingController();

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: TextField(
      key: const ValueKey("source-password"),
      controller: _password,
      autofocus: true,
      obscureText: true,
      decoration: InputDecoration(labelText: widget.label),
      onSubmitted: (value) => Navigator.of(context).pop(value),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: Text(widget.text.cancel),
      ),
      FilledButton(
        key: const ValueKey("source-password-confirm"),
        onPressed: () => Navigator.of(context).pop(_password.text),
        child: Text(widget.text.remoteLoginSignIn),
      ),
    ],
  );
}
