part of "library_view.dart";

/// What is picked in the lists: tracks, artists, albums and the rest.
extension on _LibraryViewState {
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

  bool get _additive =>
      _selecting ||
      HardwareKeyboard.instance.isControlPressed ||
      HardwareKeyboard.instance.isMetaPressed;

  bool get _ranged => _rangeNext || HardwareKeyboard.instance.isShiftPressed;

  void _toggleSelecting() => _update(() => _selecting = !_selecting);

  void _selectAll() => _update(() => _selected = _navPaths.toSet());

  /// Picks the album [title] among the [titles] listed, leaving the artists
  /// picked as they are (the albums panel is beside the artists, not under
  /// them).
  void _pickAlbumOnly(String title, List<String> titles) => _update(() {
    _albums = _pick(titles, title, _albumAnchor, _albums);
    if (!_ranged) _albumAnchor = title;
    _selected = {};
    _remember();
  });

  /// Picks the series [name] among those [listed]: its books are listed.
  void _pickSeries(String name, List<String> listed) => _update(() {
    _series = _pick(listed, name, null, _series);
    _albums = {};
    _selected = {};
    _remember();
  });

  void _pickNoSeries() => _update(() {
    _series = {};
    _albums = {};
    _selected = {};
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

  void _pickNoAlbums() => _update(() {
    _albums = {};
    _selected = {};
    _remember();
  });

  void _pickCategory(String name, List<String> names) => _update(() {
    _categories = _pick(names, name, _artistAnchor, _categories);
    if (!_ranged) _artistAnchor = name;
    _selected = {};
  });

  void _pickList(String name, List<String> names) => _update(() {
    _lists = _pick(names, name, _albumAnchor, _lists);
    if (!_ranged) _albumAnchor = name;
    _selected = {};
  });

  void _pickNoCategories() => _update(() {
    _categories = {};
    _selected = {};
  });

  void _pickNoLists() => _update(() {
    _lists = {};
    _selected = {};
  });

  void _pickAll() => _update(() {
    _artists = {};
    _albums = {};
    _categories = {};
    _lists = {};
    _series = {};
    _selected = {};
    _remember();
  });

  void _pickArtist(String name, List<String> names) => _update(() {
    _artists = _pick(names, name, _artistAnchor, _artists);
    if (!_ranged) _artistAnchor = name;
    _albums = {};
    _series = {};
    _selected = {};
    _remember();
  });

  void _pickAlbum(String? artist, String title, List<String> titles) =>
      _update(() {
        _albums = _pick(titles, title, _albumAnchor, _albums);
        if (!_ranged) _albumAnchor = title;
        if (!_additive && !_ranged) _artists = <String>{?artist};
        _selected = {};
        _remember();
      });

  void _selectTrack(String path, List<String> paths) => _update(() {
    _selected = _pick(paths, path, _trackAnchor, _selected);
    if (!_ranged) _trackAnchor = path;
    _cursor = path;
  });
}
