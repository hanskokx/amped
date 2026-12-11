part of "library_view.dart";

/// The episodes: the headings and rows scroll sideways together when the
/// window is narrower than the columns, while the vertical scrollbar stays
/// at the right edge, and a horizontal one shows below.
/// What the headings of the tables need to hide and show columns: which are
/// hidden, how to hide or show one, and how to show a menu (null where there
/// is none to show, so that the columns are not offered).
class _ColumnMenu extends InheritedWidget {
  const _ColumnMenu({
    required this.hidden,
    required this.toggle,
    required this.show,
    required super.child,
  });

  final Set<LibraryColumn> hidden;
  final ValueChanged<LibraryColumn> toggle;
  final void Function(List<NativeMenuItem> items)? show;

  static _ColumnMenu? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_ColumnMenu>();

  /// Shows the menu of [columns]: each checked when shown. The title stays.
  void showFor(
    List<LibraryColumn> columns,
    String Function(LibraryColumn) name,
  ) {
    show?.call([
      for (final column in columns)
        NativeMenuItem(
          label: name(column),
          checkable: true,
          checked: !hidden.contains(column),
          enabled: column != LibraryColumn.title,
          onSelected: () => toggle(column),
        ),
    ]);
  }

  @override
  bool updateShouldNotify(_ColumnMenu old) =>
      !setEquals(hidden, old.hidden) || show != old.show;
}

class _TrackTable extends StatefulWidget {
  const _TrackTable({
    required this.music,
    super.key,
    required this.skin,
    required this.colors,
    required this.localizations,
    required this.tracks,
    required this.selected,
    required this.onSelect,
    required this.onPlay,
    required this.onContextMenu,
    required this.sortColumn,
    required this.sortAscending,
    required this.onSort,
    required this.columns,
    required this.widths,
    required this.onMoveColumn,
    required this.onResizeColumn,
    required this.onResetColumn,
    this.audiobooks = false,
  });

  /// Whether the columns are those of music rather than of episodes.
  final bool music;

  /// Whether the episodes are the parts of audiobooks.
  final bool audiobooks;
  final ClassicSkinData? skin;
  final PlEditConfig colors;
  final AppLocalizations localizations;
  final List<TrackTags> tracks;
  final Set<String> selected;
  final ValueChanged<String> onSelect;
  final ValueChanged<String> onPlay;
  final ValueChanged<String> onContextMenu;
  final LibraryColumn? sortColumn;
  final bool sortAscending;
  final ValueChanged<LibraryColumn> onSort;
  final List<LibraryColumn> columns;
  final Map<LibraryColumn, double> widths;
  final void Function(LibraryColumn moved, LibraryColumn target) onMoveColumn;
  final void Function(LibraryColumn column, double width) onResizeColumn;
  final ValueChanged<LibraryColumn> onResetColumn;

  @override
  State<_TrackTable> createState() => _TrackTableState();
}

class _TrackTableState extends State<_TrackTable> {
  final ScrollController _sideways = ScrollController();
  ScrollController? _ownRows;

  /// Scrolls the rows; the library reads it (by the table's key) to keep the
  /// track the arrow keys reach in view.
  ScrollController get scroll => _compact ? _compactRows : _rows;

  ScrollController get _rows => _ownRows ??= ScrollController();

  /// The phone's rows have a controller of their own: crossing the
  /// breakpoint swaps the lists, and none may be on the other's controller
  /// meanwhile.
  late final ScrollController _compactRows = ScrollController();
  bool _compact = false;

  @override
  void dispose() {
    _sideways.dispose();
    _ownRows?.dispose();
    _compactRows.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // A phone: rows of two lines, which need no headings or sideways swipe;
    // the View sheet sorts.
    _compact = _Touch.maybeOf(context)?.compact ?? false;
    if (_compact) {
      return _TrackList(
        skin: widget.skin,
        tracks: widget.tracks,
        colors: widget.colors,
        selected: widget.selected,
        onSelect: widget.onSelect,
        onPlay: widget.onPlay,
        onContextMenu: widget.onContextMenu,
        columns: widget.columns,
        widths: widget.widths,
        controller: _compactRows,
        fillProgress: !widget.music,
      );
    }
    return _wide();
  }

