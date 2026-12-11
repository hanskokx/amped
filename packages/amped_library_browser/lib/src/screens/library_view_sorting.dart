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

  void _setHideWatched(bool hide) => _update(() {
    _viewSettings.hideWatched = hide;
    _picks.selected = {};
    _remember();
  });

  void _setVideoFilter(VideoFilter filter) => _update(() {
    _viewSettings.videoFilter = filter;
    _picks.selected = {};
    _remember();
  });
}
