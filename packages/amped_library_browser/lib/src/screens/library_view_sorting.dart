part of "library_view.dart";

/// Sorting the lists, and moving, resizing and hiding their columns.
extension on _LibraryViewState {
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
  void _sortBy(LibraryColumn column) => _update(() {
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

  void _setHideWatched(bool hide) => _update(() {
    _hideWatched = hide;
    _picks.selected = {};
    _remember();
  });

  void _setVideoSort(VideoSort sort) => _update(() {
    _videoSort = sort;
    _remember();
  });

  void _setVideoFilter(VideoFilter filter) => _update(() {
    _videoFilter = filter;
    _picks.selected = {};
    _remember();
  });

  /// Sorts the music by [column]; again on the same column reverses it.
  void _sortMusicBy(LibraryColumn column) => _update(() {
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
  void _sortBooksBy(LibraryColumn column) => _update(() {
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
    _update(() {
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

  /// A heading of the split panel [panel] was clicked.
  void _sortPanel(String panel, int column) => _update(() {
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
    _update(() {
      _splitShares = {..._splitShares, key: shares};
      _remember();
    });
  }

  /// The bar of the split layout moved by [moved] of the height.
  void _moveSplit(double moved) => _update(() {
    _splitFraction = (_splitFraction + moved).clamp(0.1, 0.9);
    _remember();
  });

  void _resizeColumn(LibraryColumn column, double width) => _update(() {
    _columnWidths = {
      ..._columnWidths,
      column: width.clamp(_columnMinWidth, 800.0),
    };
    _remember();
  });

  void _resetColumn(LibraryColumn column) => _update(() {
    _columnWidths = {..._columnWidths}..remove(column);
    _remember();
  });
}