  Widget _wide() => LayoutBuilder(
    builder: (context, constraints) {
      final menu = _ColumnMenu.maybeOf(context);
      final columns = [
        for (final column in widget.columns)
          if (!(menu?.hidden.contains(column) ?? false)) column,
      ];
      final minWidth = _episodesMinWidth(columns, widget.widths);
      final viewport = constraints.maxWidth - SkinScrollbar.width;
      final scrolls = viewport < minWidth;
      final bar = scrolls ? SkinScrollbar.width : 0.0;
      final header = _headerHeightOf(context);
      // Squeezed under its headings and a row there is nothing to show (and
      // no room to lay out).
      if (constraints.maxHeight - bar < header + _rowHeightOf(context)) {
        return const SizedBox.shrink();
      }
      return Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Column(
              children: [
                Expanded(
                  child: ScrollConfiguration(
                    behavior: ScrollConfiguration.of(
                      context,
                    ).copyWith(scrollbars: false, overscroll: false),
                    child: SingleChildScrollView(
                      controller: _sideways,
                      scrollDirection: Axis.horizontal,
                      child: SizedBox(
                        width: scrolls ? minWidth : viewport,
                        height: constraints.maxHeight - bar,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            GestureDetector(
                              behavior: HitTestBehavior.translucent,
                              // Right-click a heading: which columns show.
                              onSecondaryTap: menu?.show == null
                                  ? null
                                  : () => menu!.showFor(
                                      widget.columns,
                                      (column) => libraryColumnLabel(
                                        widget.localizations,
                                        column,
                                        music: widget.music,
                                        audiobooks: widget.audiobooks,
                                      ),
                                    ),
                              child: _EpisodeHeader(
                                music: widget.music,
                                audiobooks: widget.audiobooks,
                                skin: widget.skin,
                                colors: widget.colors,
                                localizations: widget.localizations,
                                column: widget.sortColumn,
                                ascending: widget.sortAscending,
                                onSort: widget.onSort,
                                columns: columns,
                                widths: widget.widths,
                                onMoveColumn: widget.onMoveColumn,
                                onResizeColumn: widget.onResizeColumn,
                                onResetColumn: widget.onResetColumn,
                              ),
                            ),
                            Expanded(
                              child: _TrackList(
                                skin: widget.skin,
                                tracks: widget.tracks,
                                colors: widget.colors,
                                selected: widget.selected,
                                onSelect: widget.onSelect,
                                onPlay: widget.onPlay,
                                onContextMenu: widget.onContextMenu,
                                columns: columns,
                                widths: widget.widths,
                                controller: _rows,
                                showScrollbar: false,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                if (scrolls)
                  SizedBox(
                    height: SkinScrollbar.width,
                    child: _ListScrollbar(
                      skin: widget.skin,
                      colors: widget.colors,
                      controller: _sideways,
                      axis: Axis.horizontal,
                    ),
                  ),
              ],
            ),
          ),
          // Beside the rows, not the headings, and always in view.
          SizedBox(
            width: SkinScrollbar.width,
            child: Column(
              children: [
                SizedBox(height: header),
                Expanded(
                  child: _ListScrollbar(
                    skin: widget.skin,
                    colors: widget.colors,
                    controller: _rows,
                  ),
                ),
                SizedBox(height: bar),
              ],
            ),
          ),
        ],
      );
    },
  );
}

/// The widths of the episode list's columns after the title.
const double _numberWidth = 36;
const double _podcastWidth = 120;
const double _publishedWidth = 84;

/// A date with its hours and minutes (`Sep 26, 2023, 8:30 AM`).
const double _publishedTimeWidth = 152;
const double _lengthWidth = 60;
const double _progressWidth = 72;
const double _ratingWidth = 58;
const double _genreWidth = 90;

/// What the heading of [column] says.
String libraryColumnLabel(
  AppLocalizations localizations,
  LibraryColumn column, {
  bool music = false,
  bool audiobooks = false,
}) => switch (column) {
  LibraryColumn.number => localizations.mlColumnNumber,
  LibraryColumn.album =>
    music
        ? localizations.mlColumnAlbum
        : audiobooks
        ? localizations.mlColumnBook
        : localizations.mlColumnPodcast,
  LibraryColumn.title =>
    music || audiobooks
        ? localizations.mlColumnTitle
        : localizations.mlColumnEpisode,
  LibraryColumn.published => localizations.mlColumnPublished,
  LibraryColumn.length => localizations.mlColumnLength,
  LibraryColumn.progress => localizations.mlColumnProgress,
  LibraryColumn.artist => localizations.mlColumnArtist,
  LibraryColumn.genre => localizations.mlColumnGenre,
  LibraryColumn.showName => localizations.mlColumnShow,
  LibraryColumn.season => localizations.mlColumnSeason,
  LibraryColumn.episode => localizations.mlColumnEpisode,
  LibraryColumn.year => localizations.mlColumnYear,
  LibraryColumn.aired => localizations.mlColumnAired,
  LibraryColumn.added => localizations.mlColumnAdded,
  LibraryColumn.lastWatched => localizations.mlColumnLastWatched,
  LibraryColumn.rating => localizations.mlColumnRating,
};

/// The headings above the episodes: click one to sort by it, drag one onto
/// another to move it there, drag the edge between two to resize a column
/// (double-click it for the usual width). The sorted one has an
/// arrow.
class _EpisodeHeader extends StatelessWidget {
  const _EpisodeHeader({
    required this.music,
    required this.audiobooks,
    required this.skin,
    required this.colors,
    required this.localizations,
    required this.column,
    required this.ascending,
    required this.onSort,
    required this.columns,
    required this.widths,
    required this.onMoveColumn,
    required this.onResizeColumn,
    required this.onResetColumn,
  });

  /// Whether the columns are those of music rather than of episodes.
  final bool music;

  /// Whether the episodes are the parts of audiobooks.
  final bool audiobooks;
  final ClassicSkinData? skin;
  final PlEditConfig colors;
  final AppLocalizations localizations;
  final LibraryColumn? column;
  final bool ascending;
  final ValueChanged<LibraryColumn> onSort;
  final List<LibraryColumn> columns;
  final Map<LibraryColumn, double> widths;
  final void Function(LibraryColumn moved, LibraryColumn target) onMoveColumn;
  final void Function(LibraryColumn column, double width) onResizeColumn;
  final ValueChanged<LibraryColumn> onResetColumn;

  String _label(LibraryColumn column) => libraryColumnLabel(
    localizations,
    column,
    music: music,
    audiobooks: audiobooks,
  );

  /// A heading that is dragged to move its column: at once by mouse, after
  /// a long press by touch, where a swipe scrolls the table.
  Widget _draggable({
    required bool touch,
    required LibraryColumn data,
    required Widget feedback,
    required Widget child,
  }) => touch
      ? LongPressDraggable<LibraryColumn>(
          data: data,
          maxSimultaneousDrags: 1,
          feedback: feedback,
          child: child,
        )
      : Draggable<LibraryColumn>(
          data: data,
          maxSimultaneousDrags: 1,
          feedback: feedback,
          child: child,
        );

  @override
  Widget build(BuildContext context) {
    final touch = _Touch.of(context);
    // The title takes what the other columns leave, so a column after it is
    // resized from its left edge (the one that moves), the others from their
    // right.
    final flex = columns.indexWhere((c) => _widthOf(widths, c) == null);
    Widget cell(LibraryColumn own) {
      final label = _label(own);
      final fromLeft = flex >= 0 && columns.indexOf(own) > flex;
      Widget text(String shown, {Color? background, bool? ascending}) {
        final name = Text(
          shown,
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: colors.normal,
            fontSize: 11,
            decoration: TextDecoration.none,
          ),
        );
        return ColoredBox(
          color: background ?? const Color(0x00000000),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: _cellGap),
            child: ascending == null
                ? name
                : Row(
                    key: ValueKey("sorted:$shown:${ascending ? "up" : "down"}"),
                    // At the top, where the heading without an arrow is.
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Flexible(child: name),
                      const SizedBox(width: 2),
                      Padding(
                        padding: const EdgeInsets.only(top: 1),
                        child: _sortArrow(ascending, colors.normal),
                      ),
                    ],
                  ),
          ),
        );
      }

      final width = _widthOf(widths, own);
      final cell = Builder(
        builder: (cellContext) => Stack(
          children: [
            Positioned.fill(
              child: DragTarget<LibraryColumn>(
                onWillAcceptWithDetails: (details) => details.data != own,
                onAcceptWithDetails: (details) =>
                    onMoveColumn(details.data, own),
                builder: (context, candidates, _) => _draggable(
                  touch: touch,
                  data: own,
                  feedback: SizedBox(
                    width: width ?? _titleMinWidth,
                    child: text(label, background: colors.selectedBg),
                  ),
                  // Dragging a heading moves its column: the skin's move
                  // cursor says so.
                  child: MouseRegion(
                    cursor:
                        skin?.cursor(SkinCursor.plTitleBar) ??
                        SystemMouseCursors.grab,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => onSort(own),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          border: candidates.isEmpty
                              ? null
                              : Border(left: BorderSide(color: colors.current)),
                        ),
                        child: text(
                          label,
                          ascending: column == own ? ascending : null,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              left: fromLeft ? 0 : null,
              right: fromLeft ? null : 0,
              top: 0,
              bottom: 0,
              width: touch ? _touchDividerWidth : _ColumnResizeHandle.width,
              child: _ColumnResizeHandle(
                fromLeft: fromLeft,
                color: colors.normal.withAlpha(90),
                cursor:
                    skin?.cursor(SkinCursor.plWsSize) ??
                    SystemMouseCursors.resizeColumn,
                currentWidth: () => (cellContext.size ?? Size.zero).width,
                onResize: (width) => onResizeColumn(own, width),
                onReset: () => onResetColumn(own),
              ),
            ),
          ],
        ),
      );
      return width == null
          ? Expanded(child: cell)
          : SizedBox(width: width, child: cell);
    }

    return SizedBox(
      height: _headerHeightOf(context),
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(color: colors.normal.withAlpha(90)),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 1),
          child: Row(children: [for (final column in columns) cell(column)]),
        ),
      ),
    );
  }
}

