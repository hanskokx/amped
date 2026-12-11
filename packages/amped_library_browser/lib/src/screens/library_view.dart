import "dart:async";
import "dart:math";

import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_logging/amped_logging.dart";
import "package:amped_wasabi/amped_wasabi.dart" show WasabiComponentOptions;
import "package:flutter/foundation.dart" show setEquals;
import "package:flutter/gestures.dart" show kDoubleTapTimeout;
import "package:flutter/services.dart";
import "package:flutter/widgets.dart";
import "package:material_ui/material_ui.dart"
    show
        CircularProgressIndicator,
        Icons,
        LinearProgressIndicator,
        Material,
        MaterialLocalizations,
        RefreshIndicator,
        Switch,
        TimeOfDay,
        showModalBottomSheet;
import "package:window_dock/window_dock.dart";

import "../classes/library_view_settings.dart";
import "../widgets/cover_grid.dart";
import "../widgets/description_text.dart";
import "../widgets/track_drag_out.dart";

part "library_view_browser.dart";
part "library_view_chrome.dart";
part "library_view_columns.dart";
part "library_view_covers.dart";
part "library_view_sorting.dart";
part "library_view_keys.dart";
part "library_view_selection.dart";
part "library_view_compact.dart";
part "library_view_controls.dart";
part "library_view_music_body.dart";
part "library_view_playlist_body.dart";
part "library_view_podcast.dart";
part "library_view_podcast_body.dart";
part "library_view_split.dart";
part "library_view_toolbar.dart";
part "library_view_touch.dart";
part "library_view_tracks.dart";

ImageProvider _networkImage(String url) => NetworkImage(url);

/// What the Media Library window shows: a search box, the artists and
/// albums on the left, the matching tracks on the right. Double-clicking a
/// track plays it; the buttons play or enqueue the selected track (or all
/// that are listed, when none is selected).
class LibraryView extends StatefulWidget {
  /// A search to put in the library's search box, from outside it (a
  /// notification's link to its artist): the view takes it and clears it.
  static final ValueNotifier<String?> searchRequest = ValueNotifier(null);

  const LibraryView({
    required this.library,
    required this.colors,
    required this.localizations,
    required this.onPlay,
    required this.onEnqueue,
    required this.onContextMenu,
    this.buttonBuilder,
    this.searchController,
    this.sections,
    this.skin,
    this.playlists,
    this.playStats,
    this.ratings,
    this.onSavePlaylist,
    this.onNewPlaylist,
    this.onRemoveFromPlaylist,
    this.onMoveInPlaylist,
    this.onDropOnPlaylist,
    this.onImportPlaylists,
    this.onPlaylistMenu,
    this.settings = const LibraryViewSettings(),
    this.onSettingsChanged,
    this.coverProvider = _networkImage,
    this.coverLoader,
    this.onOpenArtwork,
    this.onPlayAt,
    this.touch = false,
    this.sourcesOnTop = false,
    this.onShowChoices,
    this.onRefresh,
    this.onPlaylistTrackMenu,
    super.key,
    this.onAddMedia = _addNothing,
    this.onSourceMenu,
  });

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

  /// By touch: reads the source with this id anew.
  final Future<void> Function(String sourceId)? onRefresh;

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

  /// The user's star ratings; without them the Rating column shows what
  /// the servers said.
  final Ratings? ratings;

  /// Saves the player's playlist as a saved playlist.
  final VoidCallback? onSavePlaylist;

  /// Asks for a name and creates an empty saved playlist.
  final VoidCallback? onNewPlaylist;

  /// Removes the entries at these indices from the saved playlist with this
  /// id (Delete, in its track list).
  final void Function(int id, List<int> indices)? onRemoveFromPlaylist;

  /// Moves the entries at these indices of the saved playlist with this id
  /// so that they land before the entry at the last index (the end for the
  /// playlist's length): reordering, by Alt+Up/Down or by dragging.
  final void Function(int id, List<int> indices, int to)? onMoveInPlaylist;

