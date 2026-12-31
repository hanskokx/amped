import "dart:async";
import "dart:math";

import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_media_source/amped_media_source.dart" show SourceLocation;
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_wasabi/amped_wasabi.dart" show WasabiComponentOptions;
import "package:flutter/foundation.dart" show ValueListenable;
import "package:flutter/services.dart";
import "package:flutter/widgets.dart";
import "package:material_ui/material_ui.dart" show Icons;
import "package:window_dock/window_dock.dart";

import "../classes/bookmark_rows.dart";
import "../classes/library_view_controller.dart";
import "../classes/library_view_settings.dart";
import "../classes/refresh_scope.dart";
import "../generated/library_browser_localizations.dart";
import "../menus/library_menu.dart";
import "../widgets/cover_grid.dart";
import "../widgets/empty_note.dart";
import "../widgets/empty_space_menu.dart";
import "../widgets/failed_source.dart";
import "../widgets/select_area.dart";
import "library_view_bookmarks.dart";
import "library_view_browser.dart";
import "library_view_chrome.dart";
import "library_view_columns.dart";
import "library_view_compact.dart";
import "library_view_controls.dart";
import "library_view_layouts.dart";
import "library_view_music_body.dart";
import "library_view_panels.dart";
import "library_view_picks.dart";
import "library_view_playlist_body.dart";
import "library_view_podcast_body.dart";
import "library_view_podcast_search.dart";
import "library_view_stations.dart";
import "library_view_toolbar.dart";
import "library_view_touch.dart";
import "library_view_tracks.dart";
import "library_view_view_settings.dart";

export "library_view_columns.dart"
    show
        LibraryColumn,
        MusicLayout,
        PanelKeys,
        PanelLook,
        VideoFilter,
        VideoSort;
export "library_view_tracks.dart" show ScanningText, libraryColumnLabel;

part "library_view_covers.dart";
part "library_view_host.dart";
part "library_view_keys.dart";
part "library_view_selection.dart";
part "library_view_sorting.dart";

ImageProvider networkImage(String url) => NetworkImage(url);

/// What the Media Library window shows: a search box, the artists and
/// albums on the left, the matching tracks on the right. Double-clicking a
/// track plays it; the buttons play or enqueue the selected track (or all
/// that are listed, when none is selected).
class LibraryView extends StatefulWidget {
  /// A search to put in the library's search box, from outside it (a
  /// notification's link to its artist): the view takes it and clears it.
  static final ValueNotifier<String?> searchRequest = ValueNotifier(null);

  /// The id of a source to show, from outside the library: the view takes it
  /// and clears it. [bookmarkSourcePrefix] alone is the Bookmarks row of the
  /// section on show, or of the first section that has one.
  static final ValueNotifier<String?> sourceRequest = ValueNotifier(null);

  const LibraryView({
    required this.library,
    required this.colors,
    required this.localizations,
    required this.onPlay,
    required this.onEnqueue,
    required this.onContextMenu,
    this.onPanelMenu,
    this.onPanelArtwork,
    this.buttonBuilder,
    this.searchController,
    this.sections,
    this.onCopyPlaylist,
    this.skin,
    this.playlists,
    this.playStats,
    this.bookmarks,
    this.onOpenBookmarks,
    this.onBookmarkMenu,
    this.onBookmarkFolderMenu,
    this.onNewBookmarkFolder,
    this.ratings,
    this.onSavePlaylist,
    this.onNewPlaylist,
    this.onDropOnNewPlaylist,
    this.onDropOnServerPlaylist,
    this.onCreatePlaylist,
    this.onRenamePlaylist,
    this.controller,
    this.onRemoveFromPlaylist,
    this.onAddToPlaylist,
    this.canSavePlaylist = true,
    this.onAddPathsToPlaylist,
    this.onMoveInPlaylist,
    this.onDropOnPlaylist,
    this.onImportPlaylists,
    this.onPlaylistMenu,
    this.onPlaylistRowMenu,
    this.settings = const LibraryViewSettings(),
    this.onSettingsChanged,
    this.coverProvider = networkImage,
    this.coverLoader,
    this.onOpenArtwork,
    this.onPlayAt,
    this.touch = false,
    this.sourcesOnTop = false,
    this.onShowChoices,
    this.onShowHeadedChoices,
    this.onRefresh,
    this.onCheckEpisodes,
    this.canRefresh,
    this.onFixSource,
    this.onRetrySource,
    this.onPlaylistTrackMenu,
    super.key,
    this.onAddMedia = _addNothing,
    this.onSourceMenu,
    this.onSectionMenu,
    this.searchTrailing,
    this.trackWork,
    this.podcasts,
  });

  /// How podcasts are found and added from the search box and the button
  /// beside it; none where the view can't add any.
  final PodcastDiscovery? podcasts;

  /// The text of the search box, kept by whoever builds the view (which may be
  /// built anew, as a window changes size) so that the search is not lost;
  /// the view has its own without one.
  final TextEditingController? searchController;

  /// Whether the library is used by touch: rows and buttons are bigger,
  /// lists are swiped, a long press opens the menu a right-click does, and a
  /// button makes taps select several.
  final bool touch;

  /// Whether the sources are in a line above the library, in place of the
  /// tree beside it (by touch, on a narrow screen).
  final bool sourcesOnTop;

  /// By touch: shows choices to pick from, such as what to sort by.
  final void Function(List<NativeMenuItem> choices)? onShowChoices;

  /// By touch: shows the menu of something with a picture, under a [header]
  /// that says what it is of. Without it, [onShowChoices] shows the menu bare.
  final void Function(Widget header, List<NativeMenuItem> choices)?
  onShowHeadedChoices;

  /// Reads the source with this id anew: offered in the menu of the empty
  /// space, and by touch when the list is pulled down.
  final Future<void> Function(String sourceId)? onRefresh;

  /// Refreshes the source in a podcast view, in place of [onRefresh]: its
  /// server is asked for new episodes first. [paths] are the episodes of the
  /// podcasts to check, or empty for all of them.
  final Future<void> Function(String sourceId, List<String> paths)?
  onCheckEpisodes;

  /// Whether the source with this id can be read anew by [onRefresh]; null
  /// for every source. A view of sources that can't has no Refresh in the
  /// menu of its empty space.
  final bool Function(String sourceId)? canRefresh;

  /// Opens the settings of the source with this id, offered when it failed
  /// to load: where its login is signed in again or its address corrected.
  final void Function(String sourceId)? onFixSource;

  /// Tries the source with this id, which could not be read, again: offered
  /// while it is unavailable. Done once it is known what came of it.
  final Future<void> Function(String sourceId)? onRetrySource;

  /// By touch: the menu of tracks of the saved playlist with this id, the
  /// entries at [indices] (a mouse has Delete and Alt+arrows for these).
  final void Function(int id, List<int> indices, List<String> paths)?
  onPlaylistTrackMenu;

  /// Opens a picture (the cover of the details) in a window of its own, with
  /// the title it has there.
  final void Function(String title, ImageProvider image)? onOpenArtwork;

  /// Plays the track at a path from a time (a time in a description that
  /// was clicked).
  final void Function(String path, Duration at)? onPlayAt;

  /// Reads the picture of the track at a path (embedded, beside it or from
  /// its source), for the cover of music; null for none.
  final Future<Uint8List?> Function(String path)? coverLoader;

  /// Loads the picture at a URL, for the cover of a podcast or episode.
  final ImageProvider Function(String url) coverProvider;

