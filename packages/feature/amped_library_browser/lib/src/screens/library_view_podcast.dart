import "dart:async";
import "dart:math";

import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_logging/amped_logging.dart";
import "package:flutter/rendering.dart" show OverflowBoxFit;
import "package:flutter/widgets.dart";
import "package:material_ui/material_ui.dart" show Icons;

import "../generated/library_browser_localizations.dart";
import "../widgets/description_text.dart";

import "../widgets/empty_note.dart";
import "../widgets/empty_space_menu.dart";
import "../widgets/select_area.dart";
import "library_view_browser.dart";
import "library_view_chrome.dart";
import "library_view_columns.dart";
import "library_view_compact.dart";
import "library_view_controls.dart";
import "library_view_music_body.dart";
import "library_view_split.dart";
import "library_view_toolbar.dart";
import "library_view_touch.dart";
import "library_view_tracks.dart";

/// The podcast view: the podcasts on the left, when there is more than one,
/// and the sortable list of their episodes.
class PodcastBrowser extends StatelessWidget {
  const PodcastBrowser({
    super.key,
    required this.skin,
    required this.colors,
    required this.localizations,
    required this.panels,
    required this.cover,
    required this.splitFraction,
    required this.onSplitMoved,
    required this.splitWeights,
    required this.onSplitWeights,
    required this.onGroupMenu,
    required this.audiobooks,
    required this.episodesOnly,
    required this.podcasts,
    required this.counts,
    required this.picked,
    required this.onAll,
    required this.onPodcast,
    required this.tracks,
    required this.allTracks,
    required this.selected,
    required this.onSelect,
    required this.onPlay,
    required this.onContextMenu,
    required this.sortColumn,
    required this.sortAscending,
    required this.onSort,
    required this.columns,
    required this.onMoveColumn,
    required this.widths,
    required this.onResizeColumn,
    required this.onResetColumn,
    required this.coverCollapsed,
    required this.onToggleCover,
    required this.detailsExtra,
    required this.onGrowDetails,
    required this.tableKey,
    required this.focus,
    required this.onFocus,
    required this.scrollOf,
    required this.keyOf,
    required this.onListRows,
    required this.onOpenArtwork,
    required this.onPlayAt,
    required this.coverProvider,
    required this.scanning,
    required this.empty,
    required this.emptyText,
    this.rowArtwork = false,
    this.listCovers = false,
    this.listGrid,
    this.listTileWidth = 160,
    this.listKey = PanelKeys.podcasts,
    this.listHidden = false,
    this.onListSpaceMenu,
    this.episodesKey = PanelKeys.podcastEpisodes,
    this.onEpisodesSpaceMenu,
    this.touch = false,
    this.detailsRequest,
    this.onDetailsOpened,
  });

  final ClassicSkinData? skin;
  final PlEditConfig colors;
  final AppLocalizations localizations;

  /// The panels of the split layout of audiobooks, above the parts, and the
  /// share of the height they have; null for the list of podcasts or books
  /// beside the episodes.
  final List<PanelSpec>? panels;

  /// A grid of covers above the episodes, in place of the list of podcasts.
  final Widget? cover;
  final double splitFraction;
  final ValueChanged<double> onSplitMoved;
  final List<double>? splitWeights;
  final void Function(
    int divider,
    double moved,
    double width,
    List<double> leasts,
  )
  onSplitWeights;

  /// Right-click on a podcast or book in the list (null: on "All"): the menu
  /// for all of its tracks.
  final void Function(String? podcast) onGroupMenu;

  /// Whether these are audiobooks: books and their parts rather than
  /// podcasts and their episodes.
  final bool audiobooks;

  /// Whether only the episodes are listed, each with its podcast's picture.
  final bool episodesOnly;

  /// Whether the rows have pictures before them: the episodes and parts in
  /// the list, and the podcasts or books of the list beside it.
  final bool rowArtwork;

  /// Whether the list beside the episodes shows covers before its rows, as
  /// its [PanelLook] says; when the look is covers, [listGrid] takes the
  /// place of the list.
  final bool listCovers;

  /// The grid of covers in place of the list of podcasts or books, when
  /// its look is covers; null otherwise.
  final Widget? listGrid;

  /// How wide the covers of [listGrid] are, for the room the pane gives
  /// them.
  final double listTileWidth;