  /// Adds the files dragged from a track list to the saved playlist with
  /// this id.
  final void Function(int id, List<String> paths)? onDropOnPlaylist;

  /// Asks for playlist files to import.
  final VoidCallback? onImportPlaylists;

  /// Shows the context menu of the saved playlist with this id.
  final void Function(int id)? onPlaylistMenu;

  /// The local library: what the "Local" source browses.
  final MediaLibrary library;

  /// The tree of sources on the left, or null for just the local library.
  /// Other source types (URLs and, later, Navidrome, Plex, ...) add sections
  /// here; a source without a library of its own can't be browsed yet.
  final List<LibrarySourceSection>? sections;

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

  /// Shows the context menu of the selected tracks (the one that was
  /// right-clicked, unless it is part of a larger selection), at the pointer.
  final void Function(List<String> paths) onContextMenu;

  /// Draws the library's push buttons (Add media, Enqueue, Play), for a
  /// skin that has buttons of its own; null for the plain strip buttons.
  final Widget Function(String label, bool enabled, VoidCallback onPressed)?
  buttonBuilder;

  @override
  State<LibraryView> createState() => _LibraryViewState();
}

class _LibraryViewState extends State<LibraryView> {
  late final TextEditingController _query =
      widget.searchController ?? TextEditingController();
  final FocusNode _queryFocus = FocusNode();

  /// The artists and albums picked on the left; none of either shows
  /// everything.
  Set<String> _artists = {};
  Set<String> _albums = {};

  /// The categories (genres) and playlists picked among the movies.
  Set<String> _categories = {};
  Set<String> _lists = {};

  /// The tracks selected on the right.
  Set<String> _selected = {};

  /// The source picked in the tree, and the sections folded away.
  String _sourceId = localSourceId;
  final Set<String> _collapsed = {};

  /// The source tree's width, dragged with the divider.
  double _treeWidth = _defaultTreeWidth;

  static const double _minTreeWidth = 80;

  /// How wide the sources are before they are resized.
  static const double _defaultTreeWidth = 170;

  /// Where a shift-click on the artists and albums starts its range.
  String? _artistAnchor;
  String? _albumAnchor;

  /// Where a shift-click on the tracks starts its range.
  String? _trackAnchor;

  /// By touch: whether taps select several, and whether the one being
  /// handled selects the range from the anchor, as a Shift-click does.
  bool _selecting = false;
  bool _rangeNext = false;

  /// By touch: the source that was left open and isn't there yet (its
  /// server or the phone's music is still being read), with what was picked
  /// in it, to go back to when it appears.
  ({String id, Set<String> artists, Set<String> albums})? _awaited;

  /// Keeps what is shown when the sources move from beside it to above it.
  final GlobalKey _contentKey = GlobalKey();

  /// By touch: whether there is little height.
  bool _short = false;

  double get _rowHeight => !widget.touch
      ? _SkinList.rowHeight
      : _short
      ? _shortRowHeight
      : _touchRowHeight;

  Map<LibraryColumn, double> get _widths => widget.touch
      ? {LibraryColumn.rating: _touchRatingWidth, ..._columnWidths}
      : _columnWidths;

  /// The track the arrow keys moved to last, and the paths of the tracks
  /// listed, in order, which they move through.
  String? _cursor;
  List<String> _navPaths = const [];

  /// The panel the arrow keys act on (by its name: `tracks`, `artists`,
  /// `albums`, `authors`, `series`, `books`, `browser` or `list`), the
  /// panels there are now left to right, what each lists to move through,
  /// and how each scrolls.
  String _focusPane = "tracks";
  List<String> _panes = const ["tracks"];
  Map<String, List<_PaneRow>> _paneRows = {};
  final Map<String, ScrollController> _paneScrolls = {};

  ScrollController _scrollOf(String pane) =>
      _paneScrolls.putIfAbsent(pane, ScrollController.new);

