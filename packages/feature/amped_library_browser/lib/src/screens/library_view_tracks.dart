import "dart:async";

import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_wasabi/amped_wasabi.dart" show WasabiComponentOptions;
import "package:flutter/foundation.dart" show setEquals;
import "package:flutter/widgets.dart";
import "package:window_dock/window_dock.dart";

import "../generated/library_browser_localizations.dart";
import "../widgets/offline_badge.dart";
import "../widgets/select_area.dart";
import "../widgets/track_drag_out.dart";

import "library_view_browser.dart";
import "library_view_chrome.dart";
import "library_view_columns.dart";
import "library_view_compact.dart";
import "library_view_controls.dart";
import "library_view_podcast.dart";
import "library_view_toolbar.dart";
import "library_view_touch.dart";

/// The episodes: the headings and rows scroll sideways together when the
/// window is narrower than the columns, while the vertical scrollbar stays
/// at the right edge, and a horizontal one shows below.
/// What the headings of the tables need to hide and show columns: which are
/// hidden, how to hide or show one, and how to show a menu (null where there
/// is none to show, so that the columns are not offered).
class ColumnMenu extends InheritedWidget {
  const ColumnMenu({
    super.key,
    required this.hidden,
    required this.toggle,
    required this.show,
    required super.child,
  });

  final Set<LibraryColumn> hidden;
  final ValueChanged<LibraryColumn> toggle;
  final void Function(List<NativeMenuItem> items)? show;

  static ColumnMenu? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ColumnMenu>();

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
  bool updateShouldNotify(ColumnMenu old) =>
      !setEquals(hidden, old.hidden) || show != old.show;
}

class TrackTable extends StatefulWidget {
  const TrackTable({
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
    this.playlistId,
    this.onMove,
    this.dragFrom,
  });

  /// Whether the columns are those of music rather than of episodes.
  final bool music;

  /// Whether the episodes are the parts of audiobooks.
  final bool audiobooks;

  /// The saved playlist the rows are entries of, and what moves them in it.
  final int? playlistId;
  final void Function(List<int> indices, int to)? onMove;

  /// The id of the source listed, told to what the rows are dragged onto.
  final String? dragFrom;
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
  State<TrackTable> createState() => TrackTableState();
}