  /// The `PanelKeys` key of the list of podcasts or books, or of the grid in
  /// its place, and whether its artwork was hidden.
  final String listKey;
  final bool listHidden;

  /// Opens the menu of the list's empty space; null where it has none.
  final VoidCallback? onListSpaceMenu;

  /// The same for the episodes or parts.
  final String episodesKey;
  final VoidCallback? onEpisodesSpaceMenu;

  /// Whether a long press opens those menus, as a right-click does.
  final bool touch;
  final List<String> podcasts;

  /// How many episodes each podcast has, and how many of them are not
  /// played, by podcast.
  final Map<String, ({int total, int unplayed})> counts;
  final Set<String> picked;
  final VoidCallback onAll;
  final ValueChanged<String> onPodcast;
  final List<TrackTags> tracks;

  /// Every episode (or part) of the source, however the list is narrowed:
  /// the pictures of the podcasts and books are worked out from these, so
  /// that picking one leaves the pictures of the others in place.
  final List<TrackTags> allTracks;
  final Set<String> selected;
  final ValueChanged<String> onSelect;
  final ValueChanged<String> onPlay;
  final ValueChanged<String> onContextMenu;
  final LibraryColumn? sortColumn;
  final bool sortAscending;
  final ValueChanged<LibraryColumn> onSort;

  /// The columns in order, and called with a column dropped on another.
  final List<LibraryColumn> columns;
  final void Function(LibraryColumn moved, LibraryColumn target) onMoveColumn;

  /// The widths columns were dragged to, and called as one is dragged or
  /// reset to its usual width.
  final Map<LibraryColumn, double> widths;
  final void Function(LibraryColumn column, double width) onResizeColumn;
  final ValueChanged<LibraryColumn> onResetColumn;
  final bool coverCollapsed;
  final VoidCallback onToggleCover;
  final double detailsExtra;
  final void Function(double more, double most) onGrowDetails;

  /// The episode whose Details are to open, and called once they have.
  final String? detailsRequest;
  final VoidCallback? onDetailsOpened;

  /// The panel the arrow keys act on, called when one is pressed, how each
  /// scrolls, and told the rows of the list of podcasts or books.
  final String focus;
  final ValueChanged<String> onFocus;
  final ScrollController Function(String panel) scrollOf;
  final Key Function(String panel) keyOf;
  final ValueChanged<List<BrowserRow>> onListRows;

  /// The key of the table of episodes.
  final Key tableKey;

  /// Opens the cover in a window of its own.
  final void Function(String title, ImageProvider image)? onOpenArtwork;
  final void Function(String path, Duration at)? onPlayAt;

  final ImageProvider Function(String url) coverProvider;
  final bool scanning;
  final bool empty;

  /// What is said when [empty].
  final String emptyText;