/// The edge of a heading that is dragged to resize its column: [onResize] is
/// told the width the column should have as the pointer moves from where it
/// was pressed.
class _ColumnResizeHandle extends StatefulWidget {
  const _ColumnResizeHandle({
    required this.fromLeft,
    required this.color,
    required this.cursor,
    required this.currentWidth,
    required this.onResize,
    required this.onReset,
  });

  /// The width of the grip, a wider target than its line.
  static const double width = 5;

  /// Whether the grip is on the column's left edge: dragging it left makes
  /// the column wider.
  final bool fromLeft;
  final Color color;
  final MouseCursor cursor;
  final double Function() currentWidth;
  final ValueChanged<double> onResize;
  final VoidCallback onReset;

  @override
  State<_ColumnResizeHandle> createState() => _ColumnResizeHandleState();
}

class _ColumnResizeHandleState extends State<_ColumnResizeHandle> {
  double _start = 0;
  double _moved = 0;

  void _moveBy(double dx) {
    _moved += widget.fromLeft ? -dx : dx;
    widget.onResize(_start + _moved);
  }

  @override
  Widget build(BuildContext context) => _Touch.of(context)
      // By touch the grip takes the drag from the table, which would
      // otherwise scroll with it.
      ? GestureDetector(
          behavior: HitTestBehavior.translucent,
          onHorizontalDragStart: (_) {
            _start = widget.currentWidth();
            _moved = 0;
          },
          onHorizontalDragUpdate: (details) => _moveBy(details.delta.dx),
          child: Align(
            alignment: widget.fromLeft
                ? Alignment.centerLeft
                : Alignment.centerRight,
            child: SizedBox(width: 1, child: ColoredBox(color: widget.color)),
          ),
        )
      : MouseRegion(
          cursor: widget.cursor,
          child: Listener(
            behavior: HitTestBehavior.opaque,
            onPointerDown: (_) {
              _start = widget.currentWidth();
              _moved = 0;
            },
            // Moves while a button is down; hovering is a different event.
            onPointerMove: (event) => _moveBy(event.delta.dx),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onDoubleTap: widget.onReset,
              child: Align(
                alignment: widget.fromLeft
                    ? Alignment.centerLeft
                    : Alignment.centerRight,
                child: SizedBox(
                  width: 1,
                  child: ColoredBox(color: widget.color),
                ),
              ),
            ),
          ),
        );
}

