part of "library_view.dart";

/// What is picked in the lists: tracks, artists, albums and the rest.
extension on LibraryViewState {
  /// The "All" of selecting by touch: every row of the list page shown (all
  /// the artists, or all the albums), else every track listed.
  void _selectAll() => _update(() {
    final pane = _shownPane;
    final l = widget.localizations;
    final l10n = _featureStrings;
    final names = {
      for (final name in _panels.items[pane] ?? const <String>[])
        if (name != l.mlAllArtists && name != l10n.mlAllAlbums) name,
    };
    switch (pane) {
      case "artists" || "artistCovers":
        _picks.artists = names;
        _picks.albums = {};
        _picks.series = {};
        _picks.selected = {};
      case "albums" || "albumCovers":
        _picks.albums = names;
        _picks.selected = {};
      default:
        _picks.selected = _navPaths.toSet();
    }
  });

  /// The names of the rows of the page of artists or albums shown, without
  /// the "All" rows; null on the other pages.
  Set<String>? get _shownNames {
    final pane = _shownPane;
    if (pane != "artists" &&
        pane != "artistCovers" &&
        pane != "albums" &&
        pane != "albumCovers") {
      return null;
    }
    final l = widget.localizations;
    final l10n = _featureStrings;
    return {
      for (final name in _panels.items[pane] ?? const <String>[])
        if (name != l.mlAllArtists && name != l10n.mlAllAlbums) name,
    };
  }

  /// Whether every row of the page shown is selected.
  bool get _allSelected {
    final names = _shownNames;
    if (names == null) {
      return _navPaths.isNotEmpty && _picks.selected.containsAll(_navPaths);
    }
    final picked = _shownPane.startsWith("artist")
        ? _picks.artists
        : _picks.albums;
    return names.isNotEmpty && picked.containsAll(names);
  }

  /// The touch All button: selects every row listed, or, when all are
  /// selected already, none.
  void _toggleSelectAll() {
    if (_allSelected) {
      _update(() {
        if (_shownNames != null) {
          if (_shownPane.startsWith("artist")) {
            _picks.artists = {};
          } else {
            _picks.albums = {};
          }
        }
        _picks.selected = {};
      });
    } else {
      _selectAll();
    }
  }

  /// The list page shown, by the name of its pane; "tracks" when it is the
  /// tracks, or when the layout has no pages.
  String get _shownPane {
    final page = _browsePage.shown;
    return page == null || page >= _panels.names.length
        ? "tracks"
        : _panels.names[page];
  }

  /// How many rows of the page shown are picked: artists on the page of
  /// artists, albums on that of albums, else tracks.
  int get _pickedCount => switch (_shownPane) {
    "artists" || "artistCovers" => _picks.artists.length,
    "albums" || "albumCovers" => _picks.albums.length,
    _ => _picks.selected.length,
  };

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