  @override
  Widget build(BuildContext context) {
    final l10n = LibraryBrowserLocalizations.of(context);
    // The episodes of several podcasts say which one each is from.
    final showPodcast = podcasts.length > 1 && picked.length != 1;
    final shown = [
      for (final column in columns)
        if ((column != LibraryColumn.album || showPodcast) &&
            // A book has no date to show.
            !(audiobooks && column == LibraryColumn.published))
          column,
    ];
    final Widget tracksTable = empty
        ? EmptyNote(scanning ? localizations.mlTrackCount(0) : emptyText)
        : TrackTable(
            key: tableKey,
            music: false,
            audiobooks: audiobooks,
            skin: skin,
            colors: colors,
            localizations: localizations,
            tracks: tracks,
            selected: selected,
            onSelect: onSelect,
            onPlay: onPlay,
            onContextMenu: onContextMenu,
            sortColumn: sortColumn,
            sortAscending: sortAscending,
            onSort: onSort,
            columns: shown,
            widths: widths,
            onMoveColumn: onMoveColumn,
            onResizeColumn: onResizeColumn,
            onResetColumn: onResetColumn,
          );
    final pictures = <String?, String?>{};
    String? pictureOf(TrackTags track) =>
        track.imageUrl ??
        pictures.putIfAbsent(track.album, () => _podcastCover(track.album));
    String? panePictureOf(String title) =>
        pictures.putIfAbsent(title, () => _podcastCover(title));
    final Widget episodeList = PaneFocus(
      id: "tracks",
      focus: focus,
      onFocus: onFocus,
      colors: colors,
      child: rowArtwork
          ? RowCovers(
              cover: (track) => RowCover(
                key: ValueKey("row-cover:${pictureOf(track)}"),
                colors: colors,
                icon: audiobooks ? Icons.menu_book : Icons.podcasts,
                load: switch (pictureOf(track)) {
                  final url? => () async => coverProvider(url),
                  null => null,
                },
              ),
              child: tracksTable,
            )
          : tracksTable,
    );
    final Widget episodes = PanelSpace(
      panel: episodesKey,
      onMenu: onEpisodesSpaceMenu,
      touch: touch,
      child: episodeList,
    );
    // What the details show: the episode selected, else the podcast picked
    // (or the only one).
    final episode = selected.isEmpty
        ? null
        : tracks.where((t) => t.path == selected.last).firstOrNull;
    final podcast = picked.length == 1
        ? picked.single
        : (podcasts.length == 1 ? podcasts.single : null);
    final details = episode != null
        ? _episodeDetails(context, episode)
        : (podcast == null ? null : _podcastDetails(podcast));
    ({String strong, String rest}) count(({int total, int unplayed}) c) =>
        (strong: "${c.unplayed}", rest: " (${c.total})");
    final rows = <BrowserRow>[
      BrowserRow(
        audiobooks ? l10n.mlAllAudiobooks : l10n.mlAllPodcasts,
        0,
        picked.isEmpty,
        onAll,
        onSecondaryTap: () {
          if (picked.isNotEmpty) onAll();
          onGroupMenu(null);
        },
        bold: true,
        // A book is not counted in its parts.
        trailing: audiobooks
            ? null
            : count((
                total: counts.values.fold(0, (sum, c) => sum + c.total),
                unplayed: counts.values.fold(0, (sum, c) => sum + c.unplayed),
              )),
      ),
      for (final title in podcasts)
        BrowserRow(
          title,
          0,
          picked.contains(title),
          () => onPodcast(title),
          pick: (kind: PickKind.albums, name: title),
          onSecondaryTap: () {
            if (!picked.contains(title)) onPodcast(title);
            onGroupMenu(title);
          },
          trailing: audiobooks || counts[title] == null
              ? null
              : count(counts[title]!),
          // The picture of the podcast or book, as the music panes have
          // one, when the list shows covers.
          leading: !listHidden && (rowArtwork || listCovers)
              ? PaneCover(
                  key: ValueKey(
                    "pane-cover:${audiobooks ? "book" : "podcast"}:$title",
                  ),
                  colors: colors,
                  icon: audiobooks ? Icons.menu_book : Icons.podcasts,
                  load: switch (panePictureOf(title)) {
                    final url? => () async => coverProvider(url),
                    null => null,
                  },
                )
              : null,
        ),
    ];
    onListRows(rows);
    // One podcast has nothing to pick between.
    final panels = this.panels;
    final cover = this.cover;
    final Widget main = episodesOnly
        ? episodes
        : cover != null
        ? SplitPanels(
            skin: skin,
            colors: colors,
            panels: const [],
            cover: PanelSpace(
              panel: listKey,
              onMenu: onListSpaceMenu,
              touch: touch,
              child: cover,
            ),
            focus: focus,
            onFocus: onFocus,
            scrollOf: scrollOf,
            keyOf: keyOf,
            weights: null,
            onWeights: (a, b, c, d) {},
            fraction: splitFraction,
            onMoved: onSplitMoved,
            bottom: episodes,
          )
        : panels != null
        ? LayoutBuilder(
            builder: (context, pane) => SplitPanels(
              skin: skin,
              colors: colors,
              panels: panels,
              focus: focus,
              onFocus: onFocus,
              scrollOf: scrollOf,
              keyOf: keyOf,
              weights: splitWeights,
              onWeights: onSplitWeights,
              fraction: splitFraction,
              onMoved: onSplitMoved,
              bottom: episodes,
            ),
          )
        : podcasts.length < 2
        ? episodes
        : Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                // Room for two covers side by side, when the list is a
                // grid of them.
                width: listGrid == null
                    ? 160
                    : max(
                        160,
                        2 * listTileWidth + 12 + SkinScrollbar.width,
                      ),
                child: PanelSpace(
                  panel: listKey,
                  onMenu: onListSpaceMenu,
                  touch: touch,
                  child:
                      listGrid ??
                      PaneFocus(
                        key: keyOf("list"),
                        id: "list",
                        focus: focus,
                        onFocus: onFocus,
                        colors: colors,
                        child: SkinList(
                          skin: skin,
                          colors: colors,
                          controller: scrollOf("list"),
                          itemCount: rows.length,
                          picks: [for (final row in rows) row.pick],
                          itemBuilder: (context, i) =>
                              BrowserItem(row: rows[i], colors: colors),
                        ),
                      ),
                ),
              ),
              PaneDivider(color: colors.normal, onDrag: (_) {}),
              Expanded(child: episodes),
            ],
          );
    if (details == null) return main;
    return LayoutBuilder(
      builder: (context, pane) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: main),
          // Across both columns, under the podcasts and the episodes.
          DetailsPanel(
            key: ValueKey(details.cover?.key),
            details: details,
            colors: colors,
            label: l10n.mlDetails,
            maxHeight: pane.maxHeight / 2,
            totalMax: max(0, pane.maxHeight * 0.6 - 21),
            collapsed: coverCollapsed,
            onToggle: onToggleCover,
            extra: detailsExtra,
            onGrow: onGrowDetails,
            open: episode != null && episode.path == detailsRequest,
            onOpened: onDetailsOpened,
            onOpenArtwork: onOpenArtwork == null
                ? null
                : (image) => onOpenArtwork!(details.title, image),
            onSeek: switch ((details.path, onPlayAt)) {
              (final path?, final play?) => (at) => play(path, at),
              _ => null,
            },
          ),
        ],
      ),
    );
  }

  /// What to say of [track], an episode.
  Details _episodeDetails(BuildContext context, TrackTags track) => Details(
    title: track.title ?? TrackItem.label(track),
    meta: [
      ?track.album,
      if (track.published != null)
        deviceDate(context, track.published, withTime: true),
      if (track.duration != null) TrackItem.time(track.duration),
    ].join("  ·  "),
    text: track.description,
    path: track.path,
    length: track.duration,
    cover: _urlCover(track.imageUrl ?? _podcastCover(track.album)),
  );

  /// What to say of the podcast [name].
  Details _podcastDetails(String name) {
    final episodes = tracks.where((t) => t.album == name).toList();
    final first = episodes.firstOrNull;
    final count = counts[name];
    return Details(
      title: name,
      meta: [
        if (first?.artist case final author? when author != name) author,
        if (count != null && !audiobooks) "${count.unplayed} (${count.total})",
      ].join("  ·  "),
      text: first?.showDescription,
      cover: _urlCover(_podcastCover(name)),
    );
  }

  Cover? _urlCover(String? url) =>
      url == null ? null : Cover(url, () async => coverProvider(url));

  /// The picture of the podcast [name]: the one most of its episodes have,
  /// worked out from every episode of the source, so that a pick narrows the
  /// list without taking the pictures away.
  String? _podcastCover(String? name) {
    final counts = <String, int>{};
    for (final track in allTracks) {
      if (track.album != name) continue;
      if (track.imageUrl case final url?) {
        counts[url] = (counts[url] ?? 0) + 1;
      }
    }
    if (counts.isEmpty) return null;
    return counts.entries.reduce((a, b) => b.value > a.value ? b : a).key;
  }
}