  /// Keeps a panel and its scroll where it is when the tree around it is
  /// rebuilt differently (the details panel appearing under it): a scroll
  /// controller must not be on two lists at once.
  final Map<String, GlobalKey> _paneKeys = {};
  Key _keyOf(String pane) => _paneKeys.putIfAbsent(pane, GlobalKey.new);

  void _focusOn(String pane) {
    if (_focusPane == pane) return;
    setState(() => _focusPane = pane);
  }

  /// The tables of tracks, which the arrow keys scroll to keep the track they
  /// reach in view, and the list of a saved playlist.
  final GlobalKey<_TrackTableState> _musicTable = GlobalKey();
  final GlobalKey<_TrackTableState> _podcastTable = GlobalKey();
  final ScrollController _playlistScroll = ScrollController();

  /// Scrolls the track list of the compact layout.
  final ScrollController _compactScroll = ScrollController();

  /// A phone's artists and albums are a page beside the tracks, which it opens
  /// on.
  final _Pager _browsePage = _Pager();
  final GlobalKey _browsePages = GlobalKey();

  /// Back to the tracks once something is picked in the paged artists.
  void _showTracks() => _browsePage.show(1);

  /// Narrower than this, the library shows only a track list, a search field
  /// and a menu: the rest has no room.
  static const double _compactBelow = 300;

  /// The column the episodes of a podcast are sorted by, and the direction;
  /// newest first until a heading is clicked.
  LibraryColumn _sortColumn = LibraryColumn.published;
  bool _sortAscending = false;

  /// The episode columns, in the order they are shown.
  List<LibraryColumn> _columns = LibraryColumn.values;

  /// How each split panel is sorted, by the panel's name, and how the width is
  /// shared among the panels of each split layout ("music", "books").
  Map<String, _PanelSort> _panelSorts = {};
  Map<String, List<double>> _splitShares = {};

  /// The columns of the parts of audiobooks, in order, and how they are sorted
  /// (null: by book, then part).
  List<LibraryColumn> _bookColumns = LibraryColumn.book;
  LibraryColumn? _bookSortColumn;
  bool _bookSortAscending = true;

  /// The series picked among the audiobooks, and how they are laid out
  /// (split by default: authors, series and books above the parts).
  Set<String> _series = {};
  MusicLayout _bookLayout = MusicLayout.split;
  MusicLayout _movieLayout = MusicLayout.tracks;
  VideoSort _videoSort = VideoSort.name;

  /// Whether what was watched (movies, shows) or listened to (podcasts,
  /// audiobooks) is left out.
  bool _hideWatched = false;
  bool _hideListened = false;

  /// How wide the covers are, by what is shown ("music", "books",
  /// "podcasts", "movies", "shows").
  Map<String, double> _coverSizes = {};
  VideoFilter _videoFilter = VideoFilter.all;
  MusicLayout _podcastLayout = MusicLayout.browser;

  /// How music is laid out, and how much of the height the artist and album
  /// panels have in the split layout.
  MusicLayout _musicLayout = MusicLayout.drill;
  double _splitFraction = 0.4;

  /// The columns of music, in order, and how music is sorted (null: as the
  /// library has it).
  List<LibraryColumn> _musicColumns = LibraryColumn.music;
  List<LibraryColumn> _movieColumns = LibraryColumn.movies;
  List<LibraryColumn> _showColumns = LibraryColumn.shows;
  LibraryColumn? _musicSortColumn;
  bool _musicSortAscending = true;

  /// The widths columns were dragged to; the others have their usual one.
  Map<LibraryColumn, double> _columnWidths = {};

  /// The columns hidden, in every table.
  Set<LibraryColumn> _hiddenColumns = {};

  /// Whether the cover under the podcasts is folded away.
  bool _coverCollapsed = false;

  /// How much taller than its usual height the details panel was dragged.
  double _detailsExtra = 0;

  /// The least width of either pane: how wide the artists pane starts.
  static const double _minPaneWidth = 120;

  /// The artists pane's width, dragged with the divider.
  double _browserWidth = _minPaneWidth;

  /// Set for [_cancelWindow] after the first Escape of a scan.
  Timer? _cancelPrompt;

