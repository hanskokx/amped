import "dart:math";

import "package:flutter/services.dart";

/// What the user has picked in the Media Library: the artists, albums and
/// the rest of the panels, and the tracks selected.
class Picks {
  Picks({required this.changed, required this.remember});

  /// Runs a change to the picks and draws again.
  final void Function(VoidCallback change) changed;

  /// Saves what the user left the panels at.
  final VoidCallback remember;

  /// The artists and albums picked on the left; none of either shows
  /// everything.
  Set<String> artists = {};
  Set<String> albums = {};

  /// The categories (genres) and playlists picked among the movies.
  Set<String> categories = {};
  Set<String> lists = {};

  /// The series picked among the books.
  Set<String> series = {};

  /// The tracks selected on the right.
  Set<String> selected = {};

  /// Where a shift-click on the artists and albums starts its range.
  String? artistAnchor;
  String? albumAnchor;

  /// Where a shift-click on the tracks starts its range.
  String? trackAnchor;

  /// By touch: whether taps select several, and whether the one being
  /// handled selects the range from the anchor, as a Shift-click does.
  bool selecting = false;
  bool rangeNext = false;

  /// The track the arrow keys moved to last.
  String? cursor;

  /// The picks of [anchor] to [name] in [names] when shift is held, the
  /// picks of [current] with [name] toggled with ctrl/cmd, else just [name].
  Set<String> pick(
    List<String> names,
    String name,
    String? anchor,
    Set<String> current,
  ) {
    final from = anchor == null ? -1 : names.indexOf(anchor);
    final to = names.indexOf(name);
    if (ranged && from >= 0 && to >= 0) {
      final range = names.sublist(min(from, to), max(from, to) + 1);
      return {if (additive) ...current, ...range};
    }
    if (additive) {
      return current.contains(name)
          ? ({...current}..remove(name))
          : {...current, name};
    }
    return {name};
  }

  bool get additive =>
      selecting ||
      HardwareKeyboard.instance.isControlPressed ||
      HardwareKeyboard.instance.isMetaPressed;

  bool get ranged => rangeNext || HardwareKeyboard.instance.isShiftPressed;

  void toggleSelecting() => changed(() => selecting = !selecting);

  /// Picks the album [title] among the [titles] listed, leaving the artists
  /// picked as they are (the albums panel is beside the artists, not under
  /// them).
  void pickAlbumOnly(String title, List<String> titles) => changed(() {
    albums = pick(titles, title, albumAnchor, albums);
    if (!ranged) albumAnchor = title;
    selected = {};
    remember();
  });

  /// Picks the series [name] among those [listed]: its books are listed.
  void pickSeries(String name, List<String> listed) => changed(() {
    series = pick(listed, name, null, series);
    albums = {};
    selected = {};
    remember();
  });

  void pickNoSeries() => changed(() {
    series = {};
    albums = {};
    selected = {};
    remember();
  });

  void pickNoAlbums() => changed(() {
    albums = {};
    selected = {};
    remember();
  });

  void pickCategory(String name, List<String> names) => changed(() {
    categories = pick(names, name, artistAnchor, categories);
    if (!ranged) artistAnchor = name;
    selected = {};
  });

  void pickList(String name, List<String> names) => changed(() {
    lists = pick(names, name, albumAnchor, lists);
    if (!ranged) albumAnchor = name;
    selected = {};
  });

  void pickNoCategories() => changed(() {
    categories = {};
    selected = {};
  });

  void pickNoLists() => changed(() {
    lists = {};
    selected = {};
  });

  void pickAll() => changed(() {
    artists = {};
    albums = {};
    categories = {};
    lists = {};
    series = {};
    selected = {};
    remember();
  });

  void pickArtist(String name, List<String> names) => changed(() {
    artists = pick(names, name, artistAnchor, artists);
    if (!ranged) artistAnchor = name;
    albums = {};
    series = {};
    selected = {};
    remember();
  });

  void pickAlbum(String? artist, String title, List<String> titles) =>
      changed(() {
        albums = pick(titles, title, albumAnchor, albums);
        if (!ranged) albumAnchor = title;
        if (!additive && !ranged) artists = <String>{?artist};
        selected = {};
        remember();
      });

  void selectTrack(String path, List<String> paths) => changed(() {
    selected = pick(paths, path, trackAnchor, selected);
    if (!ranged) trackAnchor = path;
    cursor = path;
  });
}