/// What the details panel says of an episode or a podcast.
class Details {
  const Details({
    required this.title,
    required this.meta,
    required this.text,
    required this.cover,
    this.path,
    this.length,
  });

  /// The episode this is about, and how long it is (null for a podcast).
  final String? path;
  final Duration? length;

  final String title;

  /// One line under the title: the podcast, date and length of an episode,
  /// or the author and episode counts of a podcast.
  final String meta;

  /// What it is about, as plain text.
  final String? text;

  /// Its picture, if it has one.
  final Cover? cover;
}

/// A picture to show: [key] names it (a different key is a different
/// picture), [load] fetches it, null when it can't be.
class Cover {
  const Cover(this.key, this.load);

  final String key;
  final Future<ImageProvider?> Function() load;
}

/// The panel under the podcasts and episodes: the picture on the left at
/// [_coverWidth] wide in its own shape (up to half the pane), what is known
/// of the episode or podcast on the right, and a heading that folds it away.
/// Without a picture, or when it can't be loaded, only the text shows.
class DetailsPanel extends StatefulWidget {
  const DetailsPanel({
    required this.details,
    required this.colors,
    required this.label,
    required this.maxHeight,
    required this.totalMax,
    required this.collapsed,
    required this.onToggle,
    required this.extra,
    required this.onGrow,
    required this.onOpenArtwork,
    required this.onSeek,
    this.inSheet = false,
    this.pages = const [],
    this.page = 0,
    super.key,
    this.open = false,
    this.onOpened,
  });