  /// How long "Press Esc again" waits for the second press.
  static const _cancelWindow = Duration(seconds: 3);

  @override
  void initState() {
    super.initState();
    final saved = widget.settings;
    _sourceId = saved.sourceId;
    _artists = {...saved.artists};
    _albums = {...saved.albums};
    _sortColumn = saved.sortColumn;
    _sortAscending = saved.sortAscending;
    _columns = saved.columns;
    _musicColumns = saved.musicColumns;
    _movieColumns = saved.movieColumns;
    _showColumns = saved.showColumns;
    _musicLayout = saved.musicLayout;
    // The panels of the split layout are no use on a phone: the parts are
    // listed, with the books' covers.
    _bookLayout = widget.sourcesOnTop && saved.bookLayout == MusicLayout.split
        ? MusicLayout.tracks
        : saved.bookLayout;
    _movieLayout = saved.movieLayout;
    _videoSort = saved.videoSort;
    _treeWidth = saved.treeWidth > 0
        ? max(_minTreeWidth, saved.treeWidth)
        : _defaultTreeWidth;
    _browserWidth = max(_minPaneWidth, saved.browserWidth);
    _hideWatched = saved.hideWatched;
    _hideListened = saved.hideListened;
    _coverSizes = {...saved.coverSizes};
    _videoFilter = saved.videoFilter;
    _podcastLayout = saved.podcastLayout;
    _bookColumns = saved.bookColumns;
    _bookSortColumn = saved.bookSortColumn;
    _bookSortAscending = saved.bookSortAscending;
    _panelSorts = {
      for (final entry in saved.panelSorts.entries)
        entry.key: _PanelSort(entry.value.$1, ascending: entry.value.$2),
    };
    _splitShares = {...saved.splitShares};
    _splitFraction = saved.splitFraction;
    _musicSortColumn = saved.musicSortColumn;
    _musicSortAscending = saved.musicSortAscending;
    _columnWidths = {...saved.columnWidths};
    _hiddenColumns = {...saved.hiddenColumns};
    _coverCollapsed = saved.coverCollapsed;
    _detailsExtra = saved.detailsExtra;
    _collapsed.addAll(saved.collapsed);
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
    final saved = widget.settings;
    if (identical(saved, oldWidget.settings)) return;
    // Preferences changed how things are sorted and filtered.
    final changed =
        _sortColumn != saved.sortColumn ||
        _sortAscending != saved.sortAscending ||
        _musicSortColumn != saved.musicSortColumn ||
        _musicSortAscending != saved.musicSortAscending ||
        _bookSortColumn != saved.bookSortColumn ||
        _bookSortAscending != saved.bookSortAscending ||
        _videoSort != saved.videoSort ||
        _videoFilter != saved.videoFilter ||
        _hideWatched != saved.hideWatched ||
        _hideListened != saved.hideListened;
    if (!changed) return;
    setState(() {
      _sortColumn = saved.sortColumn;
      _sortAscending = saved.sortAscending;
      _musicSortColumn = saved.musicSortColumn;
      _musicSortAscending = saved.musicSortAscending;
      _bookSortColumn = saved.bookSortColumn;
      _bookSortAscending = saved.bookSortAscending;
      _videoSort = saved.videoSort;
      _videoFilter = saved.videoFilter;
      _hideWatched = saved.hideWatched;
      _hideListened = saved.hideListened;
    });
  }

