part of "library_view.dart";

/// The podcast view: the podcasts on the left, when there is more than one,
/// and the sortable list of their episodes.
class _PodcastBrowser extends StatelessWidget {
  const _PodcastBrowser({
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
  });

  final ClassicSkinData? skin;
  final PlEditConfig colors;
  final AppLocalizations localizations;

  /// The panels of the split layout of audiobooks, above the parts, and the
  /// share of the height they have; null for the list of podcasts or books
  /// beside the episodes.
  final List<_PanelSpec>? panels;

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
  final List<String> podcasts;

  /// How many episodes each podcast has, and how many of them are not
  /// played, by podcast.
  final Map<String, ({int total, int unplayed})> counts;
  final Set<String> picked;
  final VoidCallback onAll;
  final ValueChanged<String> onPodcast;
  final List<TrackTags> tracks;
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

  /// The panel the arrow keys act on, called when one is pressed, how each
  /// scrolls, and told the rows of the list of podcasts or books.
  final String focus;
  final ValueChanged<String> onFocus;
  final ScrollController Function(String panel) scrollOf;
  final Key Function(String panel) keyOf;
  final ValueChanged<List<_BrowserRow>> onListRows;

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
        ? Padding(
            padding: const EdgeInsets.all(6),
            child: Text(
              scanning ? localizations.mlTrackCount(0) : emptyText,
            ),
          )
        : _TrackTable(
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
    final Widget episodes = _PaneFocus(
      id: "tracks",
      focus: focus,
      onFocus: onFocus,
      colors: colors,
      child: episodesOnly
          ? _RowCovers(
              cover: (track) => _RowCover(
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
    final rows = <_BrowserRow>[
      _BrowserRow(
        audiobooks
            ? localizations.mlAllAudiobooks
            : localizations.mlAllPodcasts,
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
        _BrowserRow(
          title,
          0,
          picked.contains(title),
          () => onPodcast(title),
          onSecondaryTap: () {
            if (!picked.contains(title)) onPodcast(title);
            onGroupMenu(title);
          },
          trailing: audiobooks || counts[title] == null
              ? null
              : count(counts[title]!),
        ),
    ];
    onListRows(rows);
    // One podcast has nothing to pick between.
    final panels = this.panels;
    final cover = this.cover;
    final Widget main = episodesOnly
        ? episodes
        : cover != null
        ? _SplitPanels(
            skin: skin,
            colors: colors,
            panels: const [],
            cover: cover,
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
            builder: (context, pane) => _SplitPanels(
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
                width: 160,
                child: _PaneFocus(
                  key: keyOf("list"),
                  id: "list",
                  focus: focus,
                  onFocus: onFocus,
                  colors: colors,
                  child: _SkinList(
                    skin: skin,
                    colors: colors,
                    controller: scrollOf("list"),
                    itemCount: rows.length,
                    itemBuilder: (context, i) =>
                        _BrowserItem(row: rows[i], colors: colors),
                  ),
                ),
              ),
              _PaneDivider(color: colors.normal.withAlpha(90), onDrag: (_) {}),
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
          _DetailsPanel(
            key: ValueKey(details.cover?.key),
            details: details,
            colors: colors,
            label: localizations.mlDetails,
            maxHeight: pane.maxHeight / 2,
            totalMax: max(0, pane.maxHeight * 0.6 - 21),
            collapsed: coverCollapsed,
            onToggle: onToggleCover,
            extra: detailsExtra,
            onGrow: onGrowDetails,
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
  _Details _episodeDetails(BuildContext context, TrackTags track) => _Details(
    title: track.title ?? _TrackItem.label(track),
    meta: [
      ?track.album,
      if (track.published != null)
        _deviceDate(context, track.published, withTime: true),
      if (track.duration != null) _TrackItem.time(track.duration),
    ].join("  ·  "),
    text: track.description,
    path: track.path,
    length: track.duration,
    cover: _urlCover(track.imageUrl ?? _podcastCover(track.album)),
  );

  /// What to say of the podcast [name].
  _Details _podcastDetails(String name) {
    final episodes = tracks.where((t) => t.album == name).toList();
    final first = episodes.firstOrNull;
    final count = counts[name];
    return _Details(
      title: name,
      meta: [
        if (first?.artist case final author? when author != name) author,
        if (count != null && !audiobooks) "${count.unplayed} (${count.total})",
      ].join("  ·  "),
      text: first?.showDescription,
      cover: _urlCover(_podcastCover(name)),
    );
  }

  _Cover? _urlCover(String? url) =>
      url == null ? null : _Cover(url, () async => coverProvider(url));

  /// The picture of the podcast [name]: the one most of its episodes have.
  String? _podcastCover(String? name) {
    final counts = <String, int>{};
    for (final track in tracks) {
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
class _Details {
  const _Details({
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
  final _Cover? cover;
}

/// A picture to show: [key] names it (a different key is a different
/// picture), [load] fetches it, null when it can't be.
class _Cover {
  const _Cover(this.key, this.load);

  final String key;
  final Future<ImageProvider?> Function() load;
}

/// The panel under the podcasts and episodes: the picture on the left at
/// [_coverWidth] wide in its own shape (up to half the pane), what is known
/// of the episode or podcast on the right, and a heading that folds it away.
/// Without a picture, or when it can't be loaded, only the text shows.
class _DetailsPanel extends StatefulWidget {
  const _DetailsPanel({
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
    super.key,
  });

  /// Whether this is the panel in the Details sheet of a phone, rather than
  /// the one under the library.
  final bool inSheet;

  final _Details details;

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

  @override
  State<_DetailsPanel> createState() => _DetailsPanelState();
}

class _DetailsPanelState extends State<_DetailsPanel> {
  bool _failed = false;

  /// The picture, once it has been loaded.
  ImageProvider? _image;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  /// The picture could not be shown.
  void _markFailed() {
    if (mounted) setState(() => _failed = true);
  }

  Future<void> _load() async {
    final key = widget.details.cover?.key;
    try {
      final image = await widget.details.cover?.load();
      if (mounted && key == widget.details.cover?.key) {
        setState(() => _image = image);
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
    if (!widget.inSheet && (_Touch.maybeOf(context)?.compact ?? false)) {
      return _DetailsBar(panel: widget);
    }
    if (widget.inSheet) return _sheetBody();
    final colors = widget.colors;
    final details = widget.details;
    final image = _image;
    final cover = image != null && !_failed;
    TextStyle style({bool bold = false}) => TextStyle(
      color: colors.normal,
      fontSize: 11,
      fontWeight: bold ? FontWeight.bold : null,
    );
    // The most it can grow: it and the lists above share the pane.
    final most = max(0.0, widget.totalMax - _DetailsPanel.minHeight);
    final extra = widget.extra.clamp(0.0, most);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // The top edge: dragged up the panel is taller, back down it is
        // never shorter than it usually is.
        if (!widget.collapsed)
          _HorizontalDivider(
            color: colors.normal.withAlpha(90),
            onDrag: (dy) => widget.onGrow(-dy, most),
          ),
        _Tap(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onToggle,
          child: DecoratedBox(
            decoration: BoxDecoration(
              border: widget.collapsed
                  ? Border(top: BorderSide(color: colors.normal.withAlpha(90)))
                  : null,
            ),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: 3,
                vertical: _Touch.of(context) ? 6 : 1,
              ),
              child: Row(
                children: [
                  _Disclosure(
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
            duration: _DetailsPanel.slide,
            curve: Curves.easeInOut,
            alignment: Alignment.topCenter,
            heightFactor: widget.collapsed ? 0 : 1,
            // [extra] taller than the picture makes it; the text fills the
            // extra, and the picture stays where it is, at the top left.
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: widget.totalMax),
              child: Padding(
                padding: EdgeInsets.only(bottom: extra),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    // As tall as the picture (at least [minHeight]), which
                    // sets the panel's height.
                    Align(
                      alignment: Alignment.topLeft,
                      heightFactor: 1,
                      child: SizedBox(
                        width: cover ? _DetailsPanel.coverWidth : 0,
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            minHeight: min(
                              _DetailsPanel.minHeight,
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
                                                      () => _failed = true,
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
                    Positioned(
                      left: cover ? _DetailsPanel.coverWidth : 0,
                      right: 0,
                      top: 0,
                      bottom: -extra,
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
                                linkColor: _linkColor(colors),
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
        ),
      ],
    );
  }
}

/// How wide [column] is: as the user dragged it, else its usual width; null
/// for the title when it was never dragged, which takes what the others
/// leave.
double? _widthOf(Map<LibraryColumn, double> widths, LibraryColumn column) =>
    widths[column] ?? column.width;

/// The least width of the episode list: the title gets [_titleMinWidth]
/// beside the other columns unless it was dragged to a width; narrower, the
/// list scrolls sideways.
double _episodesMinWidth(
  List<LibraryColumn> columns,
  Map<LibraryColumn, double> widths,
) =>
    columns.fold(
      0.0,
      (sum, c) => sum + (_widthOf(widths, c) ?? _titleMinWidth),
    ) +
    6;

/// How narrow a column can be dragged.
const double _columnMinWidth = 24;

/// The space either side of a cell's text, which sets the columns a little
/// apart.
const double _cellGap = 3;

/// The height of the headings row.
const double _headerHeight = 16;

const double _titleMinWidth = 160;