  /// What each of several selected rows says, for the Details sheet to page
  /// through, and which of them [details] is. Empty for one.
  final List<Details> pages;
  final int page;

  /// Whether this is the panel in the Details sheet of a phone, rather than
  /// the one under the library.
  final bool inSheet;

  final Details details;

  /// Called with a time in the text that was clicked.
  final ValueChanged<Duration>? onSeek;
  final PlEditConfig colors;
  final String label;

  /// The tallest the picture may be, and the tallest the whole body of the
  /// panel (picture and what was dragged on top) may be, so that the lists
  /// above it keep room.
  final double maxHeight;
  final double totalMax;
  final bool collapsed;
  final VoidCallback onToggle;

  /// How much taller than usual the panel was dragged, and called as its
  /// top edge is dragged with how much taller (shorter, negative) to make it
  /// and the most it can be.
  final double extra;
  final void Function(double more, double most) onGrow;

  /// Called with the picture when it is clicked, to open it in a window.
  final void Function(ImageProvider image)? onOpenArtwork;

  /// How long the panel takes to slide away or back.
  static const slide = Duration(milliseconds: 200);

  /// How wide the picture is, and how tall the panel is at least.
  static const double coverWidth = 160;
  static const double minHeight = 96;

  /// Whether to open now: the sheet on a phone, else the panel unfolded.
  /// [onOpened] is called as it does.
  final bool open;
  final VoidCallback? onOpened;

  @override
  State<DetailsPanel> createState() => DetailsPanelState();
}

class DetailsPanelState extends State<DetailsPanel> {
  bool coverFailed = false;