  /// What was remembered of how the library was left; it starts that way.
  final LibraryViewSettings settings;

  /// Told whenever the source, the picks, the sorting, the column order or
  /// the folded sections change, to be kept.
  final ValueChanged<LibraryViewSettings>? onSettingsChanged;

  /// The playlists kept in the library, listed in the tree's "Playlists"
  /// section; null for no such section.
  final SavedPlaylists? playlists;

  /// How often things were played, listed in the tree's "Statistics"
  /// section; null for no such section.
  final PlayStats? playStats;

  /// What the user keeps to get back to, listed in a Bookmarks row of the
  /// section of each kind that has any; null for no such rows.
  final Bookmarks? bookmarks;

  /// Plays the bookmarks with these ids, or with `play` false adds their items
  /// to the playlist.
  final void Function(List<int> ids, {required bool play})? onOpenBookmarks;

  /// Shows the context menu of the bookmarks with these ids.
  final void Function(List<int> ids)? onBookmarkMenu;

  /// Shows the context menu of the bookmark folder with this id.
  final void Function(int folderId)? onBookmarkFolderMenu;

  /// Asks for a new folder of bookmarks of this kind.
  final void Function(BookmarkKind kind)? onNewBookmarkFolder;

  /// The user's star ratings; without them the Rating column shows what
  /// the servers said.
  final Ratings? ratings;

  /// Saves the player's playlist as a saved playlist.
  final VoidCallback? onSavePlaylist;

  /// Asks for a name and creates an empty saved playlist.
  final VoidCallback? onNewPlaylist;

  /// Makes a saved playlist of the files dragged from a track list onto the
  /// New playlist row.
  final ValueChanged<List<String>>? onDropOnNewPlaylist;

  /// By touch: creates an empty saved playlist named so. When given, a new
  /// playlist is named in the list itself, with no dialog; [onNewPlaylist]
  /// is for where there is no such list.
  final Future<void> Function(String name)? onCreatePlaylist;

  /// By touch: renames the saved playlist with this id. When given, the
  /// [controller] renames it in the list itself, with no dialog.
  final Future<void> Function(int id, String name)? onRenamePlaylist;

  /// Lets the owner ask the view for things, such as renaming a playlist.
  final LibraryViewController? controller;

  /// Removes the entries at these indices from the saved playlist with this
  /// id (Delete, in its track list).
  final void Function(int id, List<int> indices)? onRemoveFromPlaylist;

  /// Called with a saved playlist's id to add the player's playlist to it.
  final ValueChanged<int>? onAddToPlaylist;

  /// Whether the player's playlist has tracks to save; the button that
  /// saves it is dimmed when not.
  final bool canSavePlaylist;

  /// Called with a saved playlist's id and the paths of the tracks picked to
  /// add to it.
  final void Function(int id, List<String> paths)? onAddPathsToPlaylist;

  /// Moves the entries at these indices of the saved playlist with this id
  /// so that they land before the entry at the last index (the end for the
  /// playlist's length): reordering, by Alt+Up/Down or by dragging.
  final void Function(int id, List<int> indices, int to)? onMoveInPlaylist;

  /// Adds the files dragged from a track list to the saved playlist with
  /// this id.
  final void Function(int id, List<String> paths)? onDropOnPlaylist;

  /// Adds the files dragged from a track list to the playlist a server
  /// keeps, by the source's id and the server's for the playlist.
  final void Function(String sourceId, String playlistId, List<String> paths)?
  onDropOnServerPlaylist;

  /// Asks for playlist files to import.
  final VoidCallback? onImportPlaylists;

  /// Shows the context menu of the saved playlist with this id.
  final void Function(int id, [PanelArtwork? artwork])? onPlaylistMenu;

  /// The menu of the tracks at [paths] in the saved playlist [id], on a right
  /// click; without it a row has the playlist's own menu.
  final void Function(int id, List<String> paths, [PanelArtwork? artwork])?
  onPlaylistRowMenu;

  /// The local library: what the "Local" source browses.
  final MediaLibrary library;

  /// The tree of sources on the left, or null for just the local library.
  /// Other source types (URLs and, later, Navidrome, Plex, ...) add sections
  /// here; a source without a library of its own can't be browsed yet.
  final List<LibrarySourceSection>? sections;

  /// Keeps the tracks of a server's playlist as a saved playlist, offering
  /// [name] for it.
  final void Function(String name, List<TrackTags> tracks)? onCopyPlaylist;

  /// The colours of the lists, from the skin's playlist editor.
  final PlEditConfig colors;

  /// The classic skin whose scrollbar the lists use; without one they get a
  /// scrollbar in [colors].
  final ClassicSkinData? skin;
  final AppLocalizations localizations;

  /// Replaces the playlist with the files and plays them.
  final void Function(List<String> paths) onPlay;

  /// Adds the files to the playlist.
  final void Function(List<String> paths) onEnqueue;

  /// Asks for folders to add to the library, from the desktop's button for
  /// that; by touch there is none.
  final VoidCallback onAddMedia;

  static void _addNothing() {}

  /// Shows the menu of a server's source, or of one that
  /// [LibrarySource.hasMenu] (a long press on it in the list of sources);
  /// without it such a source has none.
  final ValueChanged<LibrarySource>? onSourceMenu;

  /// Opens the menu of a section's heading (a right click on it).
  final ValueChanged<LibrarySourceKind>? onSectionMenu;

  /// A control to show to the right of the search field, for the source that
  /// is picked in the tree (null with none); null for none. Features the
  /// library does not know of put theirs here, such as the button that rips
  /// a disc.
  final Widget? Function(BuildContext context, LibrarySource? source)?
  searchTrailing;

  /// What is being done to tracks by path (a disc being ripped), which their
  /// rows show as a bar and a label; null for none.
  final ValueListenable<Map<String, SourceWork>>? trackWork;

  /// Shows the context menu of the selected tracks (the one that was
  /// right-clicked, unless it is part of a larger selection), at the pointer.
  final void Function(List<String> paths) onContextMenu;

  /// Shows the context menu of tracks picked in a panel that can hide its
  /// artwork; [onContextMenu] is shown where this is null.
  final void Function(List<String> paths, PanelArtwork artwork)? onPanelMenu;

  /// Shows or hides the artwork of a panel, chosen from the menu of its empty
  /// space; null for no such choice.
  final void Function(String panel, bool shown)? onPanelArtwork;

  /// Draws the library's push buttons (Add media, Enqueue, Play), for a
  /// skin that has buttons of its own; null for the plain strip buttons.
  final Widget Function(String label, bool enabled, VoidCallback onPressed)?
  buttonBuilder;

  @override
  State<LibraryView> createState() => LibraryViewState();
}

class LibraryViewState extends State<LibraryView> {
  late final TextEditingController _query =
      widget.searchController ?? TextEditingController();
  final FocusNode _queryFocus = FocusNode();

  /// The panels there are, and the one the arrow keys act on.
  late final Panels _panels = Panels(
    changed: (change) => setState(change),
  );

  /// The window, as the layouts of the panes see it.
  late final LayoutHost _host = StateHost(this);

  /// How the view is sorted, laid out and filtered, and the widths the user
  /// dragged things to.
  late final ViewSettings _viewSettings = ViewSettings(
    changed: (change) => setState(change),
    remember: _remember,
  );

  /// What is picked in the panels.
  late final Picks _picks = Picks(
    changed: (change) => setState(change),
    remember: _remember,
  );

