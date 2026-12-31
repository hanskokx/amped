part of "library_view.dart";

/// Sorting the lists, and moving, resizing and hiding their columns.
extension on LibraryViewState {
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

  int _ratingOf(TrackTags track) =>
      widget.ratings?.ratingOf(track.path) ?? track.rating ?? 0;

  void _setHideWatched(bool hide) => _update(() {
    _viewSettings.hideWatched = hide;
    _picks.selected = {};
    _remember();
  });

  void _setVideoThumbnails(bool show) => _update(() {
    _viewSettings.videoThumbnails = show;
    _remember();
  });

  void _setVideoFilter(VideoFilter filter) => _update(() {
    _viewSettings.videoFilter = filter;
    _picks.selected = {};
    _remember();
  });
}