  /// The picture, once it has been loaded.
  ImageProvider? coverImage;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
    _openIfAsked();
  }

  @override
  void didUpdateWidget(DetailsPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    _openIfAsked();
  }

  /// Opens once the frame is drawn, when the panel was asked to.
  void _openIfAsked() {
    if (!widget.open) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !widget.open) return;
      final onOpened = widget.onOpened;
      if (onOpened == null) return;
      onOpened();
      if (Touch.maybeOf(context)?.compact ?? false) {
        unawaited(DetailsBar(panel: widget).show(context));
      } else if (widget.collapsed) {
        widget.onToggle();
      }
    });
  }

  /// The picture could not be shown.
  void markCoverFailed() {
    if (mounted) setState(() => coverFailed = true);
  }

  Future<void> _load() async {
    final key = widget.details.cover?.key;
    try {
      final image = await widget.details.cover?.load();
      if (mounted && key == widget.details.cover?.key) {
        setState(() => coverImage = image);
      }
    } on Object catch (error) {
      Arcane.log(
        "Could not load the picture",
        metadata: {"error": "$error"},
        level: Level.warning,
        module: "LibraryView",
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    // A phone has no room for it under the library: a bar opens it in a sheet.
    if (!widget.inSheet && (Touch.maybeOf(context)?.compact ?? false)) {
      return DetailsBar(panel: widget);
    }
    if (widget.inSheet) {
      return DetailsSheetBody(
        panel: widget,
        image: coverImage,
        coverFailed: coverFailed,
        onCoverFailed: markCoverFailed,
      );
    }
    final colors = widget.colors;
    final details = widget.details;
    final image = coverImage;
    final cover = image != null && !coverFailed;
    TextStyle style({bool bold = false}) => TextStyle(
      color: colors.normal,
      fontSize: 11,
      fontWeight: bold ? FontWeight.bold : null,
    );
    // The most it can grow: it and the lists above share the pane.
    final most = max(0.0, widget.totalMax - DetailsPanel.minHeight);
    final extra = widget.extra.clamp(0.0, most);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // The top edge: dragged up the panel is taller, back down it is
        // never shorter than it usually is.
        if (!widget.collapsed)
          HorizontalDivider(
            color: colors.normal,
            onDrag: (dy) => widget.onGrow(-dy, most),
          ),
        Tap(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onToggle,
          child: DecoratedBox(
            decoration: BoxDecoration(
              // The same clear line the divider draws when the panel is open,
              // so the top of the panel is outlined either way.
              border: widget.collapsed
                  ? Border(
                      top: BorderSide(
                        color: colors.normal.withAlpha(215),
                        width: dividerLine,
                      ),
                    )
                  : null,
            ),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: 3,
                vertical: Touch.of(context) ? 6 : 1,
              ),
              child: Row(
                children: [
                  Disclosure(
                    open: !widget.collapsed,
                    color: style().color ?? colors.normal,
                  ),
                  Flexible(
                    child: Text(
                      widget.label,
                      maxLines: 1,
                      softWrap: false,
                      style: style(),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        // Slides down out of view and back up, rising from the bottom of the
        // pane; kept laid out while folded, so the picture stays loaded.
        ClipRect(
          child: AnimatedAlign(
            duration: DetailsPanel.slide,
            curve: Curves.easeInOut,
            alignment: Alignment.topCenter,
            heightFactor: widget.collapsed ? 0 : 1,
            // [extra] taller than the picture makes it; the text fills the
            // extra, and the picture stays where it is, at the top left.
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: widget.totalMax),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  // The picture with the extra below it, laid out at their
                  // full height: the picture keeps its size when the pane is
                  // dragged past the point where it stops growing, and the
                  // pair sets the panel's height, at most [totalMax].
                  OverflowBox(
                    alignment: Alignment.topLeft,
                    maxHeight: double.infinity,
                    fit: OverflowBoxFit.deferToChild,
                    child: Padding(
                      padding: EdgeInsets.only(bottom: extra),
                      child: Align(
                        alignment: Alignment.topLeft,
                        heightFactor: 1,
                        // As tall as the picture (at least [minHeight]).
                        child: SizedBox(
                          width: cover ? DetailsPanel.coverWidth : 0,
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              minHeight: min(
                                DetailsPanel.minHeight,
                                widget.maxHeight,
                              ),
                              maxHeight: widget.maxHeight,
                            ),
                            child: cover
                                ? MouseRegion(
                                    cursor: widget.onOpenArtwork == null
                                        ? MouseCursor.defer
                                        : SystemMouseCursors.click,
                                    child: GestureDetector(
                                      behavior: HitTestBehavior.opaque,
                                      // In a window of its own.
                                      onTap: widget.onOpenArtwork == null
                                          ? null
                                          : () => widget.onOpenArtwork!(image),
                                      child: Image(
                                        image: image,
                                        width: double.infinity,
                                        fit: BoxFit.contain,
                                        alignment: Alignment.topCenter,
                                        errorBuilder:
                                            (context, error, stackTrace) {
                                              WidgetsBinding.instance
                                                  .addPostFrameCallback((_) {
                                                    if (mounted) {
                                                      setState(
                                                        () =>
                                                            coverFailed = true,
                                                      );
                                                    }
                                                  });
                                              return const SizedBox.shrink();
                                            },
                                      ),
                                    ),
                                  )
                                : null,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: cover ? DetailsPanel.coverWidth : 0,
                    right: 0,
                    top: 0,
                    bottom: 0,
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(6),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(details.title, style: style(bold: true)),
                          if (details.meta.isNotEmpty)
                            Text(details.meta, style: style()),
                          if (details.text case final text?) ...[
                            const SizedBox(height: 6),
                            DescriptionText(
                              text: text,
                              style: style(),
                              linkColor: libraryLinkColor(colors),
                              selectionColor: colors.selectedBg.withAlpha(
                                160,
                              ),
                              length: details.length,
                              onSeek: widget.onSeek,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// How wide [column] is: as the user dragged it, else its usual width; null
/// for the title when it was never dragged, which takes what the others
/// leave.
double? widthOf(Map<LibraryColumn, double> widths, LibraryColumn column) =>
    widths[column] ?? column.width;

/// The least width of the episode list: the title gets [titleMinWidth]
/// beside the other columns unless it was dragged to a width; narrower, the
/// list scrolls sideways.
double episodesMinWidth(
  List<LibraryColumn> columns,
  Map<LibraryColumn, double> widths,
) =>
    columns.fold(
      0.0,
      (sum, c) => sum + (widthOf(widths, c) ?? titleMinWidth),
    ) +
    6;

/// How narrow a column can be dragged.
const double columnMinWidth = 24;

/// The space either side of a cell's text, which sets the columns a little
/// apart.
const double cellGap = 3;

/// The height of the headings row.
const double libraryHeaderHeight = 16;

const double titleMinWidth = 160;