class _TrackList extends StatelessWidget {
  const _TrackList({
    required this.skin,
    required this.tracks,
    required this.colors,
    required this.selected,
    required this.onSelect,
    required this.onPlay,
    required this.onContextMenu,
    this.playlistId,
    this.onMove,
    this.columns,
    this.widths = const {},
    this.controller,
    this.showScrollbar = true,
    this.fillProgress = false,
  });

  /// Whether a phone's rows are filled, from the left, as far as each was
  /// played (the episodes of podcasts and the parts of audiobooks).
  final bool fillProgress;

  /// The columns of podcast episodes, in order; null for the plain rows of
  /// a track list.
  final List<LibraryColumn>? columns;

  /// The widths columns were dragged to.
  final Map<LibraryColumn, double> widths;

  /// Scrolls the rows, and whether their scrollbar is drawn beside them.
  final ScrollController? controller;
  final bool showScrollbar;

  final ClassicSkinData? skin;
  final List<TrackTags> tracks;
  final PlEditConfig colors;
  final Set<String> selected;
  final ValueChanged<String> onSelect;
  final ValueChanged<String> onPlay;
  final ValueChanged<String> onContextMenu;

  /// The saved playlist these are the entries of, if they are.
  final int? playlistId;

  /// Entries (by index) dropped before the entry at the second index.
  final void Function(List<int> indices, int to)? onMove;

