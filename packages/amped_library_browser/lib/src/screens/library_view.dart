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
part "library_view_compact.dart";
part "library_view_controls.dart";
part "library_view_podcast.dart";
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

  void _resizeColumn(LibraryColumn column, double width) => setState(() {
    _columnWidths = {
      ..._columnWidths,
      column: width.clamp(_columnMinWidth, 800.0),
    };
    _remember();
  });

  void _resetColumn(LibraryColumn column) => setState(() {
    _columnWidths = {..._columnWidths}..remove(column);
    _remember();
  });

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

  /// Moves the track the arrow keys are on: [target] is given where it is
  /// now (-1 for none), how many are listed and how many make a page, and
  /// says where to go. With [extend] the tracks between where the selection
  /// started and the new one are all selected.
  void _moveTrack(
    int Function(int at, int count, int page) target, {
    bool extend = false,
  }) {
    final paths = _navPaths;
    if (paths.isEmpty) return;
    final at = _cursor == null ? -1 : paths.indexOf(_cursor!);
    final scroll =
        (_compactScroll.hasClients ? _compactScroll : null) ??
        _musicTable.currentState?.scroll ??
        _podcastTable.currentState?.scroll ??
        _playlistScroll;
    final positions = scroll.positions;
    final viewport = positions.isEmpty ? 0.0 : positions.last.viewportDimension;
    final page = max(1, (viewport / _rowHeight).floor() - 1);
    final to = target(at, paths.length, page).clamp(0, paths.length - 1);
    setState(() {
      final anchor = _trackAnchor == null ? -1 : paths.indexOf(_trackAnchor!);
      if (extend && anchor >= 0) {
        // The tracks from the anchor to the new one, the new one last.
        final range = paths.sublist(min(anchor, to), max(anchor, to) + 1);
        _selected = {...range.where((p) => p != paths[to]), paths[to]};
      } else {
        _selected = {paths[to]};
        _trackAnchor = paths[to];
      }
      _cursor = paths[to];
    });
    // Scrolled the least that shows it.
    if (positions.isNotEmpty) {
      final position = positions.last;
      final top = to * _rowHeight;
      final bottom = top + _rowHeight;
      if (top < position.pixels) {
        scroll.jumpTo(top);
      } else if (bottom > position.pixels + position.viewportDimension) {
        scroll.jumpTo(
          (bottom - position.viewportDimension).clamp(
            0,
            position.maxScrollExtent,
          ),
        );
      }
    }
  }

  /// Moves through the rows of the panel [pane] as [_moveTrack] does through
  /// the tracks: picks the row [target] says (given where the picked one
  /// is, how many rows there are and how many make a page), and keeps it in
  /// view.
  void _movePane(
    String pane,
    int Function(int at, int count, int page) target,
  ) {
    final rows = _paneRows[pane] ?? const <_PaneRow>[];
    if (rows.isEmpty) return;
    final at = rows.lastIndexWhere((row) => row.selected);
    final positions = _scrollOf(pane).positions;
    final viewport = positions.isEmpty ? 0.0 : positions.last.viewportDimension;
    final page = max(1, (viewport / _rowHeight).floor() - 1);
    final to = target(at, rows.length, page).clamp(0, rows.length - 1);
    if (to != at) rows[to].pick();
    if (positions.isNotEmpty) {
      final position = positions.last;
      final top = to * _rowHeight;
      final bottom = top + _rowHeight;
      if (top < position.pixels) {
        _scrollOf(pane).jumpTo(top);
      } else if (bottom > position.pixels + position.viewportDimension) {
        _scrollOf(pane).jumpTo(
          (bottom - position.viewportDimension).clamp(
            0,
            position.maxScrollExtent,
          ),
        );
      }
    }
  }

  /// The arrow keys, Home, End and the page keys move through the rows of
  /// the panel that has the focus (the tracks, or the list of artists...),
  /// Left and Right move the focus between panels, and Enter plays (rather
  /// than seeking, changing the volume or doing nothing, as elsewhere).
  /// Whether [event] was one of those.
  bool _navigationKey(KeyEvent event) {
    if (event is KeyUpEvent || _queryFocus.hasFocus) return false;
    final keys = HardwareKeyboard.instance;
    if (keys.isControlPressed || keys.isMetaPressed || keys.isAltPressed) {
      return false;
    }
    final extend = keys.isShiftPressed;
    final key = event.logicalKey;
    final onTracks =
        _focusPane == "tracks" || !_paneRows.containsKey(_focusPane);
    void move(int Function(int at, int count, int page) target) => onTracks
        ? _moveTrack(target, extend: extend)
        : _movePane(_focusPane, target);
    if (key == LogicalKeyboardKey.arrowDown) {
      move((at, count, page) => at + 1);
    } else if (key == LogicalKeyboardKey.arrowUp) {
      move((at, count, page) => at < 0 ? count - 1 : at - 1);
    } else if (key == LogicalKeyboardKey.pageDown) {
      move((at, count, page) => at + page);
    } else if (key == LogicalKeyboardKey.pageUp) {
      move((at, count, page) => at < 0 ? count - 1 : at - page);
    } else if (key == LogicalKeyboardKey.home) {
      move((at, count, page) => 0);
    } else if (key == LogicalKeyboardKey.end) {
      move((at, count, page) => count - 1);
    } else if (key == LogicalKeyboardKey.arrowLeft ||
        key == LogicalKeyboardKey.arrowRight) {
      // To the panel beside this one, if there is one.
      final to =
          _panes.indexOf(_focusPane) +
          (key == LogicalKeyboardKey.arrowLeft ? -1 : 1);
      if (to >= 0 && to < _panes.length && _panes[to] != _focusPane) {
        setState(() => _focusPane = _panes[to]);
      }
    } else if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      if (event is! KeyDownEvent) return true;
      // On the tracks: what is selected. On a list of artists or books:
      // all the tracks it has narrowed the tracks to.
      final paths = [
        for (final path in _navPaths)
          if (!onTracks || _selected.contains(path)) path,
      ];
      if (paths.isNotEmpty) {
        (extend ? widget.onEnqueue : widget.onPlay)(paths);
      }
    } else {
      return false;
    }
    return true;
  }

  /// Escape while files are being added: the first press asks to confirm,
  /// a second one within three seconds cancels the scan.
  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    final playlistId = _source?.playlistId;
    if (event is KeyDownEvent &&
        (event.logicalKey == LogicalKeyboardKey.delete ||
            event.logicalKey == LogicalKeyboardKey.backspace) &&
        !_queryFocus.hasFocus &&
        _selected.isNotEmpty &&
        playlistId != null) {
      final items = widget.playlists?.byId(playlistId)?.items ?? const [];
      widget.onRemoveFromPlaylist?.call(playlistId, [
        for (final (i, item) in items.indexed)
          if (_selected.contains(item.location)) i,
      ]);
      return KeyEventResult.handled;
    }
    if (event is KeyDownEvent &&
        HardwareKeyboard.instance.isAltPressed &&
        (event.logicalKey == LogicalKeyboardKey.arrowUp ||
            event.logicalKey == LogicalKeyboardKey.arrowDown) &&
        !_queryFocus.hasFocus &&
        _selected.isNotEmpty &&
        playlistId != null) {
      final items = widget.playlists?.byId(playlistId)?.items ?? const [];
      final indices = [
        for (final (i, item) in items.indexed)
          if (_selected.contains(item.location)) i,
      ];
      if (indices.isNotEmpty) {
        final up = event.logicalKey == LogicalKeyboardKey.arrowUp;
        widget.onMoveInPlaylist?.call(
          playlistId,
          indices,
          up ? max(0, indices.first - 1) : min(items.length, indices.last + 2),
        );
      }
      return KeyEventResult.handled;
    }
    if (_navigationKey(event)) return KeyEventResult.handled;
    if (event is! KeyDownEvent ||
        event.logicalKey != LogicalKeyboardKey.escape ||
        !widget.library.scanning) {
      return KeyEventResult.ignored;
    }
    if (_cancelPrompt != null) {
      _cancelPrompt!.cancel();
      setState(() => _cancelPrompt = null);
      widget.library.cancel();
    } else {
      setState(() {
        _cancelPrompt = Timer(_cancelWindow, () {
          if (mounted) setState(() => _cancelPrompt = null);
        });
      });
    }
    return KeyEventResult.handled;
  }

  bool get _additive =>
      _selecting ||
      HardwareKeyboard.instance.isControlPressed ||
      HardwareKeyboard.instance.isMetaPressed;

  bool get _ranged => _rangeNext || HardwareKeyboard.instance.isShiftPressed;

  /// The picks of [anchor] to [name] in [names] when shift is held, the
  /// picks of [current] with [name] toggled with ctrl/cmd, else just [name].
  Set<String> _pick(
    List<String> names,
    String name,
    String? anchor,
    Set<String> current,
  ) {
    final from = anchor == null ? -1 : names.indexOf(anchor);
    final to = names.indexOf(name);
    if (_ranged && from >= 0 && to >= 0) {
      final range = names.sublist(min(from, to), max(from, to) + 1);
      return {if (_additive) ...current, ...range};
    }
    if (_additive) {
      return current.contains(name)
          ? ({...current}..remove(name))
          : {...current, name};
    }
    return {name};
  }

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

  void _toggleSelecting() => setState(() => _selecting = !_selecting);

  void _selectAll() => setState(() => _selected = _navPaths.toSet());

  /// What to sort by, as the headings do, for where they are swiped out of
  /// sight: the columns, with the direction on the one sorted by.
  List<NativeMenuItem> _sortChoices(
    List<LibraryColumn> columns,
    LibraryColumn? sorted,
    bool ascending,
    ValueChanged<LibraryColumn> onSort, {
    bool music = false,
    bool audiobooks = false,
    bool arrow = true,
  }) => [
    for (final column in columns)
      NativeMenuItem(
        label: [
          libraryColumnLabel(
            widget.localizations,
            column,
            music: music,
            audiobooks: audiobooks,
          ),
          if (arrow && column == sorted) ascending ? "▲" : "▼",
        ].join(" "),
        checked: column == sorted,
        onSelected: () => onSort(column),
      ),
  ];

  Widget _sortButton(
    List<LibraryColumn> columns,
    LibraryColumn? sorted,
    bool ascending,
    ValueChanged<LibraryColumn> onSort, {
    bool music = false,
    bool audiobooks = false,
  }) => _TouchButton(
    key: const ValueKey("library-sort"),
    colors: widget.colors,
    label: widget.localizations.sort,
    onTap: () => widget.onShowChoices?.call(
      _sortChoices(
        columns,
        sorted,
        ascending,
        onSort,
        music: music,
        audiobooks: audiobooks,
      ),
    ),
  );

  /// By touch: the buttons beside the layout buttons of the source shown.
  List<Widget> _tools(Widget sort) => [
    if (widget.onShowChoices != null) sort,
  ];

  int _ratingOf(TrackTags track) =>
      widget.ratings?.ratingOf(track.path) ?? track.rating ?? 0;

  /// Sorts by [column]; again on the same column reverses the order.
  void _sortBy(LibraryColumn column) => setState(() {
    if (_sortColumn == column) {
      _sortAscending = !_sortAscending;
    } else {
      _sortColumn = column;
      // Dates and numbers start with the newest, text with A.
      _sortAscending =
          column == LibraryColumn.title ||
          column == LibraryColumn.album ||
          column == LibraryColumn.length;
      if (column == LibraryColumn.progress || column == LibraryColumn.rating) {
        _sortAscending = false;
      }
    }
    _remember();
  });

  void _setHideWatched(bool hide) => setState(() {
    _hideWatched = hide;
    _selected = {};
    _remember();
  });

  void _setVideoSort(VideoSort sort) => setState(() {
    _videoSort = sort;
    _remember();
  });

  void _setVideoFilter(VideoFilter filter) => setState(() {
    _videoFilter = filter;
    _selected = {};
    _remember();
  });

  /// Sorts the music by [column]; again on the same column reverses it.
  void _sortMusicBy(LibraryColumn column) => setState(() {
    if (_musicSortColumn == column) {
      _musicSortAscending = !_musicSortAscending;
    } else {
      _musicSortColumn = column;
      // The best rated first.
      _musicSortAscending = column != LibraryColumn.rating;
    }
    _remember();
  });

  /// Sorts the parts of audiobooks by [column]; again on the same column
  /// reverses it.
  void _sortBooksBy(LibraryColumn column) => setState(() {
    if (_bookSortColumn == column) {
      _bookSortAscending = !_bookSortAscending;
    } else {
      _bookSortColumn = column;
      _bookSortAscending = column != LibraryColumn.rating;
    }
    _remember();
  });

  /// Moves the column [moved] to where [target] is, among the columns of
  /// music, of audiobooks or of episodes.
  void _moveColumn(
    LibraryColumn moved,
    LibraryColumn target, {
    bool music = false,
    bool books = false,
    bool movies = false,
    bool shows = false,
  }) {
    if (moved == target) return;
    setState(() {
      final was = movies
          ? _movieColumns
          : shows
          ? _showColumns
          : music
          ? _musicColumns
          : books
          ? _bookColumns
          : _columns;
      final order = [...was]..remove(moved);
      order.insert(
        order.indexOf(target) +
            (was.indexOf(moved) < was.indexOf(target) ? 1 : 0),
        moved,
      );
      if (movies) {
        _movieColumns = order;
      } else if (shows) {
        _showColumns = order;
      } else if (music) {
        _musicColumns = order;
      } else if (books) {
        _bookColumns = order;
      } else {
        _columns = order;
      }
      _remember();
    });
  }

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

  /// Picks the album [title] among the [titles] listed, leaving the artists
  /// picked as they are (the albums panel is beside the artists, not under
  /// them).
  void _pickAlbumOnly(String title, List<String> titles) => setState(() {
    _albums = _pick(titles, title, _albumAnchor, _albums);
    if (!_ranged) _albumAnchor = title;
    _selected = {};
    _remember();
  });

  /// The tracks the row [name] of the split panel [panel] stands for (all the
  /// panel lists, when [name] is empty), among [all]: those of the artist or
  /// author, series or book, within what the panels before it have picked.
  List<String> _groupPaths(String panel, String name, List<TrackTags> all) {
    bool byAuthor(TrackTags t) =>
        _artists.isEmpty || _artists.contains(t.artist);
    bool bySeries(TrackTags t) => _series.isEmpty || _series.contains(t.series);
    bool named(String? value) => name.isEmpty || value == name;
    final matches = switch (panel) {
      "artists" ||
      "authors" => (TrackTags t) => t.artist != null && named(t.artist),
      "albums" =>
        (
          TrackTags t,
        ) => t.album != null && named(t.album) && byAuthor(t),
      "series" =>
        (
          TrackTags t,
        ) => t.series != null && named(t.series) && byAuthor(t),
      "books" =>
        (
          TrackTags t,
        ) => t.album != null && named(t.album) && byAuthor(t) && bySeries(t),
      _ => (TrackTags t) => false,
    };
    return [
      for (final track in all)
        if (matches(track)) track.path,
    ];
  }

  /// The tiles of the cover grid for [all]: an album of music, a book, a
  /// podcast or a show, or a movie by itself. [paths] are the tracks as
  /// listed, which the arrow keys move through.
  List<CoverItem> _coverItems(
    List<TrackTags> all,
    List<String> paths, {
    required bool books,
    required bool podcasts,
    required bool movies,
    required bool shows,
  }) {
    final l = widget.localizations;
    if (movies) {
      return [
        for (final track in all)
          CoverItem(
            key: track.path,
            title: track.title ?? _TrackItem.label(track),
            subtitle: "${track.year ?? ""}",
            badge: (track.progress ?? 0) >= 1 ? "✓" : null,
            coverPath: track.path,
            picked: _selected.contains(track.path),
            onTap: () => _selectTrack(track.path, paths),
            onPlay: () => widget.onPlay([track.path]),
            onMenu: () => _trackMenu(track.path, paths),
          ),
      ];
    }
    // Groups, in the order the tracks list them.
    final groups = <String, List<TrackTags>>{};
    String name(TrackTags t) => shows
        ? (t.artist ?? "")
        : (t.album ?? (books || podcasts ? "" : t.artist ?? ""));
    for (final track in all) {
      final key = podcasts || books || shows
          ? name(track)
          : "${track.artist}\u0000${track.album}";
      (groups[key] ??= []).add(track);
    }
    final titles = [
      for (final group in groups.values) name(group.first),
    ];
    final counts = podcasts && !books
        ? _episodeCounts(all, _source?.completion ?? const PodcastCompletion())
        : const <String, ({int total, int unplayed})>{};
    return [
      for (final entry in groups.entries)
        () {
          final group = entry.value;
          final first = group.first;
          final title = name(first);
          final groupPaths = [for (final t in group) t.path];
          final bool picked;
          final VoidCallback tap;
          final String subtitle;
          if (shows) {
            picked = _artists.contains(first.artist);
            tap = () => _pickArtist(title, titles);
            subtitle = l.mlSeasonCount(
              {
                for (final t in group) t.album,
              }.length,
            );
          } else if (books) {
            picked = _albums.contains(first.album);
            tap = () => _pickAlbumOnly(title, titles);
            subtitle = first.artist ?? "";
          } else if (podcasts) {
            picked = _albums.contains(first.album);
            tap = () => _pickAlbum(null, title, titles);
            final count = counts[title];
            subtitle = count == null
                ? ""
                : "${count.unplayed} (${count.total})";
          } else {
            picked =
                _albums.contains(first.album) &&
                (_artists.isEmpty || _artists.contains(first.artist));
            tap = () => _pickAlbum(first.artist, first.album ?? "", titles);
            subtitle = first.artist ?? "";
          }
          return CoverItem(
            key: entry.key,
            title: title,
            subtitle: subtitle,
            coverPath: first.path,
            picked: picked,
            onTap: tap,
            onPlay: () => widget.onPlay(groupPaths),
            onMenu: () {
              if (!picked) tap();
              widget.onContextMenu(groupPaths);
            },
          );
        }(),
    ];
  }

  /// The groups of [all] by what [key] says (those without it left out), in
  /// the order they first come.
  Map<String, List<TrackTags>> _groupsBy(
    List<TrackTags> all,
    String? Function(TrackTags track) key,
  ) {
    final groups = <String, List<TrackTags>>{};
    for (final track in all) {
      final name = key(track);
      if (name != null) (groups[name] ??= []).add(track);
    }
    return groups;
  }

  /// The tiles of the shows, or of the artists, of [all]: the picture of a
  /// show or an artist, which the first of their tracks knows.
  List<CoverItem> _artistTiles(List<TrackTags> all, {required bool shows}) {
    final l = widget.localizations;
    final groups = _groupsBy(all, (t) => t.artist);
    final names = groups.keys.toList();
    final dates = shows ? _showDates(all, _videoSort) : null;
    if (dates != null && _videoSort != VideoSort.name) {
      names.sort((a, b) {
        final x = dates[a];
        final y = dates[b];
        if (x == null && y == null) return 0;
        if (x == null) return 1;
        if (y == null) return -1;
        return y.compareTo(x);
      });
    }
    return [
      for (final name in names)
        () {
          final group = groups[name]!;
          final first = group.first;
          final count = {for (final t in group) t.album}.length;
          final watched = shows && group.every((t) => (t.progress ?? 0) >= 1);
          void tap() {
            _pickArtist(name, names);
            _browsePage.advance();
          }

          final picked = _artists.contains(name);
          return CoverItem(
            key: "artist:$name",
            title: name,
            subtitle: shows ? l.mlSeasonCount(count) : l.mlAlbumCount(count),
            badge: watched ? "✓" : null,
            coverPath: first.path,
            imageUrl: shows ? first.showImageUrl : first.artistImageUrl,
            picked: picked,
            onTap: tap,
            onPlay: () => widget.onPlay([for (final t in group) t.path]),
            onMenu: () {
              if (!picked) tap();
              widget.onContextMenu([for (final t in group) t.path]);
            },
          );
        }(),
    ];
  }

  /// The tiles of the seasons, or of the albums, of [all] that belong to
  /// the shows or artists picked.
  List<CoverItem> _albumTiles(List<TrackTags> all, {required bool shows}) {
    final l = widget.localizations;
    final here = [
      for (final t in all)
        if (_artists.isEmpty || _artists.contains(t.artist)) t,
    ];
    final groups = <String, List<TrackTags>>{};
    for (final t in here) {
      if (t.album == null) continue;
      (groups["${t.artist}\u0000${t.album}"] ??= []).add(t);
    }
    final titles = {for (final g in groups.values) g.first.album!}.toList();
    return [
      for (final entry in groups.entries)
        () {
          final group = entry.value;
          final first = group.first;
          final title = first.album!;
          final watched = shows && group.every((t) => (t.progress ?? 0) >= 1);
          void tap() {
            _pickAlbumOnly(title, titles);
            _browsePage.advance();
          }

          final picked = _albums.contains(title);
          return CoverItem(
            key: "album:${entry.key}",
            title: title,
            subtitle: shows
                ? "${l.mlColumnEpisodes}: ${group.length}"
                : first.artist ?? "",
            badge: watched ? "✓" : null,
            coverPath: first.path,
            imageUrl: shows ? first.seasonImageUrl : null,
            picked: picked,
            onTap: tap,
            onPlay: () => widget.onPlay([for (final t in group) t.path]),
            onMenu: () {
              if (!picked) tap();
              widget.onContextMenu([for (final t in group) t.path]);
            },
          );
        }(),
    ];
  }

  /// The tiles of the episodes in [tracks], each with its own picture.
  List<CoverItem> _episodeTiles(List<TrackTags> tracks, List<String> paths) => [
    for (final track in tracks)
      CoverItem(
        key: "episode:${track.path}",
        title: track.title ?? _TrackItem.label(track),
        subtitle: "S${track.discNumber ?? "?"}E${track.trackNumber ?? "?"}",
        badge: (track.progress ?? 0) >= 1 ? "✓" : null,
        coverPath: track.path,
        imageUrl: track.imageUrl,
        picked: _selected.contains(track.path),
        onTap: () => _selectTrack(track.path, paths),
        onPlay: () => widget.onPlay([track.path]),
        onMenu: () => _trackMenu(track.path, paths),
      ),
  ];

  /// Panels side by side with a bar between them, sharing the width as
  /// [flex] says.
  /// [pages] as swipeable pages under tabs, for a phone's width.
  Widget _paged(PlEditConfig colors, List<Widget> pages, List<String> labels) =>
      _BrowsePages(
        key: _browsePages,
        pager: _browsePage,
        colors: colors,
        pages: pages,
        labels: labels,
      );

  /// What the filter is on a page: what is picked, or [all].
  String _pickedOr(Set<String> picked, String all) =>
      picked.isEmpty ? all : picked.join(" · ");

  /// The grid of albums or seasons, or none when there is one or no album to
  /// pick from: the column would only be empty.
  Widget? _albumGrid(
    PlEditConfig colors, {
    required List<TrackTags> all,
    required bool shows,
    required String id,
    required double size,
  }) {
    final tiles = _albumTiles(all, shows: shows);
    if (tiles.length <= 1) return null;
    return _coverGrid(tiles, colors, id: id, tileWidth: size);
  }

  Widget _coverColumns(
    List<Widget?> all,
    PlEditConfig colors, {
    List<int>? flex,
    List<String>? labels,
  }) {
    // Without a pane (no albums), its flex and label go too.
    final panes = [for (final pane in all) ?pane];
    final kept = [
      for (final (i, pane) in all.indexed)
        if (pane != null) i,
    ];
    if (labels != null) {
      return _paged(colors, panes, [for (final i in kept) labels[i]]);
    }
    return _rowOf(colors, panes, [for (final i in kept) flex?[i] ?? 1]);
  }

  Widget _rowOf(PlEditConfig colors, List<Widget> panes, List<int> flex) => Row(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (i, pane) in panes.indexed) ...[
        if (i > 0)
          SizedBox(
            width: widget.touch ? _touchDividerWidth : _PaneDivider.width,
            child: Center(
              child: SizedBox(
                width: _dividerLine,
                child: ColoredBox(color: colors.normal.withAlpha(215)),
              ),
            ),
          ),
        Expanded(flex: flex[i], child: pane),
      ],
    ],
  );

  /// The grid of covers for [items], with the scroll and keys of its panel.
  Widget _coverGrid(
    List<CoverItem> items,
    PlEditConfig colors, {
    String id = "covers",
    double tileWidth = CoverGrid.defaultTileWidth,
  }) {
    _paneRows[id] = [
      for (final item in items) (selected: item.picked, pick: item.onTap),
    ];
    return _PaneFocus(
      key: _keyOf(id),
      id: id,
      focus: _focusPane,
      onFocus: _focusOn,
      colors: colors,
      child: CoverGrid(
        longPressMenu: widget.touch,
        items: items,
        colors: colors,
        controller: _scrollOf(id),
        loader: widget.coverLoader,
        provider: widget.coverProvider,
        tileWidth: tileWidth,
        scrollbar: (controller) => _ListScrollbar(
          skin: widget.skin,
          colors: colors,
          controller: controller,
        ),
      ),
    );
  }

  /// Opens the context menu for the tracks of a row of a panel.
  void _panelMenu(String panel, String name, List<TrackTags> all) {
    final paths = _groupPaths(panel, name, all);
    if (paths.isNotEmpty) widget.onContextMenu(paths);
  }

  /// A heading of the split panel [panel] was clicked.
  void _sortPanel(String panel, int column) => setState(() {
    _panelSorts = {
      ..._panelSorts,
      panel: (_panelSorts[panel] ?? _PanelSort.byName).click(column),
    };
    _remember();
  });

  /// The bar after panel [divider] of the [count] panels of the layout [key]
  /// was dragged by [moved] pixels of the [width] they share: that panel
  /// gets more, the next less, neither under its least width.
  void _resizePanels(
    String key,
    int count,
    int divider,
    double moved,
    double width,
    List<double> leasts,
  ) {
    if (width <= 0) return;
    final shares = [..._SplitPanels.sharesOf(_splitShares[key], count)];
    final pair = shares[divider] + shares[divider + 1];
    // Neither keeps less than its least (if both cannot, the split stays).
    final leastLeft = leasts[divider] / width;
    final leastRight = leasts[divider + 1] / width;
    if (leastLeft + leastRight > pair) return;
    final left = (shares[divider] + moved / width).clamp(
      leastLeft,
      pair - leastRight,
    );
    shares[divider] = left;
    shares[divider + 1] = pair - left;
    setState(() {
      _splitShares = {..._splitShares, key: shares};
      _remember();
    });
  }

  /// The bar of the split layout moved by [moved] of the height.
  void _moveSplit(double moved) => setState(() {
    _splitFraction = (_splitFraction + moved).clamp(0.1, 0.9);
    _remember();
  });

  /// Picks the series [name] among those [listed]: its books are listed.
  void _pickSeries(String name, List<String> listed) => setState(() {
    _series = _pick(listed, name, null, _series);
    _albums = {};
    _selected = {};
    _remember();
  });

  void _pickNoSeries() => setState(() {
    _series = {};
    _albums = {};
    _selected = {};
    _remember();
  });

  void _setBookLayout(MusicLayout layout) => setState(() {
    if (_source?.audiobooks ?? false) {
      _bookLayout = layout;
    } else {
      _podcastLayout = layout;
    }
    _carryPicks(books: true);
    _remember();
  });

  /// Makes the picks of the panels agree with the one item picked, so that a
  /// layout with other panels shows it: the artist (or author), series and
  /// album (book) of the one track selected, or of the one album picked.
  void _carryPicks({required bool books}) {
    final library = _source?.library;
    if (library == null) return;
    TrackTags? one;
    if (_selected.length == 1) {
      one = library.tagsOf(_selected.single);
    } else if (_albums.length == 1) {
      final album = _albums.single;
      one = library.tracks.where((t) => t.album == album).firstOrNull;
    } else if (_albums.isEmpty && _artists.length == 1) {
      return;
    }
    if (one == null) return;
    _artists = {?one.artist};
    _albums = {?one.album};
    if (books) _series = {?one.series};
    // The panels are built with this, then scrolled to what is picked.
    WidgetsBinding.instance.addPostFrameCallback((_) => _revealPicks());
  }

  /// Scrolls each panel to its first picked row, when that is out of view.
  void _revealPicks() {
    if (!mounted) return;
    for (final entry in _paneRows.entries) {
      final index = entry.value.indexWhere((row) => row.selected);
      final controller = _paneScrolls[entry.key];
      if (index < 0 || controller == null || !controller.hasClients) continue;
      final position = controller.position;
      final top = index * _rowHeight;
      final bottom = top + _rowHeight;
      if (top >= position.pixels &&
          bottom <= position.pixels + position.viewportDimension) {
        continue;
      }
      controller.jumpTo(
        (top - position.viewportDimension / 2 + _rowHeight / 2).clamp(
          0.0,
          position.maxScrollExtent,
        ),
      );
    }
  }

  void _pickNoAlbums() => setState(() {
    _albums = {};
    _selected = {};
    _remember();
  });

  void _pickCategory(String name, List<String> names) => setState(() {
    _categories = _pick(names, name, _artistAnchor, _categories);
    if (!_ranged) _artistAnchor = name;
    _selected = {};
  });

  void _pickList(String name, List<String> names) => setState(() {
    _lists = _pick(names, name, _albumAnchor, _lists);
    if (!_ranged) _albumAnchor = name;
    _selected = {};
  });

  void _pickNoCategories() => setState(() {
    _categories = {};
    _selected = {};
  });

  void _pickNoLists() => setState(() {
    _lists = {};
    _selected = {};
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

  void _pickAll() => setState(() {
    _artists = {};
    _albums = {};
    _categories = {};
    _lists = {};
    _series = {};
    _selected = {};
    _remember();
  });

  void _pickArtist(String name, List<String> names) => setState(() {
    _artists = _pick(names, name, _artistAnchor, _artists);
    if (!_ranged) _artistAnchor = name;
    _albums = {};
    _series = {};
    _selected = {};
    _remember();
  });

  void _pickAlbum(String? artist, String title, List<String> titles) =>
      setState(() {
        _albums = _pick(titles, title, _albumAnchor, _albums);
        if (!_ranged) _albumAnchor = title;
        if (!_additive && !_ranged) _artists = <String>{?artist};
        _selected = {};
        _remember();
      });

  void _selectTrack(String path, List<String> paths) => setState(() {
    _selected = _pick(paths, path, _trackAnchor, _selected);
    if (!_ranged) _trackAnchor = path;
    _cursor = path;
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
                    final tracks = [
                      for (final item in playlist.items)
                        widget.library.tagsOf(item.location) ??
                            TrackTags(
                              item.location,
                              title: item.title,
                              duration: item.duration,
                            ),
                    ];
                    final paths = [
                      for (final item in playlist.items) item.location,
                    ];
                    _navPaths = paths;
                    _panes = const ["tracks"];
                    _focusPane = "tracks";
                    final shown = paths.toSet();
                    if (!shown.containsAll(_selected)) {
                      _selected = _selected.intersection(shown);
                    }
                    final target = _selected.isEmpty
                        ? paths
                        : [
                            for (final path in paths)
                              if (_selected.contains(path)) path,
                          ];
                    return frame(
                      Column(
                        children: [
                          Expanded(
                            child: _TrackList(
                              controller: _playlistScroll,
                              skin: widget.skin,
                              tracks: tracks,
                              colors: colors,
                              selected: _selected,
                              onSelect: (path) => _selectTrack(path, paths),
                              onPlay: (path) => widget.onPlay([path]),
                              onContextMenu: (path) {
                                final show = widget.onPlaylistTrackMenu;
                                if (!widget.touch || show == null) {
                                  widget.onPlaylistMenu?.call(playlist.id);
                                  return;
                                }
                                _trackMenu(
                                  path,
                                  paths,
                                  (picked) => show(playlist.id, [
                                    for (final (i, item)
                                        in playlist.items.indexed)
                                      if (_selected.contains(item.location)) i,
                                  ], picked),
                                );
                              },
                              playlistId: playlist.id,
                              onMove: (indices, to) => widget.onMoveInPlaylist
                                  ?.call(playlist.id, indices, to),
                            ),
                          ),
                          _StatusRow(
                            localizations: widget.localizations,
                            buttonBuilder: widget.buttonBuilder,
                            colors: colors,
                            status: Text(
                              _selected.isEmpty
                                  ? widget.localizations.mlTrackCount(
                                      tracks.length,
                                    )
                                  : widget.localizations.mlSelectedTrackCount(
                                      _selected.length,
                                    ),
                              maxLines: 1,
                              softWrap: false,
                              overflow: TextOverflow.ellipsis,
                            ),
                            playLabel: widget.localizations.play,
                            addLabel: widget.localizations.mlSavePlaylistButton,
                            onAdd: widget.onSavePlaylist ?? () {},
                            enqueueLabel: widget.localizations.mlEnqueue,
                            enabled: target.isNotEmpty,
                            selected: _selected.length,
                            onPlay: () => widget.onPlay(target),
                            onEnqueue: () => widget.onEnqueue(target),
                          ),
                        ],
                      ),
                    );
                  }
                  if (source?.playList case final list?) {
                    final rows = _statRows(list);
                    final paths = [
                      for (final row in rows)
                        if (row.location != null) row.location!,
                    ];
                    _navPaths = paths;
                    _panes = const ["tracks"];
                    _focusPane = "tracks";
                    final shown = paths.toSet();
                    if (!shown.containsAll(_selected)) {
                      _selected = _selected.intersection(shown);
                    }
                    final target = _selected.isEmpty
                        ? paths
                        : [
                            for (final path in paths)
                              if (_selected.contains(path)) path,
                          ];
                    final texts = widget.localizations;
                    return frame(
                      Column(
                        children: [
                          Expanded(
                            child: rows.isEmpty
                                ? Padding(
                                    padding: const EdgeInsets.all(6),
                                    child: Text(texts.mlStatsNothingPlayed),
                                  )
                                : _SkinList(
                                    skin: widget.skin,
                                    colors: colors,
                                    itemCount: rows.length,
                                    itemBuilder: (context, i) {
                                      final row = rows[i];
                                      final location = row.location;
                                      return _BrowserItem(
                                        colors: colors,
                                        row: _BrowserRow(
                                          "${i + 1}. ${row.label}",
                                          0,
                                          location != null &&
                                              _selected.contains(location),
                                          () => setState(
                                            () => _selected = location == null
                                                ? {}
                                                : {location},
                                          ),
                                          trailing: (
                                            strong: "",
                                            rest: texts.mlStatsPlays(
                                              row.plays,
                                            ),
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                          ),
                          _StatusRow(
                            localizations: widget.localizations,
                            buttonBuilder: widget.buttonBuilder,
                            colors: colors,
                            status: Text(
                              texts.mlTrackCount(rows.length),
                              maxLines: 1,
                              softWrap: false,
                              overflow: TextOverflow.ellipsis,
                            ),
                            playLabel: texts.play,
                            addLabel: texts.mlAddMediaButton,
                            onAdd: widget.onAddMedia,
                            enqueueLabel: texts.mlEnqueue,
                            enabled: target.isNotEmpty,
                            selected: _selected.length,
                            onPlay: () => widget.onPlay(target),
                            onEnqueue: () => widget.onEnqueue(target),
                          ),
                        ],
                      ),
                    );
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
                    return frame(
                      ListenableBuilder(
                        listenable: browsed,
                        builder: (context, _) {
                          final books = source?.audiobooks ?? false;
                          final completion =
                              source?.completion ?? const PodcastCompletion();
                          final everything = [
                            for (final t in browsed.search(
                              query: _query.text,
                            ))
                              if (!_hideListened ||
                                  !completion.isCompletedAt(
                                    t.progress ?? 0,
                                    t.duration,
                                  ))
                                t,
                          ];
                          // Audiobooks are also narrowed by author and
                          // series.
                          bool inBooks(TrackTags track) =>
                              !books ||
                              ((_artists.isEmpty ||
                                      _artists.contains(track.artist)) &&
                                  (_series.isEmpty ||
                                      _series.contains(track.series)));
                          final titles = books
                              ? {
                                  for (final track in everything)
                                    if (inBooks(track) && track.album != null)
                                      track.album!,
                                }.toList()
                              : browsed.albums();
                          final known = titles.toSet();
                          if (!known.containsAll(_albums)) {
                            _albums = _albums.intersection(known);
                            _selected = {};
                          }
                          final listed = [
                            for (final track in everything)
                              if (inBooks(track) &&
                                  (_albums.isEmpty ||
                                      _albums.contains(track.album)))
                                track,
                          ];
                          // Several books: the Book column first and the
                          // parts grouped by it, unless sorted otherwise.
                          final severalBooks =
                              titles.length > 1 && _albums.length != 1;
                          final bookSort = _bookSortColumn;
                          final tracks = !books
                              ? LibraryColumn.sorted(
                                  listed,
                                  _sortColumn,
                                  _sortAscending,
                                  ratingOf: _ratingOf,
                                )
                              : bookSort == null
                              ? LibraryColumn.sortedByBook(listed)
                              : LibraryColumn.sorted(
                                  listed,
                                  bookSort,
                                  _bookSortAscending,
                                  ratingOf: _ratingOf,
                                );
                          final bookPanels =
                              books && _bookLayout == MusicLayout.split
                              ? _bookPanels(
                                  widget.localizations,
                                  _BookStats.of(
                                    everything,
                                    _artists,
                                    _series,
                                  ),
                                  onMenu: (panel, name) =>
                                      _panelMenu(panel, name, everything),
                                  sorts: _panelSorts,
                                  onSort: _sortPanel,
                                  authors: _artists,
                                  series: _series,
                                  books: _albums,
                                  onAll: _pickAll,
                                  onAuthor: _pickArtist,
                                  onAllSeries: _pickNoSeries,
                                  onSeries: _pickSeries,
                                  onAllBooks: _pickNoAlbums,
                                  onBook: _pickAlbumOnly,
                                )
                              : null;
                          // The panels the arrow keys move between, and
                          // what each lists.
                          _panes = bookPanels != null
                              ? const [
                                  "authors",
                                  "series",
                                  "books",
                                  "tracks",
                                ]
                              : titles.length > 1
                              ? const ["list", "tracks"]
                              : const ["tracks"];
                          _paneRows = {
                            for (final panel
                                in bookPanels ?? const <_PanelSpec>[])
                              panel.id: [
                                for (final row in panel.rows)
                                  (selected: row.selected, pick: row.onTap),
                              ],
                          };
                          if (!_panes.contains(_focusPane)) {
                            _focusPane = "tracks";
                          }
                          final paths = [for (final t in tracks) t.path];
                          _navPaths = paths;
                          final shown = paths.toSet();
                          if (!shown.containsAll(_selected)) {
                            _selected = _selected.intersection(shown);
                          }
                          final target = _selected.isEmpty
                              ? paths
                              : [
                                  for (final path in paths)
                                    if (_selected.contains(path)) path,
                                ];
                          return Column(
                            children: [
                              _SearchRow(
                                controller: _query,
                                focusNode: _queryFocus,
                                colors: colors,
                                label: widget.localizations.mlSearch,
                                clearLabel:
                                    widget.localizations.mlTouchClearSearch,
                                short: outer.maxHeight < _touchShortBelow,
                                compact: widget.sourcesOnTop,
                                localizations: widget.localizations,
                                sortChoices: widget.onShowChoices == null
                                    ? const []
                                    : _sortChoices(
                                        books ? _bookColumns : _columns,
                                        books ? _bookSortColumn : _sortColumn,
                                        books
                                            ? _bookSortAscending
                                            : _sortAscending,
                                        books ? _sortBooksBy : _sortBy,
                                        audiobooks: books,
                                        arrow: false,
                                      ),
                                sortAscending: books
                                    ? _bookSortAscending
                                    : _sortAscending,
                                onFlipSort: () => setState(() {
                                  if (books) {
                                    _bookSortAscending = !_bookSortAscending;
                                  } else {
                                    _sortAscending = !_sortAscending;
                                  }
                                  _remember();
                                }),
                                toggles: [
                                  _ViewToggle(
                                    label: widget.localizations.mlHideListened,
                                    value: _hideListened,
                                    onChanged: (hide) => setState(() {
                                      _hideListened = hide;
                                      _selected = {};
                                      _remember();
                                    }),
                                  ),
                                ],
                                tools: _tools(
                                  _sortButton(
                                    books ? _bookColumns : _columns,
                                    books ? _bookSortColumn : _sortColumn,
                                    books ? _bookSortAscending : _sortAscending,
                                    books ? _sortBooksBy : _sortBy,
                                    audiobooks: books,
                                  ),
                                ),
                                trailing: _VideoControls(
                                  colors: colors,
                                  localizations: widget.localizations,
                                  sort: _videoSort,
                                  filter: _videoFilter,
                                  shows: false,
                                  onSort: (_) {},
                                  onFilter: (_) {},
                                  onlyHide: true,
                                  hide: _hideListened,
                                  hideLabel:
                                      widget.localizations.mlHideListened,
                                  hideTip:
                                      widget.localizations.mlHideListenedTip,
                                  onHide: (hide) => setState(() {
                                    _hideListened = hide;
                                    _selected = {};
                                    _remember();
                                  }),
                                ),
                                leading: _LayoutButtons(
                                  colors: colors,
                                  localizations: widget.localizations,
                                  layout: books ? _bookLayout : _podcastLayout,
                                  layouts: books
                                      ? const [
                                          MusicLayout.tracks,
                                          MusicLayout.browser,
                                          MusicLayout.split,
                                          MusicLayout.covers,
                                        ]
                                      : const [
                                          MusicLayout.tracks,
                                          MusicLayout.browser,
                                          MusicLayout.covers,
                                        ],
                                  kind: books
                                      ? _LayoutKind.books
                                      : _LayoutKind.podcasts,
                                  coverSize: _coverSize(
                                    books ? "books" : "podcasts",
                                    CoverGrid.defaultTileWidth,
                                  ),
                                  onCoverSize: (size) => _setCoverSize(
                                    books ? "books" : "podcasts",
                                    size,
                                  ),
                                  onLayout: _setBookLayout,
                                ),
                              ),
                              Expanded(
                                child: _PodcastBrowser(
                                  panels: bookPanels,
                                  cover:
                                      (books ? _bookLayout : _podcastLayout) ==
                                          MusicLayout.covers
                                      ? _coverGrid(
                                          _coverItems(
                                            [
                                              for (final t in everything)
                                                if (inBooks(t)) t,
                                            ],
                                            paths,
                                            books: books,
                                            podcasts: true,
                                            movies: false,
                                            shows: false,
                                          ),
                                          colors,
                                          tileWidth: _coverSize(
                                            books ? "books" : "podcasts",
                                            CoverGrid.defaultTileWidth,
                                          ),
                                        )
                                      : null,
                                  focus: _focusPane,
                                  onFocus: _focusOn,
                                  scrollOf: _scrollOf,
                                  keyOf: _keyOf,
                                  onListRows: (rows) => _paneRows["list"] = [
                                    for (final row in rows)
                                      (
                                        selected: row.selected,
                                        pick: row.onTap,
                                      ),
                                  ],
                                  onGroupMenu: (podcast) =>
                                      widget.onContextMenu([
                                        for (final t in everything)
                                          if (inBooks(t) &&
                                              (podcast == null ||
                                                  t.album == podcast))
                                            t.path,
                                      ]),
                                  splitFraction: _splitFraction,
                                  onSplitMoved: _moveSplit,
                                  splitWeights: _splitShares["books"],
                                  onSplitWeights:
                                      (divider, moved, width, leasts) =>
                                          _resizePanels(
                                            "books",
                                            3,
                                            divider,
                                            moved,
                                            width,
                                            leasts,
                                          ),
                                  skin: widget.skin,
                                  colors: colors,
                                  localizations: widget.localizations,
                                  audiobooks: source?.audiobooks ?? false,
                                  episodesOnly:
                                      (books ? _bookLayout : _podcastLayout) ==
                                      MusicLayout.tracks,
                                  podcasts: titles,
                                  counts: _episodeCounts(
                                    browsed.tracks,
                                    source?.completion ??
                                        const PodcastCompletion(),
                                  ),
                                  picked: _albums,
                                  onAll: _pickAll,
                                  onPodcast: (title) =>
                                      _pickAlbum(null, title, titles),
                                  tracks: tracks,
                                  selected: _selected,
                                  onSelect: (path) => _selectTrack(path, paths),
                                  onPlay: (path) => widget.onPlay([path]),
                                  onContextMenu: (path) =>
                                      _trackMenu(path, paths),
                                  sortColumn: !books
                                      ? _sortColumn
                                      : _bookSortColumn ??
                                            (severalBooks
                                                ? LibraryColumn.album
                                                : null),
                                  sortAscending: books
                                      ? _bookSortAscending
                                      : _sortAscending,
                                  onSort: books ? _sortBooksBy : _sortBy,
                                  columns: books ? _bookColumns : _columns,
                                  onMoveColumn: (moved, target) => _moveColumn(
                                    moved,
                                    target,
                                    books: books,
                                  ),
                                  widths: _widths,
                                  onResizeColumn: _resizeColumn,
                                  onResetColumn: _resetColumn,
                                  coverCollapsed: _coverCollapsed,
                                  onToggleCover: _toggleCover,
                                  detailsExtra: _detailsExtra,
                                  onGrowDetails: _growDetails,
                                  tableKey: _podcastTable,
                                  onOpenArtwork: widget.onOpenArtwork,
                                  onPlayAt: widget.onPlayAt,
                                  coverProvider: widget.coverProvider,
                                  scanning: browsed.scanning,
                                  empty: browsed.isEmpty,
                                  emptyText: _emptyText(source),
                                ),
                              ),
                              _StatusRow(
                                localizations: widget.localizations,
                                buttonBuilder: widget.buttonBuilder,
                                colors: colors,
                                status: browsed.scanning
                                    ? ScanningText(
                                        localizations: widget.localizations,
                                        count: browsed.scanned,
                                      )
                                    : Text(
                                        _selected.isEmpty
                                            ? widget.localizations.mlTrackCount(
                                                tracks.length,
                                              )
                                            : widget.localizations
                                                  .mlSelectedTrackCount(
                                                    _selected.length,
                                                  ),
                                        maxLines: 1,
                                        softWrap: false,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                playLabel: widget.localizations.play,
                                addLabel: widget.localizations.mlAddMediaButton,
                                onAdd: widget.onAddMedia,
                                enqueueLabel: widget.localizations.mlEnqueue,
                                enabled: target.isNotEmpty,
                                selected: _selected.length,
                                onPlay: () => widget.onPlay(target),
                                onEnqueue: () => widget.onEnqueue(target),
                              ),
                            ],
                          );
                        },
                      ),
                    );
                  }
                  return frame(
                    ListenableBuilder(
                      listenable: browsed,
                      builder: (context, _) {
                        final library = browsed;
                        // Movies are a plain list; the rest, as chosen.
                        final video = source?.shows ?? false;
                        // Shows have no albums to drill through: their list.
                        final layout = (source?.movies ?? false)
                            ? _movieLayout
                            : video && _musicLayout == MusicLayout.drill
                            ? MusicLayout.browser
                            : _musicLayout;
                        final isMovies = source?.movies ?? false;
                        // Tags edited since may have renamed what is picked away: back
                        // to everything, rather than an empty list.
                        final known = library.artists.toSet();
                        if (!known.containsAll(_artists)) {
                          _artists = _artists.intersection(known);
                          _selected = {};
                        }
                        final albumsHere = <String>{
                          for (final artist
                              in _artists.isEmpty
                                  ? <String?>[null]
                                  : _artists.toList())
                            ...library.albums(artist: artist),
                        };
                        if (!albumsHere.containsAll(_albums)) {
                          _albums = _albums.intersection(albumsHere);
                          _selected = {};
                        }
                        final everything = isMovies || video
                            ? _filterVideos(
                                [
                                  for (final t in library.search(
                                    query: _query.text,
                                  ))
                                    if (!_hideWatched || (t.progress ?? 0) < 1)
                                      t,
                                ],
                                _videoFilter,
                                shows: video,
                              )
                            : library.search(query: _query.text);
                        final inLists = {
                          for (final name in _lists) ...?source?.lists[name],
                        };
                        final unsorted = [
                          for (final track in everything)
                            if ((_artists.isEmpty ||
                                    _artists.contains(track.artist)) &&
                                (_albums.isEmpty ||
                                    _albums.contains(track.album)) &&
                                (!isMovies ||
                                    ((_categories.isEmpty ||
                                            track.genres.any(
                                              _categories.contains,
                                            )) &&
                                        (_lists.isEmpty ||
                                            inLists.contains(track.path)))))
                              track,
                        ];
                        // Sorted as the headings say, else as the library has them.
                        final sortedBy = _musicSortColumn;
                        final byDate =
                            (isMovies || video) && _videoSort != VideoSort.name;
                        final sortedTracks = sortedBy == null
                            ? unsorted
                            : LibraryColumn.sorted(
                                unsorted,
                                sortedBy,
                                _musicSortAscending,
                                ratingOf: _ratingOf,
                              );
                        // Movies the most recent first when asked; a
                        // show's episodes stay in their order, the shows
                        // follow the date of their latest episode.
                        final dates = video
                            ? _showDates(unsorted, _videoSort)
                            : const <String, DateTime?>{};
                        DateTime? dateOf(TrackTags t) =>
                            video ? dates[t.artist] : _videoDate(t, _videoSort);
                        final tracks = !byDate
                            ? sortedTracks
                            : ([...sortedTracks]..sort((a, b) {
                                final x = dateOf(a);
                                final y = dateOf(b);
                                if (x == null && y == null) return 0;
                                if (x == null) return 1;
                                if (y == null) return -1;
                                return y.compareTo(x);
                              }));
                        // While scanning: the progress, or the question after Escape.
                        final Widget scanStatus = _cancelPrompt != null
                            ? Text(
                                widget.localizations.mlCancelPrompt,
                                maxLines: 1,
                                softWrap: false,
                                overflow: TextOverflow.ellipsis,
                              )
                            : ScanningText(
                                localizations: widget.localizations,
                                count: library.scanned,
                              );
                        final paths = [for (final t in tracks) t.path];
                        _navPaths = paths;
                        // Selected tracks that a new search hid are not selected.
                        final shown = paths.toSet();
                        if (!shown.containsAll(_selected)) {
                          _selected = _selected.intersection(shown);
                        }
                        final target = _selected.isEmpty
                            ? paths
                            : [
                                for (final path in paths)
                                  if (_selected.contains(path)) path,
                              ];
                        if (compact) {
                          final l = widget.localizations;
                          String? musicLabel(LibraryColumn c) => switch (c) {
                            LibraryColumn.artist => l.mlColumnArtist,
                            LibraryColumn.album => l.mlColumnAlbum,
                            LibraryColumn.number => l.mlColumnNumber,
                            LibraryColumn.title => l.mlColumnTitle,
                            LibraryColumn.length => l.mlColumnLength,
                            LibraryColumn.genre => l.mlColumnGenre,
                            LibraryColumn.rating => l.mlColumnRating,
                            _ => null,
                          };
                          _panes = const ["tracks"];
                          _paneRows = {};
                          _focusPane = "tracks";
                          final entries = isMovies || video
                              ? <_MenuEntry>[
                                  for (final sort in VideoSort.values)
                                    _MenuEntry(
                                      label: switch (sort) {
                                        VideoSort.name => l.mlVideoSortName,
                                        VideoSort.watched =>
                                          l.mlVideoSortWatched,
                                        VideoSort.aired => l.mlVideoSortAired,
                                        VideoSort.added => l.mlVideoSortAdded,
                                      },
                                      active: _videoSort == sort,
                                      onTap: () => _setVideoSort(sort),
                                    ),
                                  const _MenuEntry(
                                    label: "",
                                    active: false,
                                  ),
                                  for (final filter in VideoFilter.values)
                                    _MenuEntry(
                                      label: switch (filter) {
                                        VideoFilter.all => l.mlVideoFilterAll,
                                        VideoFilter.watching =>
                                          video
                                              ? l.mlVideoFilterWatching
                                              : l.mlVideoFilterInProgress,
                                        VideoFilter.unwatched =>
                                          l.mlVideoFilterUnwatched,
                                      },
                                      active: _videoFilter == filter,
                                      onTap: () => _setVideoFilter(filter),
                                    ),
                                  const _MenuEntry(
                                    label: "",
                                    active: false,
                                  ),
                                  _MenuEntry(
                                    label: l.mlHideWatched,
                                    active: _hideWatched,
                                    onTap: () => _setHideWatched(!_hideWatched),
                                  ),
                                ]
                              : <_MenuEntry>[
                                  for (final column in LibraryColumn.music)
                                    if (musicLabel(column) case final name?)
                                      _MenuEntry(
                                        label: name,
                                        active: _musicSortColumn == column,
                                        // The arrow says which way the
                                        // column is sorted; choosing it
                                        // again reverses it.
                                        ascending: _musicSortAscending,
                                        onTap: () => _sortMusicBy(column),
                                      ),
                                ];
                          return Column(
                            children: [
                              _CompactBar(
                                controller: _query,
                                focusNode: _queryFocus,
                                colors: colors,
                                entries: entries,
                              ),
                              Expanded(
                                child: library.isEmpty
                                    ? Padding(
                                        padding: const EdgeInsets.all(6),
                                        child: Text(
                                          library.scanning
                                              ? l.mlTrackCount(0)
                                              : _emptyText(source),
                                        ),
                                      )
                                    : _TrackList(
                                        controller: _compactScroll,
                                        skin: widget.skin,
                                        tracks: tracks,
                                        colors: colors,
                                        selected: _selected,
                                        onSelect: (path) =>
                                            _selectTrack(path, paths),
                                        onPlay: (path) => widget.onPlay([path]),
                                        onContextMenu: (path) =>
                                            _trackMenu(path, paths),
                                      ),
                              ),
                            ],
                          );
                        }
                        return Column(
                          children: [
                            _SearchRow(
                              controller: _query,
                              focusNode: _queryFocus,
                              colors: colors,
                              label: widget.localizations.mlSearch,
                              clearLabel:
                                  widget.localizations.mlTouchClearSearch,
                              short: outer.maxHeight < _touchShortBelow,
                              compact: widget.sourcesOnTop,
                              localizations: widget.localizations,
                              sortChoices: widget.onShowChoices == null
                                  ? const []
                                  : _sortChoices(
                                      isMovies
                                          ? _movieColumns
                                          : video
                                          ? _showColumns
                                          : _musicColumns,
                                      _musicSortColumn,
                                      _musicSortAscending,
                                      _sortMusicBy,
                                      music: true,
                                      arrow: false,
                                    ),
                              sortAscending: _musicSortAscending,
                              onFlipSort: () => setState(() {
                                _musicSortAscending = !_musicSortAscending;
                                _remember();
                              }),
                              tools: _tools(
                                _sortButton(
                                  isMovies
                                      ? _movieColumns
                                      : video
                                      ? _showColumns
                                      : _musicColumns,
                                  _musicSortColumn,
                                  _musicSortAscending,
                                  _sortMusicBy,
                                  music: true,
                                ),
                              ),
                              trailing: isMovies || video
                                  ? _VideoControls(
                                      colors: colors,
                                      localizations: widget.localizations,
                                      sort: _videoSort,
                                      filter: _videoFilter,
                                      shows: video,
                                      hide: _hideWatched,
                                      hideLabel:
                                          widget.localizations.mlHideWatched,
                                      hideTip:
                                          widget.localizations.mlHideWatchedTip,
                                      onHide: _setHideWatched,
                                      onSort: _setVideoSort,
                                      onFilter: _setVideoFilter,
                                      onShowChoices: widget.onShowChoices,
                                    )
                                  : null,
                              leading: _LayoutButtons(
                                colors: colors,
                                localizations: widget.localizations,
                                layout: layout,
                                layouts: isMovies
                                    ? const [
                                        MusicLayout.tracks,
                                        MusicLayout.split,
                                        MusicLayout.covers,
                                      ]
                                    : video
                                    ? const [
                                        MusicLayout.tracks,
                                        MusicLayout.browser,
                                        MusicLayout.split,
                                        MusicLayout.covers,
                                      ]
                                    : MusicLayout.values,
                                kind: isMovies
                                    ? _LayoutKind.movies
                                    : video
                                    ? _LayoutKind.shows
                                    : _LayoutKind.music,
                                coverSize: _coverSize(
                                  isMovies
                                      ? "movies"
                                      : video
                                      ? "shows"
                                      : "music",
                                  isMovies ? CoverGrid.defaultTileWidth : 92,
                                ),
                                onCoverSize: (size) => _setCoverSize(
                                  isMovies
                                      ? "movies"
                                      : video
                                      ? "shows"
                                      : "music",
                                  size,
                                ),
                                onLayout: _setLayout,
                              ),
                            ),
                            Expanded(
                              child: LayoutBuilder(
                                builder: (context, constraints) {
                                  // Neither side gets narrower than the artists
                                  // pane starts out.
                                  final widest = max(
                                    _minPaneWidth,
                                    constraints.maxWidth -
                                        (widget.touch
                                            ? _touchDividerWidth
                                            : _PaneDivider.width) -
                                        _minPaneWidth,
                                  );
                                  final browserWidth = _browserWidth.clamp(
                                    _minPaneWidth,
                                    widest,
                                  );
                                  final Widget plainContent = library.isEmpty
                                      ? Padding(
                                          padding: const EdgeInsets.all(6),
                                          // The progress is in the status row.
                                          child: Text(
                                            library.scanning
                                                ? widget.localizations
                                                      .mlTrackCount(0)
                                                : _emptyText(source),
                                          ),
                                        )
                                      : _TrackTable(
                                          key: _musicTable,
                                          music: true,
                                          skin: widget.skin,
                                          colors: colors,
                                          localizations: widget.localizations,
                                          tracks: tracks,
                                          selected: _selected,
                                          onSelect: (path) =>
                                              _selectTrack(path, paths),
                                          onPlay: (path) =>
                                              widget.onPlay([path]),
                                          onContextMenu: (path) =>
                                              _trackMenu(path, paths),
                                          sortColumn: _musicSortColumn,
                                          sortAscending: _musicSortAscending,
                                          onSort: _sortMusicBy,
                                          columns: isMovies
                                              ? _movieColumns
                                              : video
                                              ? [
                                                  // One show or season
                                                  // needs no column
                                                  // to say which.
                                                  for (final c in _showColumns)
                                                    if (!(c ==
                                                                LibraryColumn
                                                                    .showName &&
                                                            _artists.length ==
                                                                1) &&
                                                        !(c ==
                                                                LibraryColumn
                                                                    .season &&
                                                            _albums.length ==
                                                                1))
                                                      c,
                                                ]
                                              : _musicColumns,
                                          widths: _widths,
                                          onMoveColumn: (moved, target) =>
                                              _moveColumn(
                                                moved,
                                                target,
                                                music: true,
                                                movies: isMovies,
                                                shows: video,
                                              ),
                                          onResizeColumn: _resizeColumn,
                                          onResetColumn: _resetColumn,
                                        );
                                  final Widget content = _PaneFocus(
                                    id: "tracks",
                                    focus: _focusPane,
                                    onFocus: _focusOn,
                                    colors: colors,
                                    child: plainContent,
                                  );
                                  final splitPanels =
                                      (layout == MusicLayout.split ||
                                              layout == MusicLayout.covers) &&
                                          isMovies
                                      ? _moviePanels(
                                          widget.localizations,
                                          everything,
                                          source?.lists ?? const {},
                                          sorts: _panelSorts,
                                          onSort: _sortPanel,
                                          categories: _categories,
                                          lists: _lists,
                                          onCategory: _pickCategory,
                                          onAllCategories: _pickNoCategories,
                                          onList: _pickList,
                                          onAllLists: _pickNoLists,
                                          onMenu: widget.onContextMenu,
                                        )
                                      : layout == MusicLayout.split
                                      ? _musicPanels(
                                          widget.localizations,
                                          _MusicStats.of(
                                            everything,
                                            _artists,
                                          ),
                                          onMenu: (panel, name) => _panelMenu(
                                            panel,
                                            name,
                                            everything,
                                          ),
                                          sorts: _panelSorts,
                                          onSort: _sortPanel,
                                          artists: _artists,
                                          albums: _albums,
                                          onAll: _pickAll,
                                          onArtist: _pickArtist,
                                          onAlbum: _pickAlbumOnly,
                                          onAllAlbums: _pickNoAlbums,
                                          shows: video,
                                          unwatchedShows: video
                                              ? _unwatched(
                                                  everything,
                                                  (t) => t.artist,
                                                )
                                              : null,
                                          unwatchedSeasons: video
                                              ? _unwatched(
                                                  everything,
                                                  (t) => t.album,
                                                  only: (t) =>
                                                      _artists.isEmpty ||
                                                      _artists.contains(
                                                        t.artist,
                                                      ),
                                                )
                                              : null,
                                          showDates:
                                              video &&
                                                  _videoSort != VideoSort.name
                                              ? dates
                                              : null,
                                        )
                                      : null;
                                  // The panels the arrow keys move between.
                                  // The drill-down's panels: the artists, the albums
                                  // of those picked (when there is more than one to
                                  // pick from) and the tracks.
                                  final drillArtists =
                                      layout == MusicLayout.drill
                                      ? library.artistsMatching(_query.text)
                                      : const <String>[];
                                  final drillAlbums =
                                      layout == MusicLayout.drill
                                      ? [
                                          if (_artists.isEmpty)
                                            ...library.albums(
                                              query: _query.text,
                                            )
                                          else
                                            for (final name in drillArtists)
                                              if (_artists.contains(name))
                                                ...library.albums(
                                                  artist: name,
                                                  query: _query.text,
                                                ),
                                        ]
                                      : const <String>[];
                                  final drillHasAlbums =
                                      drillAlbums.toSet().length > 1;
                                  _panes = switch (layout) {
                                    MusicLayout.tracks => const ["tracks"],
                                    MusicLayout.drill => [
                                      "artists",
                                      if (drillHasAlbums) "albums",
                                      "tracks",
                                    ],
                                    MusicLayout.browser => const [
                                      "browser",
                                      "tracks",
                                    ],
                                    MusicLayout.split =>
                                      isMovies
                                          ? const [
                                              "categories",
                                              "lists",
                                              "tracks",
                                            ]
                                          : const [
                                              "artists",
                                              "albums",
                                              "tracks",
                                            ],
                                    MusicLayout.covers =>
                                      isMovies
                                          ? const [
                                              "categories",
                                              "lists",
                                              "covers",
                                            ]
                                          : video
                                          ? const [
                                              "showCovers",
                                              "seasonCovers",
                                              "episodeCovers",
                                            ]
                                          : const [
                                              "artistCovers",
                                              "albumCovers",
                                              "tracks",
                                            ],
                                  };
                                  _paneRows = {
                                    for (final panel
                                        in splitPanels ?? const <_PanelSpec>[])
                                      panel.id: [
                                        for (final row in panel.rows)
                                          (
                                            selected: row.selected,
                                            pick: row.onTap,
                                          ),
                                      ],
                                  };
                                  if (!_panes.contains(_focusPane)) {
                                    _focusPane = _panes.contains("tracks")
                                        ? "tracks"
                                        : _panes.last;
                                  }
                                  List<String>? pagedLabels(
                                    String a,
                                    String b,
                                    String c,
                                  ) =>
                                      widget.sourcesOnTop &&
                                          constraints.maxWidth < _pagedBelow
                                      ? [a, b, c]
                                      : null;
                                  final Widget browserPane = _PaneFocus(
                                    key: _keyOf("browser"),
                                    id: "browser",
                                    focus: _focusPane,
                                    onFocus: _focusOn,
                                    colors: colors,
                                    child: _BrowserList(
                                      controller: _scrollOf(
                                        "browser",
                                      ),
                                      onRows: (rows) => _paneRows["browser"] = [
                                        for (final row in rows)
                                          (
                                            selected: row.selected,
                                            pick: row.onTap,
                                          ),
                                      ],
                                      skin: widget.skin,
                                      colors: colors,
                                      allArtists:
                                          widget.localizations.mlAllArtists,
                                      allAlbums:
                                          widget.localizations.mlAllAlbums,
                                      library: library,
                                      query: _query.text,
                                      artists: _artists,
                                      albums: _albums,
                                      onAll: () {
                                        _pickAll();
                                        _showTracks();
                                      },
                                      onArtist: (name, names) {
                                        _pickArtist(name, names);
                                        _showTracks();
                                      },
                                      onAlbum: (artist, title, titles) {
                                        _pickAlbum(artist, title, titles);
                                        _showTracks();
                                      },
                                      onArtistMenu: (artist) =>
                                          widget.onContextMenu([
                                            for (final t in everything)
                                              if (t.artist == artist) t.path,
                                          ]),
                                      onAlbumMenu:
                                          (
                                            artist,
                                            album,
                                          ) => widget.onContextMenu(
                                            [
                                              for (final t in everything)
                                                if (t.album == album &&
                                                    (artist == null ||
                                                        t.artist == artist))
                                                  t.path,
                                            ],
                                          ),
                                    ),
                                  );
                                  Widget drillPane(
                                    String id,
                                    List<_BrowserRow> rows,
                                  ) {
                                    _paneRows[id] = [
                                      for (final row in rows)
                                        (
                                          selected: row.selected,
                                          pick: row.onTap,
                                        ),
                                    ];
                                    return _PaneFocus(
                                      key: _keyOf(id),
                                      id: id,
                                      focus: _focusPane,
                                      onFocus: _focusOn,
                                      colors: colors,
                                      child: _SkinList(
                                        skin: widget.skin,
                                        colors: colors,
                                        controller: _scrollOf(id),
                                        itemCount: rows.length,
                                        itemBuilder: (context, i) =>
                                            _BrowserItem(
                                              row: rows[i],
                                              colors: colors,
                                            ),
                                      ),
                                    );
                                  }

                                  final Widget row = switch (layout) {
                                    MusicLayout.tracks => content,
                                    MusicLayout.drill => _coverColumns(
                                      [
                                        drillPane("artists", [
                                          _BrowserRow(
                                            widget.localizations.mlAllArtists,
                                            0,
                                            _artists.isEmpty,
                                            () {
                                              _pickAll();
                                              _showTracks();
                                            },
                                          ),
                                          for (final name in drillArtists)
                                            _BrowserRow(
                                              name,
                                              0,
                                              _artists.contains(name),
                                              () {
                                                _pickArtist(name, drillArtists);
                                                _browsePage.advance();
                                              },
                                              onSecondaryTap: () {
                                                if (!_artists.contains(name)) {
                                                  _pickArtist(
                                                    name,
                                                    drillArtists,
                                                  );
                                                }
                                                widget.onContextMenu([
                                                  for (final t in everything)
                                                    if (t.artist == name)
                                                      t.path,
                                                ]);
                                              },
                                            ),
                                        ]),
                                        if (drillHasAlbums)
                                          drillPane("albums", [
                                            _BrowserRow(
                                              widget.localizations.mlAllAlbums,
                                              0,
                                              _albums.isEmpty,
                                              () {
                                                _pickNoAlbums();
                                                _showTracks();
                                              },
                                            ),
                                            for (final title
                                                in drillAlbums.toSet())
                                              _BrowserRow(
                                                title,
                                                0,
                                                _albums.contains(title),
                                                () {
                                                  _pickAlbumOnly(
                                                    title,
                                                    drillAlbums,
                                                  );
                                                  _browsePage.advance();
                                                },
                                                onSecondaryTap: () {
                                                  if (!_albums.contains(
                                                    title,
                                                  )) {
                                                    _pickAlbumOnly(
                                                      title,
                                                      drillAlbums,
                                                    );
                                                  }
                                                  widget.onContextMenu([
                                                    for (final t in everything)
                                                      if (t.album == title &&
                                                          (_artists.isEmpty ||
                                                              _artists.contains(
                                                                t.artist,
                                                              )))
                                                        t.path,
                                                  ]);
                                                },
                                              ),
                                          ]),
                                        content,
                                      ],
                                      colors,
                                      flex: const [2, 2, 3],
                                      labels: pagedLabels(
                                        _pickedOr(
                                          _artists,
                                          widget.localizations.mlAllArtists,
                                        ),
                                        _pickedOr(
                                          _albums,
                                          widget.localizations.mlAllAlbums,
                                        ),
                                        widget.localizations.mlTrackCount(
                                          tracks.length,
                                        ),
                                      ),
                                    ),
                                    MusicLayout.covers when isMovies =>
                                      _SplitPanels(
                                        skin: widget.skin,
                                        colors: colors,
                                        panels: splitPanels!,
                                        weights: _splitShares["movies"],
                                        onWeights:
                                            (
                                              divider,
                                              moved,
                                              width,
                                              leasts,
                                            ) => _resizePanels(
                                              "movies",
                                              2,
                                              divider,
                                              moved,
                                              width,
                                              leasts,
                                            ),
                                        fraction: _splitFraction,
                                        onMoved: _moveSplit,
                                        focus: _focusPane,
                                        onFocus: _focusOn,
                                        scrollOf: _scrollOf,
                                        keyOf: _keyOf,
                                        bottom: _coverGrid(
                                          _coverItems(
                                            tracks,
                                            paths,
                                            books: false,
                                            podcasts: false,
                                            movies: true,
                                            shows: false,
                                          ),
                                          colors,
                                          tileWidth: _coverSize(
                                            "movies",
                                            CoverGrid.defaultTileWidth,
                                          ),
                                        ),
                                      ),
                                    MusicLayout.covers when video =>
                                      _coverColumns(
                                        [
                                          _coverGrid(
                                            _artistTiles(
                                              everything,
                                              shows: true,
                                            ),
                                            colors,
                                            id: "showCovers",
                                            tileWidth: _coverSize(
                                              "shows",
                                              92,
                                            ),
                                          ),
                                          ?_albumGrid(
                                            colors,
                                            all: everything,
                                            shows: true,
                                            id: "seasonCovers",
                                            size: _coverSize("shows", 92),
                                          ),
                                          _coverGrid(
                                            _episodeTiles(tracks, paths),
                                            colors,
                                            id: "episodeCovers",
                                            tileWidth: _coverSize(
                                              "shows",
                                              92,
                                            ),
                                          ),
                                        ],
                                        colors,
                                        labels: pagedLabels(
                                          _pickedOr(
                                            _artists,
                                            widget.localizations.mlColumnShow,
                                          ),
                                          _pickedOr(
                                            _albums,
                                            widget
                                                .localizations
                                                .mlColumnSeasons,
                                          ),
                                          widget.localizations.mlColumnEpisodes,
                                        ),
                                      ),
                                    MusicLayout.covers => _coverColumns(
                                      [
                                        _coverGrid(
                                          _artistTiles(
                                            everything,
                                            shows: false,
                                          ),
                                          colors,
                                          id: "artistCovers",
                                          tileWidth: _coverSize(
                                            "music",
                                            92,
                                          ),
                                        ),
                                        ?_albumGrid(
                                          colors,
                                          all: everything,
                                          shows: false,
                                          id: "albumCovers",
                                          size: _coverSize("music", 92),
                                        ),
                                        content,
                                      ],
                                      colors,
                                      flex: const [2, 2, 3],
                                      labels: pagedLabels(
                                        _pickedOr(
                                          _artists,
                                          widget.localizations.mlAllArtists,
                                        ),
                                        _pickedOr(
                                          _albums,
                                          widget.localizations.mlAllAlbums,
                                        ),
                                        widget.localizations.mlTrackCount(
                                          tracks.length,
                                        ),
                                      ),
                                    ),
                                    MusicLayout.browser =>
                                      widget.sourcesOnTop &&
                                              constraints.maxWidth < _pagedBelow
                                          ? _paged(
                                              colors,
                                              [browserPane, content],
                                              [
                                                _pickedOr(
                                                  {
                                                    ..._artists,
                                                    ..._albums,
                                                  },
                                                  widget
                                                      .localizations
                                                      .mlAllArtists,
                                                ),
                                                widget.localizations
                                                    .mlTrackCount(
                                                      tracks.length,
                                                    ),
                                              ],
                                            )
                                          : Row(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.stretch,
                                              children: [
                                                SizedBox(
                                                  width: browserWidth,
                                                  child: browserPane,
                                                ),
                                                _PaneDivider(
                                                  color: colors.normal
                                                      .withAlpha(
                                                        90,
                                                      ),
                                                  onDrag: (dx) => setState(() {
                                                    // From the width as it is now: several moves
                                                    // can arrive before the next build.
                                                    _browserWidth =
                                                        (_browserWidth.clamp(
                                                                  _minPaneWidth,
                                                                  widest,
                                                                ) +
                                                                dx)
                                                            .clamp(
                                                              _minPaneWidth,
                                                              widest,
                                                            );
                                                    _remember();
                                                  }),
                                                ),
                                                Expanded(child: content),
                                              ],
                                            ),
                                    MusicLayout.split => _SplitPanels(
                                      skin: widget.skin,
                                      colors: colors,
                                      panels: splitPanels!,
                                      weights:
                                          _splitShares[isMovies
                                              ? "movies"
                                              : "music"],
                                      onWeights:
                                          (divider, moved, width, leasts) =>
                                              _resizePanels(
                                                isMovies ? "movies" : "music",
                                                2,
                                                divider,
                                                moved,
                                                width,
                                                leasts,
                                              ),
                                      fraction: _splitFraction,
                                      onMoved: _moveSplit,
                                      focus: _focusPane,
                                      onFocus: _focusOn,
                                      scrollOf: _scrollOf,
                                      keyOf: _keyOf,
                                      bottom: content,
                                    ),
                                  };
                                  final details =
                                      library.isEmpty ||
                                          (widget.touch &&
                                              constraints.maxHeight <
                                                  _touchDetailsBelow)
                                      ? null
                                      : _musicDetails(tracks);
                                  if (details == null) return row;
                                  return Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      Expanded(child: row),
                                      _DetailsPanel(
                                        key: ValueKey(details.cover?.key),
                                        details: details,
                                        onSeek: null,
                                        colors: colors,
                                        label: widget.localizations.mlDetails,
                                        maxHeight: constraints.maxHeight / 2,
                                        totalMax: max(
                                          0,
                                          constraints.maxHeight * 0.6 - 21,
                                        ),
                                        collapsed: _coverCollapsed,
                                        extra: _detailsExtra,
                                        onGrow: _growDetails,
                                        onOpenArtwork:
                                            widget.onOpenArtwork == null
                                            ? null
                                            : (image) => widget.onOpenArtwork!(
                                                details.title,
                                                image,
                                              ),
                                        onToggle: _toggleCover,
                                      ),
                                    ],
                                  );
                                },
                              ),
                            ),
                            _StatusRow(
                              localizations: widget.localizations,
                              buttonBuilder: widget.buttonBuilder,
                              colors: colors,
                              status: library.scanning
                                  ? scanStatus
                                  : Text(
                                      _status(tracks),
                                      maxLines: 1,
                                      softWrap: false,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                              playLabel: widget.localizations.play,
                              addLabel: widget.localizations.mlAddMediaButton,
                              onAdd: widget.onAddMedia,
                              enqueueLabel: widget.localizations.mlEnqueue,
                              enabled: target.isNotEmpty,
                              selected: _selected.length,
                              onPlay: () => widget.onPlay(target),
                              onEnqueue: () => widget.onEnqueue(target),
                            ),
                          ],
                        );
                      },
                    ),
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
