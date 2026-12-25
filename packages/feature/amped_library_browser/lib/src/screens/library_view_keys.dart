part of "library_view.dart";

/// Moving about the lists with the keyboard.
extension on LibraryViewState {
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
    final at = _picks.cursor == null ? -1 : paths.indexOf(_picks.cursor!);
    final scroll =
        (_compactScroll.hasClients ? _compactScroll : null) ??
        _musicTable.currentState?.scroll ??
        _podcastTable.currentState?.scroll ??
        _playlistScroll;
    final positions = scroll.positions;
    final viewport = positions.isEmpty ? 0.0 : positions.last.viewportDimension;
    final page = max(1, (viewport / _rowHeight).floor() - 1);
    final to = target(at, paths.length, page).clamp(0, paths.length - 1);
    _update(() {
      final anchor = _picks.trackAnchor == null
          ? -1
          : paths.indexOf(_picks.trackAnchor!);
      if (extend && anchor >= 0) {
        // The tracks from the anchor to the new one, the new one last.
        final range = paths.sublist(min(anchor, to), max(anchor, to) + 1);
        _picks.selected = {...range.where((p) => p != paths[to]), paths[to]};
      } else {
        _picks.selected = {paths[to]};
        _picks.trackAnchor = paths[to];
      }
      _picks.cursor = paths[to];
    });
    // Scrolled the least that shows it.
    if (positions.isNotEmpty) {
      final position = positions.last;
      final top = _rowOf(to) * _rowHeight;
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

  /// The row of the list that the track at [index] is on: a list of bookmarks
  /// has rows for its folders too.
  int _rowOf(int index) {
    final bookmarks = widget.bookmarks;
    final kind = _source?.bookmarks;
    if (bookmarks == null || kind == null) return index;
    return max(
      index,
      bookmarkListRows(
        bookmarks,
        kind,
      ).indexWhere((row) => "${row.bookmark?.id}" == _navPaths[index]),
    );
  }

  /// Moves through the rows of the panel [pane] as [_moveTrack] does through
  /// the tracks: picks the row [target] says (given where the picked one
  /// is, how many rows there are and how many make a page), and keeps it in
  /// view.
  void _movePane(
    String pane,
    int Function(int at, int count, int page) target,
  ) {
    final rows = _panels.rows[pane] ?? const <PaneRow>[];
    if (rows.isEmpty) return;
    final at = rows.lastIndexWhere((row) => row.selected);
    final positions = _panels.scrollOf(pane).positions;
    final viewport = positions.isEmpty ? 0.0 : positions.last.viewportDimension;
    final page = max(1, (viewport / _rowHeight).floor() - 1);
    final to = target(at, rows.length, page).clamp(0, rows.length - 1);
    if (to != at) rows[to].pick();
    if (positions.isNotEmpty) {
      final position = positions.last;
      final top = to * _rowHeight;
      final bottom = top + _rowHeight;
      if (top < position.pixels) {
        _panels.scrollOf(pane).jumpTo(top);
      } else if (bottom > position.pixels + position.viewportDimension) {
        _panels
            .scrollOf(pane)
            .jumpTo(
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
        _panels.focus == "tracks" || !_panels.rows.containsKey(_panels.focus);
    void move(int Function(int at, int count, int page) target) => onTracks
        ? _moveTrack(target, extend: extend)
        : _movePane(_panels.focus, target);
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
          _panels.names.indexOf(_panels.focus) +
          (key == LogicalKeyboardKey.arrowLeft ? -1 : 1);
      if (to >= 0 &&
          to < _panels.names.length &&
          _panels.names[to] != _panels.focus) {
        _update(() => _panels.focus = _panels.names[to]);
      }
    } else if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      if (event is! KeyDownEvent) return true;
      // On the tracks: what is selected. On a list of artists or books:
      // all the tracks it has narrowed the tracks to.
      final paths = [
        for (final path in _navPaths)
          if (!onTracks || _picks.selected.contains(path)) path,
      ];
      if (paths.isEmpty) return true;
      if (_source?.bookmarks != null) {
        widget.onOpenBookmarks?.call(
          [for (final id in paths) int.parse(id)],
          play: !extend,
        );
      } else {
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
        _picks.selected.isNotEmpty &&
        playlistId != null) {
      final items = widget.playlists?.byId(playlistId)?.items ?? const [];
      widget.onRemoveFromPlaylist?.call(playlistId, [
        for (final (i, item) in items.indexed)
          if (_picks.selected.contains(item.location)) i,
      ]);
      return KeyEventResult.handled;
    }
    if (event is KeyDownEvent &&
        HardwareKeyboard.instance.isAltPressed &&
        (event.logicalKey == LogicalKeyboardKey.arrowUp ||
            event.logicalKey == LogicalKeyboardKey.arrowDown) &&
        !_queryFocus.hasFocus &&
        _picks.selected.isNotEmpty &&
        playlistId != null) {
      final items = widget.playlists?.byId(playlistId)?.items ?? const [];
      final indices = [
        for (final (i, item) in items.indexed)
          if (_picks.selected.contains(item.location)) i,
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
      _update(() => _cancelPrompt = null);
      widget.library.cancel();
    } else {
      _update(() {
        _cancelPrompt = Timer(LibraryViewState._cancelWindow, () {
          if (mounted) _update(() => _cancelPrompt = null);
        });
      });
    }
    return KeyEventResult.handled;
  }
}