  /// What dragging the track at [i] takes along: the whole selection when
  /// it is part of it.
  _TrackDrag _dragOf(int i) {
    final path = tracks[i].path;
    final indices = selected.contains(path)
        ? [
            for (final (j, track) in tracks.indexed)
              if (selected.contains(track.path)) j,
          ]
        : [i];
    return _TrackDrag(
      [for (final j in indices) tracks[j].path],
      playlistId: playlistId,
      indices: indices,
    );
  }

  @override
  Widget build(BuildContext context) => _SkinList(
    skin: skin,
    colors: colors,
    controller: controller,
    showScrollbar: showScrollbar,
    itemCount: tracks.length,
    itemBuilder: (context, i) {
      final track = tracks[i];
      return _TrackItem(
        track: track,
        colors: colors,
        columns: columns,
        widths: widths,
        fillProgress: fillProgress,
        selected: selected.contains(track.path),
        onSelect: () => onSelect(track.path),
        onPlay: () => onPlay(track.path),
        onContextMenu: () => onContextMenu(track.path),
        drag: () => _dragOf(i),
        onDropped: playlistId == null || onMove == null
            ? null
            : (drag) {
                if (drag.playlistId != playlistId) return;
                // Dragged down it lands after the row it is dropped on.
                final down = drag.indices.first < i;
                onMove!(drag.indices, down ? i + 1 : i);
              },
      );
    },
  );
}

class _TrackItem extends StatelessWidget {
  const _TrackItem({
    required this.track,
    required this.colors,
    required this.selected,
    required this.onSelect,
    required this.onPlay,
    required this.onContextMenu,
    required this.drag,
    this.onDropped,
    this.columns,
    this.widths = const {},
    this.fillProgress = false,
  });

  /// Whether a phone's row is filled as far as it was played.
  final bool fillProgress;

  /// Shows the columns of a podcast episode, in order; null for a track's
  /// plain row.
  final List<LibraryColumn>? columns;
  final Map<LibraryColumn, double> widths;

  final TrackTags track;
  final PlEditConfig colors;
  final bool selected;
  final VoidCallback onSelect;
  final VoidCallback onPlay;
  final VoidCallback onContextMenu;

  /// What dragging the row takes along.
  final _TrackDrag Function() drag;

  /// Entries of the same playlist dropped on the row, if it takes them.
  final void Function(_TrackDrag drag)? onDropped;

