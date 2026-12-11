part of "library_view.dart";

/// How the Media Library is sorted, laid out and filtered, and the widths the
/// user dragged things to: what it hands to the app to remember.
class _ViewSettings {
  /// The column the episodes of a podcast are sorted by, and the direction;
  /// newest first until a heading is clicked.
  LibraryColumn sortColumn = LibraryColumn.published;
  bool sortAscending = false;

  /// The episode columns, in the order they are shown.
  List<LibraryColumn> columns = LibraryColumn.values;

  /// How each split panel is sorted, by the panel's name, and how the width is
  /// shared among the panels of each split layout ("music", "books").
  Map<String, _PanelSort> panelSorts = {};
  Map<String, List<double>> splitShares = {};

  /// The columns of the parts of audiobooks, in order, and how they are sorted
  /// (null: by book, then part).
  List<LibraryColumn> bookColumns = LibraryColumn.book;
  LibraryColumn? bookSortColumn;
  bool bookSortAscending = true;

  /// The series picked among the audiobooks, and how they are laid out
  /// (split by default: authors, series and books above the parts).
  MusicLayout bookLayout = MusicLayout.split;
  MusicLayout movieLayout = MusicLayout.tracks;
  VideoSort videoSort = VideoSort.name;

  /// Whether what was watched (movies, shows) or listened to (podcasts,
  /// audiobooks) is left out.
  bool hideWatched = false;
  bool hideListened = false;

  /// How wide the covers are, by what is shown ("music", "books",
  /// "podcasts", "movies", "shows").
  Map<String, double> coverSizes = {};
  VideoFilter videoFilter = VideoFilter.all;
  MusicLayout podcastLayout = MusicLayout.browser;

  /// How music is laid out, and how much of the height the artist and album
  /// panels have in the split layout.
  MusicLayout musicLayout = MusicLayout.drill;
  double splitFraction = 0.4;

  /// The columns of music, in order, and how music is sorted (null: as the
  /// library has it).
  List<LibraryColumn> musicColumns = LibraryColumn.music;
  List<LibraryColumn> movieColumns = LibraryColumn.movies;
  List<LibraryColumn> showColumns = LibraryColumn.shows;
  LibraryColumn? musicSortColumn;
  bool musicSortAscending = true;

  /// The widths columns were dragged to; the others have their usual one.
  Map<LibraryColumn, double> columnWidths = {};

  /// The columns hidden, in every table.
  Set<LibraryColumn> hiddenColumns = {};

  /// Whether the cover under the podcasts is folded away.
  bool coverCollapsed = false;

  /// How much taller than its usual height the details panel was dragged.
  double detailsExtra = 0;

  /// The artists pane's width, dragged with the divider.
  double browserWidth = _LibraryViewState._minPaneWidth;
}