  /// Hands what is worth remembering to the app.
  void _remember() => widget.onSettingsChanged?.call(
    LibraryViewSettings(
      sourceId: _sourceId,
      artists: {..._artists},
      albums: {..._albums},
      sortColumn: _sortColumn,
      sortAscending: _sortAscending,
      columns: _columns,
      musicColumns: _musicColumns,
      movieColumns: _movieColumns,
      showColumns: _showColumns,
      musicLayout: _musicLayout,
      bookLayout: _bookLayout,
      movieLayout: _movieLayout,
      videoSort: _videoSort,
      treeWidth: _treeWidth,
      browserWidth: _browserWidth,
      hideWatched: _hideWatched,
      hideListened: _hideListened,
      coverSizes: _coverSizes,
      videoFilter: _videoFilter,
      podcastLayout: _podcastLayout,
      bookColumns: _bookColumns,
      bookSortColumn: _bookSortColumn,
      bookSortAscending: _bookSortAscending,
      panelSorts: {
        for (final entry in _panelSorts.entries)
          entry.key: (entry.value.column, entry.value.ascending),
      },
      splitShares: {..._splitShares},
      splitFraction: _splitFraction,
      musicSortColumn: _musicSortColumn,
      musicSortAscending: _musicSortAscending,
      columnWidths: {..._columnWidths},
      collapsed: {..._collapsed},
      coverCollapsed: _coverCollapsed,
      detailsExtra: _detailsExtra,
      hiddenColumns: {..._hiddenColumns},
    ),
  );

  /// Makes the details panel [more] taller (less, when negative), never
  /// shorter than it usually is and never more than [most] taller.
  void _growDetails(double more, double most) => setState(() {
    _detailsExtra = (_detailsExtra + more).clamp(0, max(0, most));
    _remember();
  });

  void _toggleCover() => setState(() {
    _coverCollapsed = !_coverCollapsed;
    _remember();
  });

  void _takeSearchRequest() {
    final request = LibraryView.searchRequest.value;
    if (request == null) return;
    LibraryView.searchRequest.value = null;
    _query.text = request;
  }

  @override
  void dispose() {
    LibraryView.searchRequest.removeListener(_takeSearchRequest);
    _cancelPrompt?.cancel();
    _query.removeListener(_changed);
    // One that was given outlives the view: the owner keeps the search.
    if (widget.searchController == null) _query.dispose();
    _queryFocus.dispose();
    _playlistScroll.dispose();
    _compactScroll.dispose();
    for (final controller in _paneScrolls.values) {
      controller.dispose();
    }
    super.dispose();
  }

  void _changed() => setState(() {});

  /// Runs [change] and draws again, for the parts that extend this state.
  void _update(VoidCallback change) => setState(change);

