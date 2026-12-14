part of "library_view.dart";

/// What is picked in the lists: tracks, artists, albums and the rest.
extension on LibraryViewState {
  void _selectAll() => _update(() => _picks.selected = _navPaths.toSet());

  /// Whether every row listed is selected.
  bool get _allSelected =>
      _navPaths.isNotEmpty && _picks.selected.containsAll(_navPaths);

  /// The touch All button: selects every row listed, or, when all are
  /// selected already, none.
  void _toggleSelectAll() {
    if (_allSelected) {
      _update(() => _picks.selected = {});
    } else {
      _selectAll();
    }
  }

  /// Makes the picks of the panels agree with the one item picked, so that a
  /// layout with other panels shows it: the artist (or author), series and
  /// album (book) of the one track selected, or of the one album picked.
  void _carryPicks({required bool books}) {
    final library = _source?.library;
    if (library == null) return;
    TrackTags? one;
    if (_picks.selected.length == 1) {
      one = library.tagsOf(_picks.selected.single);
    } else if (_picks.albums.length == 1) {
      final album = _picks.albums.single;
      one = library.tracks.where((t) => t.album == album).firstOrNull;
    } else if (_picks.albums.isEmpty && _picks.artists.length == 1) {
      return;
    }
    if (one == null) return;
    _picks.artists = MediaLibrary.artistNames(
      one.artist,
      parseCollaborators: !books && _parseCollaborators,
      splitAmpersands: !books && _splitAmpersands,
    ).toSet();
    _picks.albums = {?one.album};
    if (books) _picks.series = {?one.series};
    // The panels are built with this, then scrolled to what is picked.
    WidgetsBinding.instance.addPostFrameCallback((_) => _revealPicks());
  }

  /// Scrolls each panel to its first picked row, when that is out of view.
  void _revealPicks() {
    if (!mounted) return;
    for (final entry in _panels.rows.entries) {
      final index = entry.value.indexWhere((row) => row.selected);
      final controller = _panels.scrolls[entry.key];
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
}