  /// "Artist - Title", or the file name without its extension when the
  /// file has no title.
  static String label(TrackTags track) {
    final title = track.title;
    if (title == null || title.trim().isEmpty) {
      final name = track.path.split(RegExp(r"[\\/]")).last;
      final dot = name.lastIndexOf(".");
      return dot > 0 ? name.substring(0, dot) : name;
    }
    final artist = track.artist;
    return artist == null || artist.isEmpty ? title : "$artist - $title";
  }

  /// `2023-01-03`, or nothing without a date.
  static String date(DateTime? date) {
    if (date == null) return "";
    final local = date.toLocal();
    return "${local.year.toString().padLeft(4, "0")}-"
        "${local.month.toString().padLeft(2, "0")}-"
        "${local.day.toString().padLeft(2, "0")}";
  }

  /// `m:ss`, or `h:mm:ss` from an hour on.
  static String time(Duration? duration) {
    if (duration == null) return "";
    String two(int n) => n.toString().padLeft(2, "0");
    final seconds = two(duration.inSeconds.remainder(60));
    if (duration.inHours > 0) {
      return "${duration.inHours}:${two(duration.inMinutes.remainder(60))}:$seconds";
    }
    return "${duration.inMinutes}:$seconds";
  }

  @override
  Widget build(BuildContext context) {
    final shown = selected ? colors.current : colors.normal;
    final color = OfflineFolders.contains(context, track.path)
        ? shown.withAlpha(110)
        : shown;
    final order = columns;
    if (_Touch.maybeOf(context) case final touch? when touch.compact) {
      return _CompactTrackRow(
        track: track,
        colors: colors,
        columns: columns,
        selected: selected,
        selecting: touch.selecting,
        progress: fillProgress ? track.progress : null,
        color: color,
        onSelect: onSelect,
        onPlay: onPlay,
        onContextMenu: onContextMenu,
      );
    }
    Widget cell(LibraryColumn column) {
      final style = TextStyle(color: color, fontSize: 11);
      final Widget content = switch (column) {
        LibraryColumn.number => Text(
          "${track.trackNumber ?? ""}",
          maxLines: 1,
          softWrap: false,
          textAlign: TextAlign.right,
          style: style,
        ),
        LibraryColumn.album => Text(
          track.album ?? "",
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.ellipsis,
          style: style,
        ),
        LibraryColumn.artist => Text(
          track.artist ?? "",
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.ellipsis,
          style: style,
        ),
        LibraryColumn.genre => Text(
          track.genres.join(", "),
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.ellipsis,
          style: style,
        ),
        LibraryColumn.showName => Text(
          track.artist ?? "",
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.ellipsis,
          style: style,
        ),
        LibraryColumn.season => Text(
          "${track.discNumber ?? ""}",
          maxLines: 1,
          softWrap: false,
          textAlign: TextAlign.right,
          style: style,
        ),
        LibraryColumn.episode => Text(
          "${track.trackNumber ?? ""}",
          maxLines: 1,
          softWrap: false,
          textAlign: TextAlign.right,
          style: style,
        ),
        LibraryColumn.year => Text(
          "${track.year ?? ""}",
          maxLines: 1,
          softWrap: false,
          textAlign: TextAlign.right,
          style: style,
        ),
        LibraryColumn.aired => Text(
          _deviceDate(context, track.published, withTime: true),
          maxLines: 1,
          softWrap: false,
          style: style,
        ),
        LibraryColumn.added => Text(
          _deviceDate(context, track.added),
          maxLines: 1,
          softWrap: false,
          style: style,
        ),
        LibraryColumn.lastWatched => Text(
          _deviceDate(context, track.lastWatched),
          maxLines: 1,
          softWrap: false,
          style: style,
        ),
        LibraryColumn.title => Text(
          track.title ?? label(track),
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.ellipsis,
          style: style,
        ),
        LibraryColumn.published => Text(
          _deviceDate(context, track.published, withTime: true),
          maxLines: 1,
          softWrap: false,
          style: style,
        ),
        LibraryColumn.length => Text(
          time(track.duration),
          maxLines: 1,
          softWrap: false,
          textAlign: TextAlign.right,
          style: style,
        ),
        LibraryColumn.progress => _ProgressBar(
          progress: track.progress,
          colors: colors,
          color: color,
        ),
        LibraryColumn.rating => Text(
          "\u2605" *
              (_RatingScope.of(context)?.ratingOf(track.path) ??
                  track.rating ??
                  0),
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.clip,
          style: style,
        ),
      };
      final padded = Padding(
        padding: const EdgeInsets.symmetric(horizontal: _cellGap),
        child: content,
      );
      final width = _widthOf(widths, column);
      return width == null
          ? Expanded(child: padded)
          : SizedBox(width: width, child: padded);
    }

    final row = order != null
        ? Row(children: [for (final column in order) cell(column)])
        : Row(
            children: [
              Expanded(
                child: Text(
                  label(track),
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: color, fontSize: 11),
                ),
              ),
              Text(
                time(track.duration),
                style: TextStyle(color: color, fontSize: 11),
              ),
            ],
          );
    final tap = _Tap(
      behavior: HitTestBehavior.opaque,
      onTap: onSelect,
      onDoubleTap: onPlay,
      onSecondaryTap: onContextMenu,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: selected ? colors.selectedBg : colors.normalBg,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3),
          child: row,
        ),
      ),
    );
    if (_Touch.of(context)) return tap;
    // For dragging the row to another window: the playlist's.
    final dragOut = TrackDragOutScope.of(context);
    // The window itself, in the logical pixels drag positions come in.
    final view = View.of(context);
    final viewArea =
        Offset.zero &
        view.physicalSize / (view.devicePixelRatio * DesktopScale.factor);
    final data = drag();
    return DragTarget<_TrackDrag>(
      onWillAcceptWithDetails: (details) => onDropped != null,
      onAcceptWithDetails: (details) => onDropped?.call(details.data),
      builder: (context, candidates, _) => Draggable<_TrackDrag>(
        data: data,
        maxSimultaneousDrags: 1,
        onDragStarted: () => dragOut?.started(data.paths),
        onDragUpdate: (details) => dragOut?.moved(
          outside: !viewArea.contains(details.globalPosition),
        ),
        onDragCompleted: () => dragOut?.ended(),
        // Also called when the row has gone since the drag began.
        onDraggableCanceled: (_, _) => dragOut?.released(),
        feedback: DefaultTextStyle.merge(
          style: TextStyle(color: colors.current, fontSize: 11),
          child: ColoredBox(
            color: colors.selectedBg,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: Text(
                label(track),
                maxLines: 1,
                softWrap: false,
                style: TextStyle(
                  color: colors.current,
                  fontSize: 11,
                  decoration: TextDecoration.none,
                ),
              ),
            ),
          ),
        ),
        child: _Tap(
          behavior: HitTestBehavior.opaque,
          onTap: onSelect,
          onDoubleTap: onPlay,
          onSecondaryTap: onContextMenu,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: selected ? colors.selectedBg : colors.normalBg,
              border: candidates.isEmpty
                  ? null
                  : Border(top: BorderSide(color: colors.current)),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: row,
            ),
          ),
        ),
      ),
    );
  }
}

