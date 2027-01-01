import "dart:math";

import "package:flutter/services.dart";
import "package:flutter/widgets.dart";

import "library_view.dart";
import "library_view_podcast.dart";
import "library_view_split.dart";
import "library_view_toolbar.dart";

/// How the Media Library is sorted, laid out and filtered, and the widths the
/// user dragged things to: what it hands to the app to remember.
class ViewSettings {
  ViewSettings({required this.changed, required this.remember});

  /// Runs a change to the settings and draws again.
  final void Function(VoidCallback change) changed;

  /// Saves what the user left things at.
  final VoidCallback remember;

  /// The column the episodes of a podcast are sorted by, and the direction;
  /// newest first until a heading is clicked.
  LibraryColumn sortColumn = LibraryColumn.published;
  bool sortAscending = false;

  /// The episode columns, in the order they are shown.
  List<LibraryColumn> columns = LibraryColumn.values;

  /// How each split panel is sorted, by the panel's name, and how the width is
  /// shared among the panels of each split layout ("music", "books").
  Map<String, PanelSort> panelSorts = {};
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

  /// Whether videos without a poster show a frame of the video itself in
  /// their place, on a phone, which can read one from the video.
  bool videoThumbnails = false;

  /// How wide the covers are, by what is shown ("music", "books",
  /// "podcasts", "movies", "shows").
  Map<String, double> coverSizes = {};
  VideoFilter videoFilter = VideoFilter.all;
  MusicLayout podcastLayout = MusicLayout.browser;
  MusicLayout stationLayout = MusicLayout.tracks;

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
  double browserWidth = LibraryViewState.minPaneWidth;

  /// Sorts by [column]; again on the same column reverses the order.
  void sortBy(LibraryColumn column) => changed(() {
    if (sortColumn == column) {
      sortAscending = !sortAscending;
    } else {
      sortColumn = column;
      // Dates and numbers start with the newest, text with A.
      sortAscending =
          column == LibraryColumn.title ||
          column == LibraryColumn.album ||
          column == LibraryColumn.length;
      if (column == LibraryColumn.progress || column == LibraryColumn.rating) {
        sortAscending = false;
      }
    }
    remember();
  });

  /// Sorts the music by [column]; again on the same column reverses it.
  void sortMusicBy(LibraryColumn column) => changed(() {
    if (musicSortColumn == column) {
      musicSortAscending = !musicSortAscending;
    } else {
      musicSortColumn = column;
      // The best rated first.
      musicSortAscending = column != LibraryColumn.rating;
    }
    remember();
  });

  /// Sorts the parts of audiobooks by [column]; again on the same column
  /// reverses it.
  void sortBooksBy(LibraryColumn column) => changed(() {
    if (bookSortColumn == column) {
      bookSortAscending = !bookSortAscending;
    } else {
      bookSortColumn = column;
      bookSortAscending = column != LibraryColumn.rating;
    }
    remember();
  });

  /// Moves the column [moved] to where [target] is, among the columns of
  /// music, of audiobooks or of episodes.
  void moveColumn(
    LibraryColumn moved,
    LibraryColumn target, {
    bool music = false,
    bool books = false,
    bool movies = false,
    bool shows = false,
  }) {
    if (moved == target) return;
    changed(() {
      final was = movies
          ? movieColumns
          : shows
          ? showColumns
          : music
          ? musicColumns
          : books
          ? bookColumns
          : columns;
      final order = [...was]..remove(moved);
      order.insert(
        order.indexOf(target) +
            (was.indexOf(moved) < was.indexOf(target) ? 1 : 0),
        moved,
      );
      if (movies) {
        movieColumns = order;
      } else if (shows) {
        showColumns = order;
      } else if (music) {
        musicColumns = order;
      } else if (books) {
        bookColumns = order;
      } else {
        columns = order;
      }
      remember();
    });
  }

  /// A heading of the split panel [panel] was clicked.
  void sortPanel(String panel, int column) => changed(() {
    panelSorts = {
      ...panelSorts,
      panel: (panelSorts[panel] ?? PanelSort.byName).click(
        column,
      ),
    };
    remember();
  });

  /// The bar after panel [divider] of the [count] panels of the layout [key]
  /// was dragged by [moved] pixels of the [width] they share: that panel
  /// gets more, the next less, neither under its least width.
  void resizePanels(
    String key,
    int count,
    int divider,
    double moved,
    double width,
    List<double> leasts,
  ) {
    if (width <= 0) return;
    final shares = [
      ...SplitPanels.sharesOf(splitShares[key], count),
    ];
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
    changed(() {
      splitShares = {...splitShares, key: shares};
      remember();
    });
  }

  /// The bar of the split layout moved by [moved] of the height.
  void moveSplit(double moved) => changed(() {
    splitFraction = (splitFraction + moved).clamp(
      0.1,
      0.9,
    );
    remember();
  });

  void resizeColumn(LibraryColumn column, double width) => changed(() {
    columnWidths = {
      ...columnWidths,
      column: width.clamp(columnMinWidth, 800.0),
    };
    remember();
  });

  void resetColumn(LibraryColumn column) => changed(() {
    columnWidths = {...columnWidths}..remove(column);
    remember();
  });

  void setVideoSort(VideoSort sort) => changed(() {
    videoSort = sort;
    remember();
  });

  /// Makes the details panel [more] taller (less, when negative), never
  /// shorter than it usually is and never more than [most] taller.
  void growDetails(double more, double most) => changed(() {
    detailsExtra = (detailsExtra + more).clamp(
      0,
      max(0, most),
    );
    remember();
  });

  void toggleCover() => changed(() {
    coverCollapsed = !coverCollapsed;
    remember();
  });

  void setCoverSize(String kind, double size) => changed(() {
    coverSizes = {...coverSizes, kind: size};
    remember();
  });
}