class TrackTableState extends State<TrackTable> {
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
    _compact = Touch.maybeOf(context)?.compact ?? false;
    if (_compact) {
      return TrackList(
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
        playlistId: widget.playlistId,
        onMove: widget.onMove,
        dragFrom: widget.dragFrom,
      );
    }
    {
      return LayoutBuilder(
        builder: (context, constraints) {
          final menu = ColumnMenu.maybeOf(context);
          final columns = [
            for (final column in widget.columns)
              if (!(menu?.hidden.contains(column) ?? false)) column,
          ];
          final minWidth =
              episodesMinWidth(columns, widget.widths) +
              (RowCovers.maybeOf(context) == null
                  ? 0
                  : TrackRowCover.widthOf(context));
          final viewport = constraints.maxWidth - SkinScrollbar.width;
          final scrolls = viewport < minWidth;
          final bar = scrolls ? SkinScrollbar.width : 0.0;
          final header = headerHeightOf(context);
          // Squeezed under its headings and a row there is nothing to show (and
          // no room to lay out).
          if (constraints.maxHeight - bar < header + rowHeightOf(context)) {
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
                                  child: EpisodeHeader(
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
                                  child: TrackList(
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
                                    playlistId: widget.playlistId,
                                    onMove: widget.onMove,
                                    dragFrom: widget.dragFrom,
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
                        child: ListScrollbar(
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
                      child: ListScrollbar(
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
  }
}

/// The widths of the episode list's columns after the title.
const double numberWidth = 36;
const double podcastWidth = 120;
const double publishedWidth = 84;

/// A date with its hours and minutes (`Sep 26, 2023, 8:30 AM`).
const double publishedTimeWidth = 152;
const double lengthWidth = 60;
const double progressWidth = 72;
const double ratingWidth = 58;
const double genreWidth = 90;

/// What the heading of [column] says.
String libraryColumnLabel(
  AppLocalizations localizations,
  LibraryColumn column, {
  bool music = false,
  bool audiobooks = false,
}) {
  // Some headings live in the feature's own strings, apart from the shared
  // ones; the callers pass the app's receiver, so the feature's is found
  // by name.
  final l10n = lookupLibraryBrowserLocalizations(
    Locale(localizations.localeName.split("_").first),
  );
  return switch (column) {
    LibraryColumn.number => l10n.mlColumnNumber,
    LibraryColumn.album =>
      music
          ? l10n.mlColumnAlbum
          : audiobooks
          ? l10n.mlColumnBook
          : l10n.mlColumnPodcast,
    LibraryColumn.title =>
      music || audiobooks ? l10n.mlColumnTitle : l10n.mlColumnEpisode,
    LibraryColumn.published => l10n.mlColumnPublished,
    LibraryColumn.length => localizations.mlColumnLength,
    LibraryColumn.progress => l10n.mlColumnProgress,
    LibraryColumn.artist => l10n.mlColumnArtist,
    LibraryColumn.genre => l10n.mlColumnGenre,
    LibraryColumn.showName => l10n.mlColumnShow,
    LibraryColumn.season => l10n.mlColumnSeason,
    LibraryColumn.episode => l10n.mlColumnEpisode,
    LibraryColumn.year => l10n.mlColumnYear,
    LibraryColumn.aired => l10n.mlColumnAired,
    LibraryColumn.added => l10n.mlColumnAdded,
    LibraryColumn.lastWatched => l10n.mlColumnLastWatched,
    LibraryColumn.rating => l10n.mlColumnRating,
  };
}

/// The headings above the episodes: click one to sort by it, drag one onto
/// another to move it there, drag the edge between two to resize a column
/// (double-click it for the usual width). The sorted one has an
/// arrow.
class EpisodeHeader extends StatelessWidget {
  const EpisodeHeader({
    super.key,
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

  @override
  Widget build(BuildContext context) {
    final touch = Touch.of(context);
    // The title takes what the other columns leave, so a column after it is
    // resized from its left edge (the one that moves), the others from their
    // right.
    final flex = columns.indexWhere((c) => widthOf(widths, c) == null);
    return SizedBox(
      height: headerHeightOf(context),
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(color: colors.normal.withAlpha(90)),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 1),
          child: Row(
            children: [
              // Room for the pictures the rows start with.
              if (RowCovers.maybeOf(context) != null)
                SizedBox(width: TrackRowCover.widthOf(context)),
              for (final own in columns)
                _HeaderCell(
                  header: this,
                  own: own,
                  label: _label(own),
                  fromLeft: flex >= 0 && columns.indexOf(own) > flex,
                  touch: touch,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A heading that is dragged to move its column: at once by mouse, after
/// a long press by touch, where a swipe scrolls the table.
class _DraggableHeading extends StatelessWidget {
  const _DraggableHeading({
    required this.touch,
    required this.data,
    required this.feedback,
    required this.child,
  });

  final bool touch;
  final LibraryColumn data;
  final Widget feedback;
  final Widget child;

  @override
  Widget build(BuildContext context) => touch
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
}

/// The name of a column over it, with the arrow of the sort if it is the one
/// sorted by.
class _HeadingText extends StatelessWidget {
  const _HeadingText(
    this.shown, {
    required this.colors,
    this.background,
    this.ascending,
  });

  final String shown;
  final PlEditConfig colors;
  final Color? background;
  final bool? ascending;

  @override
  Widget build(BuildContext context) {
    final ascending = this.ascending;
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
        padding: const EdgeInsets.symmetric(horizontal: cellGap),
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
                    child: SortArrow(ascending, colors.normal),
                  ),
                ],
              ),
      ),
    );
  }
}

/// A heading of the table, which sorts by its column when tapped, moves it
/// when dragged and is resized from its edge.
class _HeaderCell extends StatelessWidget {
  const _HeaderCell({
    required this.header,
    required this.own,
    required this.label,
    required this.fromLeft,
    required this.touch,
  });

  final EpisodeHeader header;
  final LibraryColumn own;
  final String label;
  final bool fromLeft;
  final bool touch;

  @override
  Widget build(BuildContext context) {
    final colors = header.colors;
    final skin = header.skin;
    final column = header.column;
    final ascending = header.ascending;
    final widths = header.widths;
    final onSort = header.onSort;
    final onMoveColumn = header.onMoveColumn;
    final onResizeColumn = header.onResizeColumn;
    final onResetColumn = header.onResetColumn;
    final width = widthOf(widths, own);
    final cell = Builder(
      builder: (cellContext) => Stack(
        children: [
          Positioned.fill(
            child: DragTarget<LibraryColumn>(
              onWillAcceptWithDetails: (details) => details.data != own,
              onAcceptWithDetails: (details) => onMoveColumn(details.data, own),
              builder: (context, candidates, _) => _DraggableHeading(
                touch: touch,
                data: own,
                feedback: SizedBox(
                  width: width ?? titleMinWidth,
                  child: _HeadingText(
                    label,
                    colors: colors,
                    background: colors.selectedBg,
                  ),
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
                      child: _HeadingText(
                        label,
                        colors: colors,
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
            width: touch ? touchDividerWidth : ColumnResizeHandle.width,
            child: ColumnResizeHandle(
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
}

/// The edge of a heading that is dragged to resize its column: [onResize] is
/// told the width the column should have as the pointer moves from where it
/// was pressed.
class ColumnResizeHandle extends StatefulWidget {
  const ColumnResizeHandle({
    super.key,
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
  State<ColumnResizeHandle> createState() => ColumnResizeHandleState();
}

class ColumnResizeHandleState extends State<ColumnResizeHandle> {
  double _start = 0;
  double _moved = 0;

  void _moveBy(double dx) {
    _moved += widget.fromLeft ? -dx : dx;
    widget.onResize(_start + _moved);
  }

  @override
  Widget build(BuildContext context) => Touch.of(context)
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

class TrackList extends StatelessWidget {
  const TrackList({
    super.key,
    required this.skin,
    required this.tracks,
    required this.colors,
    required this.selected,
    required this.onSelect,
    required this.onPlay,
    required this.onContextMenu,
    this.playlistId,
    this.onMove,
    this.dragFrom,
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
  TrackDrag _dragOf(int i) {
    final path = tracks[i].path;
    final indices = selected.contains(path)
        ? [
            for (final (j, track) in tracks.indexed)
              if (selected.contains(track.path)) j,
          ]
        : [i];
    return TrackDrag(
      [for (final j in indices) tracks[j].path],
      playlistId: playlistId,
      indices: indices,
      from: dragFrom,
      labels: [
        TrackItem.label(tracks[i]),
        for (final j
            in indices.where((j) => j != i).take(TrackDragPreview.fanned - 1))
          TrackItem.label(tracks[j]),
      ],
    );
  }

  /// The id of the source listed, told to what the rows are dragged onto.
  final String? dragFrom;

  @override
  Widget build(BuildContext context) => SkinList(
    skin: skin,
    colors: colors,
    controller: controller,
    showScrollbar: showScrollbar,
    itemCount: tracks.length,
    picks: [for (final t in tracks) (kind: PickKind.tracks, name: t.path)],
    itemBuilder: (context, i) {
      final track = tracks[i];
      return TrackItem(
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

class TrackItem extends StatelessWidget {
  const TrackItem({
    super.key,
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
  final TrackDrag Function() drag;

  /// Entries of the same playlist dropped on the row, if it takes them.
  final void Function(TrackDrag drag)? onDropped;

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
    final work = RowWorkScope.of(context, track.path);
    if (Touch.maybeOf(context) case final touch? when touch.compact) {
      return CompactTrackRow(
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
    // A small picture first, where the settings ask for one.
    final cover = RowCovers.maybeOf(context)?.call(track);
    final row = order != null
        ? Row(
            children: [
              if (cover != null) TrackRowCover(child: cover),
              for (final column in order)
                _TrackCell(row: this, column: column, color: color),
            ],
          )
        : Row(
            children: [
              if (cover != null) TrackRowCover(child: cover),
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
    final worked = work == null
        ? row
        : TrackWorkRow(
            work: work,
            colors: colors,
            background: selected ? colors.selectedBg : colors.normalBg,
            child: row,
          );
    final tap = Tap(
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
          child: worked,
        ),
      ),
    );
    if (Touch.of(context)) return tap;
    // For dragging the row to another window: the playlist's.
    final dragOut = TrackDragOutScope.of(context);
    // The window itself, in the logical pixels drag positions come in.
    final view = View.of(context);
    final viewArea =
        Offset.zero &
        view.physicalSize / (view.devicePixelRatio * DesktopScale.factor);
    final data = drag();
    return DragTarget<TrackDrag>(
      onWillAcceptWithDetails: (details) => onDropped != null,
      onAcceptWithDetails: (details) => onDropped?.call(details.data),
      builder: (context, candidates, _) => Draggable<TrackDrag>(
        data: data,
        maxSimultaneousDrags: 1,
        onDragStarted: () => dragOut?.started(data.paths),
        onDragUpdate: (details) => dragOut?.moved(
          outside: !viewArea.contains(details.globalPosition),
        ),
        onDragCompleted: () => dragOut?.ended(),
        // Also called when the row has gone since the drag began.
        onDraggableCanceled: (_, _) => dragOut?.released(),
        feedback: TrackDragPreview(
          colors: colors,
          labels: data.labels.isEmpty ? [label(track)] : data.labels,
          count: data.paths.length,
        ),
        child: Tap(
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
              child: worked,
            ),
          ),
        ),
      ),
    );
  }
}

/// The picture a row of the table starts with, scaled to fit the row.
class TrackRowCover extends StatelessWidget {
  const TrackRowCover({super.key, required this.child});

  final Widget child;

  /// How wide and tall the picture is: the row less its padding.
  static double sizeOf(BuildContext context) => rowHeightOf(context) - 4;

  /// How much room it takes in a row, with the gap after it.
  static double widthOf(BuildContext context) => sizeOf(context) + 4;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(right: 4),
    child: SizedBox.square(
      dimension: sizeOf(context),
      child: FittedBox(fit: BoxFit.contain, child: child),
    ),
  );
}

/// A cell of a track's row: what the column shows of it.
class _TrackCell extends StatelessWidget {
  const _TrackCell({
    required this.row,
    required this.column,
    required this.color,
  });

  final TrackItem row;
  final LibraryColumn column;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final track = row.track;
    final colors = row.colors;
    final widths = row.widths;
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
        NameDisplayScope.of(context, track.album),
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
        style: style,
      ),
      LibraryColumn.artist => Text(
        NameDisplayScope.of(context, track.artist),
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
        NameDisplayScope.of(context, track.artist),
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
        deviceDate(context, track.published, withTime: true),
        maxLines: 1,
        softWrap: false,
        style: style,
      ),
      LibraryColumn.added => Text(
        deviceDate(context, track.added),
        maxLines: 1,
        softWrap: false,
        style: style,
      ),
      LibraryColumn.lastWatched => Text(
        deviceDate(context, track.lastWatched),
        maxLines: 1,
        softWrap: false,
        style: style,
      ),
      LibraryColumn.title => Row(
        children: [
          if (OfflineBadge.shownFor(context, track.path)) ...[
            OfflineBadge(location: track.path, color: color),
            const SizedBox(width: 4),
          ],
          Expanded(
            child: Text(
              track.title == null
                  ? TrackItem.label(track)
                  : NameDisplayScope.of(context, track.title),
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: style,
            ),
          ),
        ],
      ),
      LibraryColumn.published => Text(
        deviceDate(context, track.published, withTime: true),
        maxLines: 1,
        softWrap: false,
        style: style,
      ),
      LibraryColumn.length => Text(
        TrackItem.time(track.duration),
        maxLines: 1,
        softWrap: false,
        textAlign: TextAlign.right,
        style: style,
      ),
      LibraryColumn.progress => ProgressBar(
        progress: track.progress,
        colors: colors,
        color: color,
      ),
      // Five stars at a large text size are wider than the column: they
      // shrink to fit rather than being cut off.
      LibraryColumn.rating => FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(
          "\u2605" *
              (RatingScope.of(context)?.ratingOf(track.path) ??
                  track.rating ??
                  0),
          maxLines: 1,
          softWrap: false,
          style: style,
        ),
      ),
    };
    final padded = Padding(
      padding: const EdgeInsets.symmetric(horizontal: cellGap),
      child: content,
    );
    final width = widthOf(widths, column);
    return width == null
        ? Expanded(child: padded)
        : SizedBox(width: width, child: padded);
  }
}

/// How much of an episode was played: a flat bar, square-cornered, with the
/// percentage over it. Nothing for an episode that was not started.
class ProgressBar extends StatelessWidget {
  const ProgressBar({
    super.key,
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

class StatusRow extends StatelessWidget {
  const StatusRow({
    super.key,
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
    this.keepUnderSkinBar = false,
  });

  /// Whether the row shows even where the skin hides the command bar, having
  /// no buttons of its own for what these do.
  final bool keepUnderSkinBar;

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

  /// The Media Library's own strings, looked up from the app's
  /// localizations: the button labels live in the feature's ARB, and the
  /// app's receiver is only there for its locale.
  LibraryBrowserLocalizations get _featureStrings =>
      lookupLibraryBrowserLocalizations(
        Locale(localizations.localeName.split("_").first),
      );

  /// What the Enqueue button says: what it enqueues.
  String get enqueueText {
    final l10n = _featureStrings;
    return selected == 0 ? l10n.mlEnqueueAll : l10n.mlEnqueueSelected;
  }

  /// What the Play button says: what it plays.
  String get playText {
    final l10n = _featureStrings;
    return selected == 0 ? l10n.mlPlayAll : l10n.mlPlaySelected;
  }

  @override
  Widget build(BuildContext context) {
    // A skin's component holder with `noshowcmdbar="1"` has its own.
    if (!keepUnderSkinBar &&
        (WasabiComponentOptions.maybeOf(context)?.noCommandBar ?? false)) {
      return const SizedBox.shrink();
    }
    if (Touch.maybeOf(context) case final touch?) {
      return TouchStatusRow(row: this, touch: touch);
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
    return Padding(
      padding: const EdgeInsets.all(3),
      child: LayoutBuilder(
        builder: (context, box) => Row(
          children: [
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: box.maxWidth * 0.3),
              child: TouchButton(
                colors: colors,
                label: addLabel,
                enabled: true,
                onTap: onAdd,
                height: barHeight,
                padding: TouchStatusRow.statusButtonPadding,
              ),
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
                  Flexible(
                    child: TouchButton(
                      colors: colors,
                      label: enqueueText,
                      enabled: enabled,
                      onTap: onEnqueue,
                      height: barHeight,
                      padding: TouchStatusRow.statusButtonPadding,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Flexible(
                    child: TouchButton(
                      colors: colors,
                      label: playText,
                      enabled: enabled,
                      onTap: onPlay,
                      height: barHeight,
                      padding: TouchStatusRow.statusButtonPadding,
                    ),
                  ),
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
  const ScanningText({required this.count, super.key});

  final int count;

  @override
  State<ScanningText> createState() => ScanningTextState();
}

class ScanningTextState extends State<ScanningText> {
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
    final text = LibraryBrowserLocalizations.of(
      context,
    ).mlScanning(widget.count, _marker);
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

/// [child], a track's row, with the work being done to the track: its label at
/// the end, on the row's own [background], and a bar along its foot.
class TrackWorkRow extends StatelessWidget {
  const TrackWorkRow({
    super.key,
    required this.work,
    required this.colors,
    required this.background,
    required this.child,
  });

  final SourceWork work;
  final PlEditConfig colors;
  final Color background;
  final Widget child;

  @override
  Widget build(BuildContext context) => WorkBar(
    work: work,
    color: colors.current,
    child: Stack(
      alignment: Alignment.centerRight,
      children: [
        child,
        ColoredBox(
          color: background,
          child: Padding(
            padding: const EdgeInsets.only(left: 6, right: 3),
            child: Text(
              work.label,
              maxLines: 1,
              softWrap: false,
              style: TextStyle(
                color: colors.current,
                fontSize: 11,
                fontStyle: FontStyle.italic,
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

/// What follows the pointer while tracks are dragged: the name of the one
/// taken hold of and, when others come with it, a few of theirs fanned out
/// under it, with how many they are in all.
class TrackDragPreview extends StatelessWidget {
  const TrackDragPreview({
    required this.colors,
    required this.labels,
    required this.count,
    super.key,
  });

  final PlEditConfig colors;
  final List<String> labels;
  final int count;

  /// How many names are fanned out.
  static const int fanned = 4;

  @override
  Widget build(BuildContext context) {
    final shown = labels.take(fanned).toList();
    final style = TextStyle(
      color: colors.current,
      fontSize: 11,
      decoration: TextDecoration.none,
      fontWeight: FontWeight.normal,
    );
    return Column(
      key: const ValueKey("track-drag-preview"),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (i, label) in shown.indexed)
          Transform.rotate(
            alignment: Alignment.centerLeft,
            angle: i * 0.03,
            child: Padding(
              padding: EdgeInsets.only(left: i * 7.0),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ColoredBox(
                    color: colors.selectedBg.withValues(alpha: 1 - i * 0.2),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: Text(
                        label,
                        maxLines: 1,
                        softWrap: false,
                        style: style.copyWith(
                          color: colors.current.withValues(alpha: 1 - i * 0.2),
                        ),
                      ),
                    ),
                  ),
                  if (i == 0 && count > 1)
                    Container(
                      margin: const EdgeInsets.only(left: 4),
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                      constraints: const BoxConstraints(minWidth: 16),
                      decoration: BoxDecoration(
                        color: colors.current,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        "$count",
                        textAlign: TextAlign.center,
                        style: style.copyWith(
                          color: colors.normalBg,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