  List<LibrarySourceSection> get _sections {
    final saved = widget.playlists;
    final texts = widget.localizations;
    return [
      ...(widget.sections ??
          librarySections(
            widget.library,
            localLabel: widget.localizations.mlSourceLocal,
          )),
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
          ],
          actions: [
            if (widget.onNewPlaylist case final create?)
              LibrarySectionAction(
                widget.localizations.mlNewPlaylistRow,
                create,
                icon: Icons.add,
              ),
            if (widget.onSavePlaylist case final save?)
              LibrarySectionAction(
                widget.localizations.mlSavePlaylistRow,
                save,
                icon: Icons.save,
              ),
            if (widget.onImportPlaylists case final import?)
              LibrarySectionAction(
                widget.localizations.mlImportPlaylistRow,
                import,
                icon: Icons.file_open,
              ),
          ],
        ),
      if (widget.playStats != null)
        LibrarySourceSection(
          id: statisticsSectionId,
          kind: LibrarySourceKind.statistics,
          sources: [
            for (final (list, label) in [
              (PlayList.mostPlayed, texts.mlStatsMostPlayed),
              (PlayList.recentlyPlayed, texts.mlStatsRecentlyPlayed),
              // Phones and tablets play no videos.
              if (!widget.touch)
                (PlayList.videos, texts.mlStatsMostPlayedVideos),
              (PlayList.podcasts, texts.mlStatsMostPlayedPodcasts),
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

  /// On a phone: the section opened though it has no source (so no tab has
  /// the library of the one before).
  String? _emptySection;

  void _pickSource(String id) {
    _awaited = null;
    if (_emptySection != null) setState(() => _emptySection = null);
    if (id == _sourceId) return;
    setState(() {
      _selecting = false;
      _sourceId = id;
      _artists = {};
      _albums = {};
      _categories = {};
      _lists = {};
      _series = {};
      _selected = {};
      _artistAnchor = _albumAnchor = _trackAnchor = null;
      _query.clear();
    });
    _remember();
    // After the state change: opening may load tracks, which notifies the
    // listeners.
    _source?.onOpen?.call();
  }

  /// Makes the source shown one that there is: a deleted playlist falls back
  /// to the local library, or, by touch, where there may be none (a phone),
  /// to the first source.
  void _resolveSource() {
    if (_awaited case final awaited?) {
      if (_sections.any((s) => s.sources.any((x) => x.id == awaited.id))) {
        _awaited = null;
        _sourceId = awaited.id;
        _artists = awaited.artists;
        _albums = awaited.albums;
        _selected = {};
        _openSoon();
      }
    }
    if (_source != null) return;
    if (!widget.touch) {
      _sourceId = localSourceId;
      return;
    }
    final all = [for (final section in _sections) ...section.sources];
    final fallback =
        all.any((source) => source.id == localSourceId) || all.isEmpty
        ? localSourceId
        : all.first.id;
    if (fallback == _sourceId) return;
    _awaited ??= (id: _sourceId, artists: _artists, albums: _albums);
    _artists = {};
    _albums = {};
    _selected = {};
    _sourceId = fallback;
    _openSoon();
  }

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
    if (menu == null || (source.type == null && !source.hasMenu)) return null;
    return () => menu(source);
  }

  /// What an empty [source] says. Only the desktop's local library is filled
  /// with its Add media button.
  String _emptyText(LibrarySource? source) =>
      source?.emptyMessage ??
      (!widget.touch && source?.id == localSourceId
          ? widget.localizations.mlEmpty
          : widget.localizations.mlSourceEmpty);

  void _toggleSection(String id) => setState(() {
    if (!_collapsed.remove(id)) _collapsed.add(id);
    _remember();
  });

  /// Opens the context menu for the tracks of a row of a panel.
  void _panelMenu(String panel, String name, List<TrackTags> all) {
    final paths = _groupPaths(panel, name, all);
    if (paths.isNotEmpty) widget.onContextMenu(paths);
  }

  void _setBookLayout(MusicLayout layout) => setState(() {
    if (_source?.audiobooks ?? false) {
      _bookLayout = layout;
    } else {
      _podcastLayout = layout;
    }
    _carryPicks(books: true);
    _remember();
  });

  /// How wide the covers of [kind] are: as set, else [fallback].
  double _coverSize(String kind, double fallback) =>
      (_coverSizes[kind] ?? fallback).clamp(
        CoverGrid.minTileWidth,
        CoverGrid.maxTileWidth,
      );

  void _setCoverSize(String kind, double size) => setState(() {
    _coverSizes = {..._coverSizes, kind: size};
    _remember();
  });

  void _setLayout(MusicLayout layout) => setState(() {
    if (_source?.movies ?? false) {
      _movieLayout = layout;
    } else {
      _musicLayout = layout;
    }
    _carryPicks(books: false);
    _remember();
  });

  void _trackMenu(
    String path,
    List<String> paths, [
    void Function(List<String> picked)? show,
  ]) {
    // While selecting by touch, a long press on a track that isn't selected
    // selects everything from the last one tapped to it.
    if (_selecting &&
        !_selected.contains(path) &&
        paths.contains(_trackAnchor)) {
      _rangeNext = true;
      _selectTrack(path, paths);
      _rangeNext = false;
      return;
    }
    if (!_selected.contains(path)) {
      setState(() {
        _selected = {path};
        _trackAnchor = path;
        _cursor = path;
      });
    }
    (show ?? widget.onContextMenu)([
      for (final p in paths)
        if (_selected.contains(p)) p,
    ]);
  }

  /// The genre and quality of [track], or null when none is known.
  static String? _facts(TrackTags track) {
    final facts = [
      if (track.genres.isNotEmpty) track.genres.join(", "),
      if (track.bitrate != null) "${track.bitrate} kbps",
      if (track.sampleRate != null)
        "${(track.sampleRate! / 1000).toStringAsFixed(1)} kHz",
    ];
    return facts.isEmpty ? null : facts.join("  ·  ");
  }

  /// What the details panel says under the music: the track selected, else
  /// the one album or artist picked; null when there is nothing to say.
  _Details? _musicDetails(List<TrackTags> tracks) {
    final loader = widget.coverLoader;
    _Cover? coverOf(TrackTags track) => loader == null
        ? null
        : _Cover(track.path, () async {
            final bytes = await loader(track.path);
            return bytes == null ? null : MemoryImage(bytes);
          });
    final selected = _selected.isEmpty
        ? null
        : tracks.where((t) => t.path == _selected.last).firstOrNull;
    if (selected != null) {
      return _Details(
        title: selected.title ?? _TrackItem.label(selected),
        meta: [
          ?selected.artist,
          ?selected.album,
          if (selected.duration != null) _TrackItem.time(selected.duration),
        ].join("  ·  "),
        text: selected.description ?? _facts(selected),
        cover: coverOf(selected),
      );
    }
    final String? name = _albums.length == 1
        ? _albums.single
        : (_artists.length == 1 ? _artists.single : null);
    if (name == null || tracks.isEmpty) return null;
    final first = tracks.first;
    // The picture of what is picked: a season's or show's poster, an
    // artist's picture; else the first track's cover.
    final url = _albums.length == 1
        ? first.seasonImageUrl
        : first.showImageUrl ?? first.artistImageUrl;
    return _Details(
      title: name,
      meta: [
        if (_albums.length == 1) ?first.artist,
        widget.localizations.mlTrackCount(tracks.length),
      ].join("  ·  "),
      text: _albums.isEmpty ? first.showDescription : null,
      cover: url == null
          ? coverOf(first)
          : _Cover(url, () async => widget.coverProvider(url)),
    );
  }

  /// "1 artist, 3 albums, 16 tracks": what is selected, or the number of
  /// tracks listed when nothing is.
  String _status(List<TrackTags> tracks) {
    final l = widget.localizations;
    if (_artists.isEmpty && _albums.isEmpty && _selected.isEmpty) {
      return l.mlTrackCount(tracks.length);
    }
    return [
      if (_artists.isNotEmpty) l.mlArtistCount(_artists.length),
      if (_albums.isNotEmpty) l.mlAlbumCount(_albums.length),
      l.mlSelectedTrackCount(
        _selected.isEmpty ? tracks.length : _selected.length,
      ),
    ].join(", ");
  }

  @override
  Widget build(BuildContext context) => _RatingScope(
    notifier: widget.ratings,
    child: _view(context),
  );

  Widget _view(BuildContext context) {
    final colors = widget.colors;
    final style = TextStyle(
      color: colors.normal,
      fontSize: 11,
      fontFamily: colors.fontName.isEmpty ? "Arial" : colors.fontName,
      height: 1.2,
    );
    final inner = _WithOverlay(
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
                      ? _touchMinTreeWidth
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
                          child: _SourceTree(
                            skin: widget.skin,
                            colors: colors,
                            localizations: widget.localizations,
                            sections: _sections,
                            collapsed: _collapsed,
                            selectedId: _sourceId,
                            onSection: _toggleSection,
                            onSource: _pickSource,
                            onDrop: (source, drag) =>
                                widget.onDropOnPlaylist?.call(
                                  source.playlistId!,
                                  drag.paths,
                                ),
                            sourceMenu: _sourceMenu,
                          ),
                        );
                  final Widget treeDivider = compact
                      ? const SizedBox.shrink()
                      : _PaneDivider(
                          color: colors.normal.withAlpha(90),
                          onDrag: (dx) => setState(() {
                            _treeWidth = (treeWidth + dx).clamp(
                              minTree,
                              max(minTree, outer.maxWidth / 3).toDouble(),
                            );
                            _remember();
                          }),
                        );
                  Widget frame(Widget content) {
                    // A tab with nothing to pick shows nothing of the source
                    // of the tab before (which is kept, out of sight).
                    final empty = widget.sourcesOnTop && _emptySection != null;
                    // By touch, pulling a list down reads the source anew
                    // (not a playlist, which has nothing to read).
                    final onRefresh = widget.touch ? widget.onRefresh : null;
                    final refresh = playlist == null ? onRefresh : null;
                    final body = Expanded(
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Offstage(
                            offstage: empty,
                            child: KeyedSubtree(
                              key: _contentKey,
                              child: onRefresh == null
                                  ? content
                                  : RefreshIndicator(
                                      color: colors.current,
                                      backgroundColor: colors.normalBg,
                                      notificationPredicate: (note) =>
                                          refresh != null &&
                                          note.metrics.axis == Axis.vertical,
                                      onRefresh: () =>
                                          refresh?.call(_sourceId) ??
                                          Future.value(),
                                      child: content,
                                    ),
                            ),
                          ),
                          if (!empty && browsed != null)
                            _LibraryLoading(library: browsed, colors: colors),
                          if (empty)
                            Positioned.fill(
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Align(
                                  alignment: Alignment.topLeft,
                                  child: Text(
                                    key: const ValueKey(
                                      "library-empty-section",
                                    ),
                                    widget.localizations.mlSectionNoSources,
                                  ),
                                ),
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
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _SourceTabs(
                          colors: colors,
                          localizations: widget.localizations,
                          sections: _sections,
                          selectedId: _sourceId,
                          onSource: _pickSource,
                          sourceMenu: _sourceMenu,
                          onEmptySection: (id) =>
                              setState(() => _emptySection = id),
                        ),
                        body,
                      ],
                    );
                  }

                  if (playlist != null) {
                    return _playlistBody(
                      context,
                      playlist: playlist,
                      frame: frame,
                    );
                  }
                  if (source?.playList case final list?) {
                    return _statsBody(context, list: list, frame: frame);
                  }
                  if (browsed == null) {
                    return frame(
                      Padding(
                        padding: const EdgeInsets.all(6),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Flexible(
                              child: Text(
                                source?.error ??
                                    widget.localizations.mlSourceUnavailable,
                              ),
                            ),
                            if (widget.touch && source?.error != null)
                              if (widget.onRefresh case final refresh?) ...[
                                const SizedBox(height: 8),
                                _TouchButton(
                                  colors: colors,
                                  label: source!.needsLogin
                                      ? widget.localizations.mlSourceSignInAgain
                                      : widget.localizations.skinBrowserRetry,
                                  onTap: () => unawaited(refresh(_sourceId)),
                                ),
                              ],
                          ],
                        ),
                      ),
                    );
                  }
                  if (source?.podcast ?? false) {
                    return _podcastBody(
                      context,
                      source: source,
                      browsed: browsed,
                      outer: outer,
                      frame: frame,
                    );
                  }
                  return _musicBody(
                    context,
                    source: source,
                    browsed: browsed,
                    outer: outer,
                    compact: compact,
                    frame: frame,
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
    final view = _ColumnMenu(
      hidden: _hiddenColumns,
      toggle: (column) => setState(() {
        _hiddenColumns = _hiddenColumns.contains(column)
            ? ({..._hiddenColumns}..remove(column))
            : {..._hiddenColumns, column};
        _remember();
      }),
      show: widget.onShowChoices,
      child: inner,
    );
    if (!widget.touch) return view;
    final media = MediaQuery.of(context);
    final system = (media.textScaler.scale(11) / 11).clamp(
      1.0,
      _touchMaxSystemScale,
    );
    return MediaQuery(
      data: media.copyWith(
        textScaler: TextScaler.linear(_touchTextScale * system),
      ),
      child: LayoutBuilder(
        builder: (context, box) => _Touch(
          short: _short = box.maxHeight < _touchShortBelow,
          compact: widget.sourcesOnTop,
          selectedCount: _selected.length,
          selecting: _selecting,
          onSelecting: _toggleSelecting,
          onSelectAll: _selectAll,
          child: view,
        ),
      ),
    );
  }
}