  /// The source picked in the tree, and the sections folded away.
  String _sourceId = localSourceId;
  final Set<String> _collapsed = {};
  List<String> _tabOrder = const [];

  /// The source tree's width, dragged with the divider.
  double _treeWidth = _defaultTreeWidth;

  static const double _minTreeWidth = 80;

  /// How wide the sources are before they are resized.
  static const double _defaultTreeWidth = 170;

  /// By touch: the source that was left open and isn't there yet (its
  /// server or the phone's music is still being read), with what was picked
  /// in it, to go back to when it appears.
  ({String id, Set<String> artists, Set<String> albums})? _awaited;

  /// By touch: whether the source shown was landed on only because there was
  /// no library to land on, such as the radio; the first library that appears
  /// takes its place, unless the user picks a source before.
  bool _standIn = false;

  /// Keeps what is shown when the sources move from beside it to above it.
  final GlobalKey _contentKey = GlobalKey();

  /// By touch: whether there is little height.
  bool _short = false;

  double get _rowHeight => !widget.touch
      ? SkinList.rowHeight
      : _short
      ? shortRowHeight
      : touchRowHeight;

  Map<LibraryColumn, double> get _widths => widget.touch
      ? {LibraryColumn.rating: touchRatingWidth, ..._viewSettings.columnWidths}
      : _viewSettings.columnWidths;

  /// The track the arrow keys moved to last, and the paths of the tracks
  /// listed, in order, which they move through.
  List<String> _navPaths = const [];

  /// The episode whose Details are to open, until they have.
  String? _detailsRequest;

  /// The tables of tracks, which the arrow keys scroll to keep the track they
  /// reach in view, and the list of a saved playlist.
  final GlobalKey<TrackTableState> _musicTable = GlobalKey();
  final GlobalKey<TrackTableState> _podcastTable = GlobalKey();

  /// Scrolls the list of bookmarks.
  final ScrollController _bookmarkScroll = ScrollController();

  /// Scrolls the track list of the compact layout.
  final ScrollController _compactScroll = ScrollController();

  /// A phone's artists and albums are a page beside the tracks, which it opens
  /// on.
  /// Narrower than this, panes are stacked, not side by side.
  static const double stackBelow = 600;

  final Pager _browsePage = Pager();
  final GlobalKey _browsePages = GlobalKey();

  /// Back to the tracks once something is picked in the paged artists.
  void _showTracks() => _browsePage.show(1);

  /// Narrower than this, the library shows only a track list, a search field
  /// and a menu: the rest has no room.
  static const double _compactBelow = 300;

  /// The least width of either pane: how wide the artists pane starts.
  static const double minPaneWidth = 120;

  /// Set for [_cancelWindow] after the first Escape of a scan.
  Timer? _cancelPrompt;

  /// How long "Press Esc again" waits for the second press.
  static const _cancelWindow = Duration(seconds: 3);