/// How much of an episode was played: a flat bar, square-cornered, with the
/// percentage over it. Nothing for an episode that was not started.
class _ProgressBar extends StatelessWidget {
  const _ProgressBar({
    required this.progress,
    required this.colors,
    required this.color,
  });

  final double? progress;
  final PlEditConfig colors;

  /// The text color of the row.
  final Color color;

  @override
  Widget build(BuildContext context) {
    final fraction = progress;
    if (fraction == null || fraction <= 0) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1, horizontal: 2),
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border.all(color: colors.normal.withAlpha(90)),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned.fill(
              child: Align(
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: fraction.clamp(0, 1),
                  heightFactor: 1,
                  child: ColoredBox(color: colors.normal.withAlpha(110)),
                ),
              ),
            ),
            Text(
              "${(fraction * 100).round()}%",
              maxLines: 1,
              softWrap: false,
              style: TextStyle(color: color, fontSize: 10, height: 1.1),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusRow extends StatelessWidget {
  const _StatusRow({
    required this.localizations,
    required this.buttonBuilder,
    required this.colors,
    required this.status,
    required this.playLabel,
    required this.addLabel,
    required this.onAdd,
    required this.enqueueLabel,
    required this.enabled,
    required this.selected,
    required this.onPlay,
    required this.onEnqueue,
  });

  final AppLocalizations localizations;
  final Widget Function(String label, bool enabled, VoidCallback onPressed)?
  buttonBuilder;
  final PlEditConfig colors;
  final Widget status;
  final String playLabel;
  final String addLabel;
  final VoidCallback onAdd;
  final String enqueueLabel;
  final bool enabled;

  /// How many tracks are selected; with none, the buttons act on all shown.
  final int selected;
  final VoidCallback onPlay;
  final VoidCallback onEnqueue;

  /// What the Enqueue button says: what it enqueues.
  String get enqueueText => selected == 0
      ? localizations.mlEnqueueAll
      : localizations.mlEnqueueSelected;

  /// What the Play button says: what it plays.
  String get playText =>
      selected == 0 ? localizations.mlPlayAll : localizations.mlPlaySelected;

  @override
  Widget build(BuildContext context) {
    // A skin's component holder with `noshowcmdbar="1"` has its own.
    if (WasabiComponentOptions.maybeOf(context)?.noCommandBar ?? false) {
      return const SizedBox.shrink();
    }
    if (_Touch.maybeOf(context) case final touch?) {
      return _TouchStatusRow(row: this, touch: touch);
    }
    final skinned = buttonBuilder;
    if (skinned != null) {
      return Padding(
        padding: const EdgeInsets.all(3),
        child: Row(
          children: [
            skinned(addLabel, true, onAdd),
            const SizedBox(width: 6),
            Expanded(child: status),
            skinned(enqueueLabel, enabled, onEnqueue),
            const SizedBox(width: 3),
            skinned(playLabel, enabled, onPlay),
          ],
        ),
      );
    }
    Widget button(String label, bool on, VoidCallback onTap) => _TouchButton(
      colors: colors,
      label: label,
      enabled: on,
      onTap: onTap,
      height: _barHeight,
      padding: _TouchStatusRow._statusButtonPadding,
    );
    return Padding(
      padding: const EdgeInsets.all(3),
      child: LayoutBuilder(
        builder: (context, box) => Row(
          children: [
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: box.maxWidth * 0.3),
              child: button(addLabel, true, onAdd),
            ),
            const SizedBox(width: 6),
            // The status takes what the buttons don't, which keeps them at
            // the right. In a window too narrow for all of it, the buttons
            // give way (their labels are cut) once the status has.
            Expanded(child: status),
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: box.maxWidth * 0.6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(child: button(enqueueText, enabled, onEnqueue)),
                  const SizedBox(width: 4),
                  Flexible(child: button(playText, enabled, onPlay)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Scanning. 12 files" with dots that count up to three and start over.
/// The dots not shown yet are still laid out (invisibly), so the text keeps
/// the same width.
@visibleForTesting
class ScanningText extends StatefulWidget {
  const ScanningText({
    required this.localizations,
    required this.count,
    super.key,
  });

  final AppLocalizations localizations;
  final int count;

  @override
  State<ScanningText> createState() => _ScanningTextState();
}

class _ScanningTextState extends State<ScanningText> {
  static const _marker = "\u0000";
  Timer? _timer;
  int _dots = 1;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(milliseconds: 400), (_) {
      setState(() => _dots = _dots % 3 + 1);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // The translation places the dots; split it where the marker landed.
    final text = widget.localizations.mlScanning(widget.count, _marker);
    final at = text.indexOf(_marker);
    final before = at < 0 ? text : text.substring(0, at);
    final after = at < 0 ? "" : text.substring(at + 1);
    final color = DefaultTextStyle.of(context).style.color;
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: before),
          TextSpan(text: "." * _dots),
          TextSpan(
            text: "." * (3 - _dots),
            style: TextStyle(color: color?.withAlpha(0)),
          ),
          TextSpan(text: after),
        ],
      ),
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
    );
  }
}