  @override
  void initState() {
    super.initState();
    widget.controller?.attach(_renamePlaylist, _openDetails);
    final saved = widget.settings;
    _sourceId = saved.sourceId;
    _picks.artists = {...saved.artists};
    _picks.albums = {...saved.albums};
    _viewSettings.sortColumn = saved.sortColumn;
    _viewSettings.sortAscending = saved.sortAscending;
    _viewSettings.columns = saved.columns;
    _viewSettings.musicColumns = saved.musicColumns;
    _viewSettings.movieColumns = saved.movieColumns;
    _viewSettings.showColumns = saved.showColumns;
    _viewSettings.musicLayout = saved.musicLayout;
    // The panels of the split layout are no use on a phone: the parts are
    // listed, with the books' covers.
    _viewSettings.bookLayout =
        widget.sourcesOnTop && saved.bookLayout == MusicLayout.split
        ? MusicLayout.tracks
        : saved.bookLayout;
    _viewSettings.movieLayout = saved.movieLayout;
    _viewSettings.videoSort = saved.videoSort;
    _treeWidth = saved.treeWidth > 0
        ? max(_minTreeWidth, saved.treeWidth)
        : _defaultTreeWidth;
    _viewSettings.browserWidth = max(minPaneWidth, saved.browserWidth);
    _viewSettings.hideWatched = saved.hideWatched;
    _viewSettings.hideListened = saved.hideListened;
    _viewSettings.videoThumbnails = saved.videoThumbnails;
    _viewSettings.coverSizes = {...saved.coverSizes};
    _viewSettings.videoFilter = saved.videoFilter;
    _viewSettings.podcastLayout = saved.podcastLayout;
    _viewSettings.stationLayout = saved.stationLayout;
    _viewSettings.bookColumns = saved.bookColumns;
    _viewSettings.bookSortColumn = saved.bookSortColumn;
    _viewSettings.bookSortAscending = saved.bookSortAscending;
    _viewSettings.panelSorts = {
      for (final entry in saved.panelSorts.entries)
        entry.key: PanelSort(entry.value.$1, ascending: entry.value.$2),
    };
    _viewSettings.splitShares = {...saved.splitShares};
    _viewSettings.splitFraction = saved.splitFraction;
    _viewSettings.musicSortColumn = saved.musicSortColumn;
    _viewSettings.musicSortAscending = saved.musicSortAscending;
    _viewSettings.columnWidths = {...saved.columnWidths};
    _viewSettings.hiddenColumns = {...saved.hiddenColumns};
    _viewSettings.coverCollapsed = saved.coverCollapsed;
    _viewSettings.detailsExtra = saved.detailsExtra;
    _collapsed.addAll(saved.collapsed);
    _tabOrder = saved.tabOrder;
    if (_requestedSource() case final id? when id != _sourceId) {
      _sourceId = id;
      _picks.artists = {};
      _picks.albums = {};
      // Not during the build: remembering notifies listeners.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _remember();
      });
    }
    LibraryView.sourceRequest.addListener(_takeSourceRequest);
    _artistCheck?.addListener(_artistsRegrouped);
    _query.addListener(_changed);
    LibraryView.searchRequest.addListener(_takeSearchRequest);
    _takeSearchRequest();
    // A remote source that was left open loads its tracks again.
    if (_sourceId != localSourceId) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _source?.onOpen?.call();
      });
    }
  }

  @override
  void didUpdateWidget(LibraryView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(widget.controller, oldWidget.controller)) {
      oldWidget.controller?.attach(null);
      widget.controller?.attach(_renamePlaylist, _openDetails);
    }
    final saved = widget.settings;
    if (identical(saved, oldWidget.settings)) return;
    // Preferences changed how things are sorted and filtered.
    final changed =
        _viewSettings.sortColumn != saved.sortColumn ||
        _viewSettings.sortAscending != saved.sortAscending ||
        _viewSettings.musicSortColumn != saved.musicSortColumn ||
        _viewSettings.musicSortAscending != saved.musicSortAscending ||
        _viewSettings.bookSortColumn != saved.bookSortColumn ||
        _viewSettings.bookSortAscending != saved.bookSortAscending ||
        _viewSettings.videoSort != saved.videoSort ||
        _viewSettings.videoFilter != saved.videoFilter ||
        _viewSettings.hideWatched != saved.hideWatched ||
        _viewSettings.hideListened != saved.hideListened ||
        _viewSettings.videoThumbnails != saved.videoThumbnails ||
        oldWidget.settings.parseCollaborators != saved.parseCollaborators ||
        oldWidget.settings.splitAmpersands != saved.splitAmpersands ||
        oldWidget.settings.hideGuestArtists != saved.hideGuestArtists ||
        oldWidget.settings.verifyArtists != saved.verifyArtists;
    if (!changed) return;
    setState(() {
      _viewSettings.sortColumn = saved.sortColumn;
      _viewSettings.sortAscending = saved.sortAscending;
      _viewSettings.musicSortColumn = saved.musicSortColumn;
      _viewSettings.musicSortAscending = saved.musicSortAscending;
      _viewSettings.bookSortColumn = saved.bookSortColumn;
      _viewSettings.bookSortAscending = saved.bookSortAscending;
      _viewSettings.videoSort = saved.videoSort;
      _viewSettings.videoFilter = saved.videoFilter;
      _viewSettings.hideWatched = saved.hideWatched;
      _viewSettings.hideListened = saved.hideListened;
      _viewSettings.videoThumbnails = saved.videoThumbnails;
    });
  }

  /// Hands what is worth remembering to the app.
  void _remember() => widget.onSettingsChanged?.call(
    LibraryViewSettings(
      sourceId: _sourceId,
      artists: {..._picks.artists},
      albums: {..._picks.albums},
      sortColumn: _viewSettings.sortColumn,
      sortAscending: _viewSettings.sortAscending,
      columns: _viewSettings.columns,
      musicColumns: _viewSettings.musicColumns,
      movieColumns: _viewSettings.movieColumns,
      showColumns: _viewSettings.showColumns,
      musicLayout: _viewSettings.musicLayout,
      bookLayout: _viewSettings.bookLayout,
      movieLayout: _viewSettings.movieLayout,
      videoSort: _viewSettings.videoSort,
      treeWidth: _treeWidth,
      browserWidth: _viewSettings.browserWidth,
      hideWatched: _viewSettings.hideWatched,
      hideListened: _viewSettings.hideListened,
      videoThumbnails: _viewSettings.videoThumbnails,
      coverSizes: _viewSettings.coverSizes,
      videoFilter: _viewSettings.videoFilter,
      podcastLayout: _viewSettings.podcastLayout,
      stationLayout: _viewSettings.stationLayout,
      bookColumns: _viewSettings.bookColumns,
      bookSortColumn: _viewSettings.bookSortColumn,
      bookSortAscending: _viewSettings.bookSortAscending,
      panelSorts: {
        for (final entry in _viewSettings.panelSorts.entries)
          entry.key: (entry.value.column, entry.value.ascending),
      },
      splitShares: {..._viewSettings.splitShares},
      splitFraction: _viewSettings.splitFraction,
      musicSortColumn: _viewSettings.musicSortColumn,
      musicSortAscending: _viewSettings.musicSortAscending,
      columnWidths: {..._viewSettings.columnWidths},
      collapsed: {..._collapsed},
      tabOrder: _tabOrder,
      coverCollapsed: _viewSettings.coverCollapsed,
      detailsExtra: _viewSettings.detailsExtra,
      hiddenColumns: {..._viewSettings.hiddenColumns},
      parseCollaborators: widget.settings.parseCollaborators,
      splitAmpersands: widget.settings.splitAmpersands,
      hideGuestArtists: widget.settings.hideGuestArtists,
      verifyArtists: widget.settings.verifyArtists,
      albumArtwork: widget.settings.albumArtwork,
      bookArtwork: widget.settings.bookArtwork,
      podcastArtwork: widget.settings.podcastArtwork,
      panelLooks: widget.settings.panelLooks,
      hiddenArtwork: widget.settings.hiddenArtwork,
    ),
  );

  void _takeSearchRequest() {
    final request = LibraryView.searchRequest.value;
    if (request == null) return;
    LibraryView.searchRequest.value = null;
    _query.text = request;
  }

  void _takeSourceRequest() {
    final id = _requestedSource();
    if (id == null) return;
    // Drawn again though the source may be the one shown: its section may
    // have been folded away.
    setState(() {});
    _pickSource(id);
  }

  /// Takes what was asked for with [LibraryView.sourceRequest], unfolding its
  /// section; null for nothing, or a source there isn't.
  String? _requestedSource() {
    final request = LibraryView.sourceRequest.value;
    if (request == null) return null;
    LibraryView.sourceRequest.value = null;
    final sections = _sections;
    final id = request == bookmarkSourcePrefix
        ? bookmarkRowNear(sections, _sourceId)
        : request;
    for (final section in sections) {
      if (section.sources.any((source) => source.id == id)) {
        _collapsed.remove(section.id);
        return id;
      }
    }
    return null;
  }

  @override
  void dispose() {
    widget.controller?.attach(null);
    LibraryView.searchRequest.removeListener(_takeSearchRequest);
    LibraryView.sourceRequest.removeListener(_takeSourceRequest);
    _artistCheck?.removeListener(_artistsRegrouped);
    _cancelPrompt?.cancel();
    _query.removeListener(_changed);
    // One that was given outlives the view: the owner keeps the search.
    if (widget.searchController == null) _query.dispose();
    _queryFocus.dispose();
    _bookmarkScroll.dispose();
    _compactScroll.dispose();
    for (final controller in _panels.scrolls.values) {
      controller.dispose();
    }
    super.dispose();
  }

  void _changed() => setState(() {});

  /// The saved playlists as a list of their own, where the library has its
  /// sources above it and the playlists are what is open (one picked, or
  /// none yet): picking one turns to its tracks. Otherwise null.
  LibrarySourceSection? _playlistsSection(bool picked) {
    if (!widget.sourcesOnTop) return null;
    if (!picked && _emptySection != playlistsSectionId) return null;
    return _sections.where((s) => s.id == playlistsSectionId).firstOrNull;
  }

  /// [name], or with the first number after it that none of [taken] has.
  static String _unusedName(String name, Set<String> taken) {
    if (!taken.contains(name)) return name;
    var n = 2;
    while (taken.contains("$name $n")) {
      n++;
    }
    return "$name $n";
  }

  /// The kind of server the track at [location] is of, if it is of one.
  RemoteSourceType? _sourceTypeOf(String location) {
    final id = SourceLocation.parse(location)?.sourceId;
    if (id == null) return null;
    for (final section in _sections) {
      for (final source in section.sources) {
        if (source.id == id) return source.type;
      }
    }
    return null;
  }

  /// Runs [change] and draws again, for the parts that extend this state.
  void _update(VoidCallback change) => setState(change);

  /// The Media Library's own strings, looked up from the app's
  /// localizations: for the parts that run outside of build, where there is
  /// no context to look them up with.
  LibraryBrowserLocalizations get _featureStrings =>
      lookupLibraryBrowserLocalizations(
        Locale(widget.localizations.localeName.split("_").first),
      );

  List<LibrarySourceSection> get _sections {
    final saved = widget.playlists;
    final l10n = _featureStrings;
    final given =
        widget.sections ??
        librarySections(
          widget.library,
          localLabel: widget.localizations.mlSourceLocal,
        );
    // The servers' playlists are listed with the saved ones.
    final served = [
      if (saved != null)
        for (final section in given)
          if (section.id == playlistsSectionId) ...section.sources,
    ];
    final sections = [
      for (final section in given)
        if (saved == null || section.id != playlistsSectionId) section,
    ];
    return [
      ...switch (widget.bookmarks) {
        final bookmarks? => withBookmarkRows(
          sections,
          bookmarks,
          label: widget.localizations.bookmarks,
          // Phones and tablets play no videos.
          videos: !widget.touch,
        ),
        null => sections,
      },
      if (saved != null)
        LibrarySourceSection(
          id: playlistsSectionId,
          kind: LibrarySourceKind.playlists,
          sources: [
            for (final playlist in saved.playlists)
              LibrarySource(
                id: "$playlistSourcePrefix${playlist.id}",
                label: playlist.name,
                playlistId: playlist.id,
              ),
            ...served,
          ],
          actions: [
            if (widget.onNewPlaylist case final create?)
              LibrarySectionAction(
                _featureStrings.mlNewPlaylistRow,
                widget.touch && widget.onCreatePlaylist != null
                    ? () => setState(() => _namingPlaylist = true)
                    : create,
                icon: Icons.add,
                shortLabel: l10n.mlNewPlaylistShort,
                onDrop: widget.onDropOnNewPlaylist,
              ),
            if (widget.onSavePlaylist case final save?)
              LibrarySectionAction(
                l10n.mlSavePlaylistRow,
                save,
                icon: Icons.save,
                enabled: widget.canSavePlaylist,
                shortLabel: l10n.mlSavePlaylistShort,
              ),
            if (widget.onImportPlaylists case final import?)
              LibrarySectionAction(
                l10n.mlImportPlaylistRow,
                import,
                icon: Icons.file_open,
                shortLabel: l10n.mlImportPlaylistShort,
              ),
          ],
        ),
      if (widget.playStats != null)
        LibrarySourceSection(
          id: statisticsSectionId,
          kind: LibrarySourceKind.statistics,
          sources: [
            for (final (list, label) in [
              (PlayList.mostPlayed, l10n.mlStatsMostPlayed),
              (PlayList.recentlyPlayed, l10n.mlStatsRecentlyPlayed),
              // Phones and tablets play no videos.
              if (!widget.touch)
                (PlayList.videos, l10n.mlStatsMostPlayedVideos),
              (PlayList.podcasts, l10n.mlStatsMostPlayedPodcasts),
            ])
              LibrarySource(
                id: "$statisticsSourcePrefix${list.name}",
                label: label,
                playList: list,
              ),
          ],
        ),
    ];
  }

  /// The rows of the play statistics list [list].
  List<PlayRow> _statRows(PlayList list) {
    final stats = widget.playStats;
    if (stats == null) return const [];
    return switch (list) {
      PlayList.mostPlayed => stats.mostPlayed(PlayKind.music),
      PlayList.recentlyPlayed => stats.recentlyPlayed(PlayKind.music),
      PlayList.videos => stats.mostPlayed(PlayKind.video),
      PlayList.podcasts => stats.mostPlayed(PlayKind.podcast),
    };
  }

  LibrarySource? get _source {
    for (final section in _sections) {
      for (final source in section.sources) {
        if (source.id == _sourceId) return source;
      }
    }
    return null;
  }

  final ArtistCheck? _artistCheck = ArtistCheck.shared;

  /// What the artist check was last told of, and how it then split names.
  (List<TrackTags>?, bool, bool)? _checkedFor;
  int _regrouped = 0;

  /// Tells the artist check what is shown, when that changed. Not during the
  /// build: the check notifies.
  void _syncArtistCheck() {
    final check = _artistCheck;
    if (check == null || !mounted) return;
    final on =
        widget.settings.parseCollaborators && widget.settings.verifyArtists;
    check.enabled = on;
    final tracks = _parseCollaborators ? _source?.library?.tracks : null;
    final shown = (tracks, on, _splitAmpersands);
    if (shown == _checkedFor) return;
    _checkedFor = shown;
    if (!on || tracks == null) return;
    unawaited(
      check.check([
        for (final track in tracks) ?track.artist,
      ], splitAmpersands: _splitAmpersands),
    );
  }

  /// Whether the answers that say how names split are still being read, so
  /// that what is picked can't yet be told from what is gone.
  bool get _namesUnsettled =>
      widget.settings.parseCollaborators &&
      widget.settings.verifyArtists &&
      !(_artistCheck?.loaded ?? true);

  /// Redraws when names split differently, letting go of picked artists that
  /// are no longer listed.
  void _artistsRegrouped() {
    final check = _artistCheck;
    if (check == null || check.revision == _regrouped) return;
    _regrouped = check.revision;
    final library = _source?.library;
    var dropped = false;
    if (_parseCollaborators &&
        !_namesUnsettled &&
        library != null &&
        !library.isEmpty) {
      final listed = {
        for (final name in library.artistsFor(
          parseCollaborators: true,
          splitAmpersands: _splitAmpersands,
        ))
          name.toLowerCase(),
      };
      final before = _picks.artists.length;
      _picks.artists = {
        for (final name in _picks.artists)
          if (listed.contains(name.toLowerCase())) name,
      };
      dropped = _picks.artists.length != before;
    }
    setState(() {});
    if (dropped) _remember();
  }

  bool get _parseCollaborators =>
      widget.settings.parseCollaborators &&
      !(_source?.movies ?? false) &&
      !(_source?.shows ?? false) &&
      !(_source?.podcast ?? false) &&
      !(_source?.audiobooks ?? false);

  bool get _splitAmpersands =>
      _parseCollaborators && widget.settings.splitAmpersands;

  bool get _hideGuestArtists =>
      _parseCollaborators && widget.settings.hideGuestArtists;

  /// On a phone: the section opened though it has no source (so no tab has
  /// the library of the one before).
  String? _emptySection;

  /// By touch: whether a new playlist is being named, in a row of the list.
  bool _namingPlaylist = false;

  /// By touch: the saved playlist whose row asks for a new name, or null.
  int? _renamingPlaylist;

  void _renamePlaylist(int id) {
    if (widget.onRenamePlaylist == null) return;
    // The list is a page of its own beside the tracks of the one picked.
    _browsePage.show(0);
    setState(() {
      _namingPlaylist = false;
      _renamingPlaylist = id;
    });
  }

  void _pickSource(String id) {
    _awaited = null;
    _standIn = false;
    if (_namingPlaylist || _renamingPlaylist != null) {
      setState(() {
        _namingPlaylist = false;
        _renamingPlaylist = null;
      });
    }
    if (_emptySection != null) setState(() => _emptySection = null);
    if (id == _sourceId) return;
    setState(() {
      _picks.selecting = false;
      _sourceId = id;
      _picks.artists = {};
      _picks.albums = {};
      _picks.categories = {};
      _picks.lists = {};
      _picks.series = {};
      _picks.selected = {};
      _picks.artistAnchor = _picks.albumAnchor = _picks.trackAnchor = null;
      _query.clear();
    });
    _remember();
    // After the state change: opening may load tracks, which notifies the
    // listeners.
    _source?.onOpen?.call();
  }

  /// Whether [source] is a library of its own, to land on: not a row of
  /// bookmarks, a playlist, a statistics list or a page such as the radio's,
  /// nor "All", which is there to be picked.
  static bool _isLibrary(LibrarySource source) =>
      source.bookmarks == null &&
      source.playlistId == null &&
      source.serverPlaylist == null &&
      source.playList == null &&
      source.page == null &&
      !source.id.startsWith("all:");

  /// Makes the source shown one that there is: a deleted playlist falls back
  /// to the local library, or, by touch, where there may be none (a phone),
  /// to the first library, else the first source that is no row of bookmarks.
  void _resolveSource() {
    if (_awaited case final awaited?) {
      if (_sections.any((s) => s.sources.any((x) => x.id == awaited.id))) {
        _awaited = null;
        _standIn = false;
        _sourceId = awaited.id;
        _picks.artists = awaited.artists;
        _picks.albums = awaited.albums;
        _picks.selected = {};
        _openSoon();
      } else if (!_mayAppear(awaited.id)) {
        _awaited = null;
      }
    }
    final all = [for (final section in _sections) ...section.sources];
    final library = all.where(_isLibrary).firstOrNull;
    final shown = _source != null;
    if (shown && !(_standIn && library != null)) return;
    if (_picks.selecting) {
      _picks.selecting = false;
      // The buttons read it above what is being built now.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() {});
      });
    }
    if (!widget.touch) {
      if (_mayAppear(_sourceId)) {
        _awaited ??= (id: _sourceId, artists: const {}, albums: const {});
      }
      _sourceId = localSourceId;
      return;
    }
    final fallback =
        all.any((source) => source.id == localSourceId) || all.isEmpty
        ? localSourceId
        : (library ??
                  all.where((s) => s.bookmarks == null).firstOrNull ??
                  all.first)
              .id;
    _standIn = library == null;
    if (fallback == _sourceId) return;
    if (!shown && _mayAppear(_sourceId)) {
      _awaited ??= (
        id: _sourceId,
        artists: _picks.artists,
        albums: _picks.albums,
      );
    }
    _picks.artists = {};
    _picks.albums = {};
    _picks.selected = {};
    _sourceId = fallback;
    _openSoon();
  }

  /// Whether the source [id], which isn't there, is waited for: a row of
  /// bookmarks until they are read (one whose last bookmark was removed is
  /// gone), and by touch any other source.
  bool _mayAppear(String id) => id.startsWith(bookmarkSourcePrefix)
      ? !(widget.bookmarks?.loaded ?? true)
      : widget.touch;

  /// Loads the source shown after this frame: loading notifies listeners.
  void _openSoon() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted) _source?.onOpen?.call();
  });

  /// What a long press or right click on [source] in the list of sources
  /// does, or null when it has no menu.
  VoidCallback? _sourceMenu(LibrarySource source) {
    if (source.playlistId case final id?) {
      return () {
        _pickSource(source.id);
        widget.onPlaylistMenu?.call(id);
      };
    }
    final menu = widget.onSourceMenu;
    // A server's playlist has no menu of its server's.
    if (menu == null || source.serverPlaylist != null) return null;
    if (source.type == null && !source.hasMenu) return null;
    return () => menu(source);
  }

  String _emptyText(LibrarySource? source) {
    if (source?.emptyMessage case final message?) return message;
    if (widget.touch || source?.id != localSourceId) {
      return _featureStrings.mlSourceEmpty;
    }
    // A skin that hides the command bar has no Add media... button to name;
    // the File menu item is there in every skin.
    return (WasabiComponentOptions.maybeOf(context)?.noCommandBar ?? false)
        ? _featureStrings.mlEmptyNoCommandBar
        : _featureStrings.mlEmpty;
  }

  void _toggleSection(String id) => setState(() {
    if (!_collapsed.remove(id)) _collapsed.add(id);
    _remember();
  });

  /// Opens the context menu for the tracks of a row of a panel.
  void _panelMenu(String panel, String name, List<TrackTags> all) {
    final paths = _groupPaths(panel, name, all);
    final key = _panelKey(panel);
    if (paths.isNotEmpty) {
      _openMenu(paths, key == null ? null : _artworkOf(key));
    }
  }

  /// The `PanelKeys` key of the split panel [id]; null for one without
  /// artwork.
  String? _panelKey(String id) {
    final shows = _source?.shows ?? false;
    return switch (id) {
      "artists" => shows ? PanelKeys.shows : PanelKeys.musicArtists,
      "albums" => shows ? PanelKeys.seasons : PanelKeys.musicAlbums,
      "authors" => PanelKeys.bookAuthors,
      "series" => PanelKeys.bookSeries,
      "books" => PanelKeys.books,
      _ => null,
    };
  }

  /// What the panel [key] shows now; a [grid] is artwork whatever its look.
  PanelArtwork _artworkOf(String key, {bool grid = false}) => (
    panel: key,
    shown:
        !widget.settings.hiddenArtwork.contains(key) &&
        (grid ||
            switch (key) {
              PanelKeys.musicTracks => widget.settings.albumArtwork,
              PanelKeys.playlistTracks => true,
              PanelKeys.bookParts => widget.settings.bookArtwork,
              PanelKeys.podcastEpisodes => widget.settings.podcastArtwork,
              PanelKeys.books =>
                widget.settings.bookArtwork ||
                    widget.settings.lookOf(key) != PanelLook.list,
              PanelKeys.podcasts =>
                widget.settings.podcastArtwork ||
                    widget.settings.lookOf(key) != PanelLook.list,
              _ => widget.settings.lookOf(key) != PanelLook.list,
            }),
  );

  void _openMenu(List<String> paths, PanelArtwork? artwork) {
    final show = widget.onPanelMenu;
    if (artwork != null && show != null) {
      show(paths, artwork);
    } else {
      widget.onContextMenu(paths);
    }
  }

  /// Opens the menu of the empty space of the panel [key]: its artwork, and
  /// Refresh as on the rest of the view. Null where there is nothing to offer.
  VoidCallback? _spaceMenu(String key, {bool grid = false}) {
    final show = widget.onShowChoices;
    final change = widget.onPanelArtwork;
    if (show == null || change == null) return null;
    return () {
      final artwork = _artworkOf(key, grid: grid);
      final source = _source;
      final refresh = _emptySpaceItems(
        source,
        source?.library,
        source?.playlistId != null,
        wholeList: key == PanelKeys.podcasts,
      );
      show([
        NativeMenuItem(
          label: artwork.shown
              ? _featureStrings.mlMenuHideArtwork
              : _featureStrings.mlMenuShowArtwork,
          onSelected: () => change(key, !artwork.shown),
        ),
        if (refresh.isNotEmpty) ...[
          const NativeMenuItem.separator(),
          ...refresh,
        ],
      ]);
    };
  }

  void _setBookLayout(MusicLayout layout) => setState(() {
    if (_source?.audiobooks ?? false) {
      _viewSettings.bookLayout = layout;
    } else {
      _viewSettings.podcastLayout = layout;
    }
    _carryPicks(books: true);
    _remember();
  });

  /// How wide the covers of [kind] are: as set, else [fallback].
  double _coverSize(String kind, double fallback) =>
      (_viewSettings.coverSizes[kind] ?? fallback).clamp(
        CoverGrid.minTileWidth,
        CoverGrid.maxTileWidth,
      );

  void _setLayout(MusicLayout layout) => setState(() {
    if (_source?.movies ?? false) {
      _viewSettings.movieLayout = layout;
    } else {
      _viewSettings.musicLayout = layout;
    }
    _carryPicks(books: false);
    _remember();
  });

  bool _openDetails(String path) {
    final source = _source;
    if (source == null ||
        !source.podcast ||
        source.playlistId != null ||
        source.bookmarks != null ||
        !_navPaths.contains(path)) {
      return false;
    }
    setState(() {
      _picks.selected = {path};
      _picks.trackAnchor = path;
      _picks.cursor = path;
      _detailsRequest = path;
    });
    return true;
  }

  void _trackMenu(
    String path,
    List<String> paths, [
    void Function(List<String> picked)? show,
  ]) {
    // While selecting by touch, a long press on a track that isn't selected
    // selects everything from the last one tapped to it.
    if (_picks.selecting &&
        !_picks.selected.contains(path) &&
        paths.contains(_picks.trackAnchor)) {
      _picks.rangeNext = true;
      _picks.selectTrack(path, paths);
      _picks.rangeNext = false;
      return;
    }
    if (!_picks.selected.contains(path)) {
      setState(() {
        _picks.selected = {path};
        _picks.trackAnchor = path;
        _picks.cursor = path;
      });
    }
    (show ?? widget.onContextMenu)([
      for (final p in paths)
        if (_picks.selected.contains(p)) p,
    ]);
  }

  /// The menu of the empty space of what the view lists: Refresh, reading
  /// again what the view shows (see [refreshScope]). Empty when there is
  /// nothing to read again.
  List<NativeMenuItem> _emptySpaceItems(
    LibrarySource? source,
    MediaLibrary? browsed,
    bool playlist, {
    bool wholeList = false,
  }) {
    final refresh = widget.onRefresh;
    if (refresh == null || playlist || browsed == null) return const [];
    final scope = refreshScope(
      source: source,
      tracks: browsed.tracks,
      // The list of podcasts is about all of them, whichever is picked.
      pickedPodcasts: wholeList ? const {} : _picks.albums,
      canRefresh: widget.canRefresh,
    );
    if (scope.isEmpty) return const [];
    return [
      NativeMenuItem(
        label: _featureStrings.mlMenuRefresh,
        onSelected: () {
          for (final id in scope) {
            unawaited(_reread(source, id, wholeList: wholeList));
          }
        },
      ),
    ];
  }

  /// Reads the source [id] of the view of [source] anew, checking for new
  /// episodes first where it lists podcasts.
  Future<void> _reread(
    LibrarySource? source,
    String id, {
    bool wholeList = false,
  }) {
    final check = widget.onCheckEpisodes;
    if (check == null ||
        source == null ||
        !source.podcast ||
        source.audiobooks) {
      return widget.onRefresh?.call(id) ?? Future.value();
    }
    return check(id, [
      if (!wholeList)
        for (final track in source.library?.tracks ?? const <TrackTags>[])
          if (_picks.albums.contains(track.album)) track.path,
    ]);
  }

  /// How artist, album and title names are listed (see
  /// `Show articles at the end`).
  String Function(String name) get _nameDisplay => nameDisplay(
    sortArticlesOf(
      widget.localizations,
      ignore: widget.settings.ignoreArticles,
    ),
    atEnd: widget.settings.articlesAtEnd,
  );

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncArtistCheck());
    return Localizations.override(
      context: context,
      delegates: const [LibraryBrowserLocalizations.delegate],
      child: Builder(
        builder: (context) {
          final colors = widget.colors;
          final l10n = LibraryBrowserLocalizations.of(context);
          final style = TextStyle(
            color: colors.normal,
            fontSize: 11,
            fontFamily: colors.fontName.isEmpty ? "Arial" : colors.fontName,
            height: 1.2,
          );
          final inner = WithOverlay(
            child: BoxPickerScope(
              picker: _picks,
              child: Focus(
                autofocus: true,
                onKeyEvent: _onKey,
                child: ColoredBox(
                  color: colors.normalBg,
                  child: DefaultTextStyle(
                    style: style,
                    child: ListenableBuilder(
                      listenable: Listenable.merge([
                        ?widget.playlists,
                        ?widget.playStats,
                        ?widget.bookmarks,
                        ?widget.ratings,
                      ]),
                      builder: (context, _) => LayoutBuilder(
                        builder: (context, outer) {
                          // A deleted playlist was the one shown: back to the local library.
                          _resolveSource();
                          final source = _source;
                          final browsed = source?.library;
                          final playlist = switch (source?.playlistId) {
                            final id? => widget.playlists?.byId(id),
                            null => null,
                          };
                          final minTree = widget.touch
                              ? touchMinTreeWidth
                              : _minTreeWidth;
                          final double treeWidth = _treeWidth.clamp(
                            minTree,
                            max(minTree, outer.maxWidth / 3).toDouble(),
                          );
                          final compact =
                              !widget.touch && outer.maxWidth < _compactBelow;
                          // Too narrow for the sources: the library one is shown.
                          final Widget tree = compact
                              ? const SizedBox.shrink()
                              : SizedBox(
                                  width: treeWidth,
                                  child: SourceTree(
                                    skin: widget.skin,
                                    colors: colors,
                                    localizations: widget.localizations,
                                    sections: _sections,
                                    collapsed: _collapsed,
                                    selectedId: _sourceId,
                                    onSection: _toggleSection,
                                    onSectionMenu: widget.onSectionMenu,
                                    onSource: _pickSource,
                                    onDrop: (source, drag) {
                                      final served = source.serverPlaylist;
                                      if (served != null) {
                                        widget.onDropOnServerPlaylist?.call(
                                          served.sourceId,
                                          served.playlistId,
                                          drag.paths,
                                        );
                                      } else {
                                        widget.onDropOnPlaylist?.call(
                                          source.playlistId!,
                                          drag.paths,
                                        );
                                      }
                                    },
                                    sourceMenu: _sourceMenu,
                                  ),
                                );
                          final Widget treeDivider = compact
                              ? const SizedBox.shrink()
                              : PaneDivider(
                                  color: colors.normal,
                                  onDrag: (dx) => setState(() {
                                    _treeWidth = (treeWidth + dx).clamp(
                                      minTree,
                                      max(
                                        minTree,
                                        outer.maxWidth / 3,
                                      ).toDouble(),
                                    );
                                    _remember();
                                  }),
                                );

                          final Widget content;
                          if (playlist != null) {
                            content = PlaylistBody(
                              host: _host,
                              playlist: playlist,
                            );
                          } else if (source?.serverPlaylist != null) {
                            content = ServerPlaylistBody(
                              host: _host,
                              source: source!,
                            );
                          } else if (source?.playList case final list?) {
                            content = StatsBody(host: _host, list: list);
                          } else if (source?.bookmarks case final kind?) {
                            content = BookmarksBody(host: _host, kind: kind);
                          } else if (source?.page case final page?) {
                            content = LibraryPageScope(
                              host: _host,
                              child: Builder(builder: page),
                            );
                          } else if (browsed == null) {
                            content = FailedSource(
                              source: source,
                              colors: colors,
                              localizations: widget.localizations,
                              onRetry: widget.onRetrySource,
                              onFix: widget.onFixSource,
                            );
                          } else {
                            final Widget body = (source?.podcast ?? false)
                                ? PodcastBody(
                                    host: _host,
                                    source: source,
                                    browsed: browsed,
                                    outer: outer,
                                  )
                                : MusicBody(
                                    host: _host,
                                    source: source,
                                    browsed: browsed,
                                    outer: outer,
                                    compact: compact,
                                  );
                            // A server's source with nothing to list yet shows its
                            // status over the whole pane, not over empty panes.
                            content = source?.type == null
                                ? body
                                : ListenableBuilder(
                                    listenable: browsed,
                                    builder: (context, _) =>
                                        browsed.isEmpty && browsed.scanning
                                        ? const SizedBox.expand()
                                        : body,
                                  );
                          }

                          // A tab with nothing to pick shows nothing of the source
                          // of the tab before (which is kept, out of sight).
                          final empty =
                              widget.sourcesOnTop && _emptySection != null;
                          // By touch, pulling a list down reads the source anew
                          // (not a playlist or bookmarks, which have nothing to
                          // read).
                          final onRefresh = widget.touch
                              ? widget.onRefresh
                              : null;
                          final refresh =
                              playlist == null && source?.bookmarks == null
                              ? onRefresh
                              : null;
                          // Podcasts are found and added where podcasts are
                          // browsed: the views of music, movies and shows have
                          // searches of their own and no add-podcast button.
                          final scoped = PodcastDiscoveryScope(
                            discovery: (source?.podcast ?? false)
                                ? widget.podcasts
                                : null,
                            library:
                                playlist == null && source?.playList == null
                                ? browsed
                                : null,
                            addInSourceLine: widget.sourcesOnTop,
                            child: content,
                          );
                          // Refresh, from the empty space of what is listed.
                          final emptySpace = browsed == null
                              ? const <NativeMenuItem>[]
                              : _emptySpaceItems(
                                  source,
                                  browsed,
                                  playlist != null,
                                );
                          final listed = EmptySpaceMenu(
                            items: emptySpace,
                            show: widget.onShowChoices,
                            touch: widget.touch,
                            child: scoped,
                          );
                          final body = Expanded(
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                Offstage(
                                  offstage: empty,
                                  child: KeyedSubtree(
                                    key: _contentKey,
                                    child: onRefresh == null
                                        ? listed
                                        : PlatformRefreshIndicator(
                                            color: colors.current,
                                            backgroundColor: colors.normalBg,
                                            notificationPredicate: (note) =>
                                                refresh != null &&
                                                note.metrics.axis ==
                                                    Axis.vertical,
                                            onRefresh: () => refresh == null
                                                ? Future.value()
                                                : _reread(source, _sourceId),
                                            child: listed,
                                          ),
                                  ),
                                ),
                                if (!empty && browsed != null)
                                  LibraryLoading(
                                    library: browsed,
                                    colors: colors,
                                    message: source?.type == null
                                        ? null
                                        : _featureStrings.mlSourceConnecting,
                                  ),
                                if (_playlistsSection(false) case final section?
                                    when empty)
                                  Positioned.fill(
                                    child: LibraryPlaylistsPane(
                                      state: this,
                                      section: section,
                                    ),
                                  )
                                else if (empty)
                                  Positioned.fill(
                                    child: EmptyNote(
                                      key: const ValueKey(
                                        "library-empty-section",
                                      ),
                                      l10n.mlSectionNoSources,
                                      // Where the tab would list its sources: what
                                      // can be done to have some.
                                      actions: [
                                        for (final action
                                            in _sections
                                                    .where(
                                                      (s) =>
                                                          s.id == _emptySection,
                                                    )
                                                    .firstOrNull
                                                    ?.actions ??
                                                const <LibrarySectionAction>[])
                                          if (action.inPane)
                                            OutlinedIconButton(
                                              key: ValueKey(
                                                "action:${action.label}",
                                              ),
                                              wrap: true,
                                              colors: colors,
                                              icon: action.icon ?? Icons.add,
                                              label: action.label,
                                              onTap: action.enabled
                                                  ? action.onTap
                                                  : null,
                                            ),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                          );
                          if (!widget.sourcesOnTop) {
                            return Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [tree, treeDivider, body],
                            );
                          }
                          // The playlists are a page (or a column) of their own,
                          // with the tracks of the one picked, so the line of them
                          // is left out of the tabs.
                          final listing = _playlistsSection(
                            playlist != null || source?.serverPlaylist != null,
                          );
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              SourceTabs(
                                colors: colors,
                                localizations: widget.localizations,
                                sections: _sections,
                                order: _tabOrder,
                                onOrder: (order) => setState(() {
                                  _tabOrder = order;
                                  _remember();
                                }),
                                selectedId: _sourceId,
                                onSource: _pickSource,
                                sourceMenu: _sourceMenu,
                                podcasts: widget.podcasts,
                                onEmptySection: (id) =>
                                    setState(() => _emptySection = id),
                                listed: listing == null
                                    ? const {}
                                    : {playlistsSectionId},
                              ),
                              body,
                            ],
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
          final view = ColumnMenu(
            hidden: _viewSettings.hiddenColumns,
            toggle: (column) => setState(() {
              _viewSettings.hiddenColumns =
                  _viewSettings.hiddenColumns.contains(column)
                  ? ({..._viewSettings.hiddenColumns}..remove(column))
                  : {..._viewSettings.hiddenColumns, column};
              _remember();
            }),
            show: widget.onShowChoices,
            child: switch (widget.trackWork) {
              final work? => ValueListenableBuilder<Map<String, SourceWork>>(
                valueListenable: work,
                builder: (context, rows, child) =>
                    RowWorkScope(work: rows, child: child!),
                child: inner,
              ),
              null => inner,
            },
          );
          final Widget scoped;
          if (!widget.touch) {
            scoped = view;
          } else {
            final media = MediaQuery.of(context);
            final system = (media.textScaler.scale(11) / 11).clamp(
              1.0,
              touchMaxSystemScale,
            );
            scoped = MediaQuery(
              data: media.copyWith(
                textScaler: TextScaler.linear(touchTextScale * system),
              ),
              child: LayoutBuilder(
                builder: (context, box) => Touch(
                  short: _short = box.maxHeight < touchShortBelow,
                  compact: widget.sourcesOnTop,
                  selectedCount: _pickedCount,
                  allSelected: _allSelected,
                  selecting: _picks.selecting,
                  onSelecting: _picks.toggleSelecting,
                  onSelectFrom: _picks.selectFrom,
                  onSelectAll: _toggleSelectAll,
                  child: view,
                ),
              ),
            );
          }
          return RatingScope(
            notifier: widget.ratings,
            child: NameDisplayScope(display: _nameDisplay, child: scoped),
          );
        },
      ),
    );
  }
}

/// The saved playlists as a list of their own, over [section].
class LibraryPlaylistsPane extends StatelessWidget {
  const LibraryPlaylistsPane({
    super.key,
    required this.state,
    required this.section,
  });

  final LibraryViewState state;
  final LibrarySourceSection section;

  @override
  Widget build(BuildContext context) {
    final widget = state.widget;
    return PlaylistsPanel(
      colors: widget.colors,
      localizations: widget.localizations,
      section: section,
      selectedId: state._sourceId,
      onSource: (id) {
        state._pickSource(id);
        state._browsePage.advance();
      },
      sourceMenu: state._sourceMenu,
      naming: state._namingPlaylist && widget.onCreatePlaylist != null,
      // Not the name of a playlist there already: the two would look alike.
      defaultName: LibraryViewState._unusedName(
        widget.localizations.mlPlaylistDefaultName,
        {for (final source in section.sources) source.label},
      ),
      onNamed: (name) {
        state._update(() => state._namingPlaylist = false);
        unawaited(widget.onCreatePlaylist?.call(name) ?? Future.value());
      },
      onNamingCancelled: () =>
          state._update(() => state._namingPlaylist = false),
      renamingId: state._renamingPlaylist,
      onRenamed: (id, name) {
        state._update(() => state._renamingPlaylist = null);
        unawaited(widget.onRenamePlaylist?.call(id, name) ?? Future.value());
      },
      onRenameCancelled: () =>
          state._update(() => state._renamingPlaylist = null),
    );
  }
}
