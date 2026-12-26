import "dart:async";
import "dart:math";

import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_media_source/amped_media_source.dart" show maxRating;
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:flutter/semantics.dart" show CustomSemanticsAction;
import "package:flutter/services.dart"
    show HapticFeedback, TextCapitalization, TextInputAction;
import "package:flutter/widgets.dart";
import "package:material_ui/material_ui.dart"
    show
        ButtonStyle,
        IconButton,
        Icons,
        MenuAnchor,
        MenuController,
        MenuItemButton,
        MenuStyle,
        Theme,
        WidgetStatePropertyAll;

import "../generated/library_browser_localizations.dart";
import "../widgets/empty_note.dart";
import "library_view_chrome.dart";
import "library_view_compact.dart";
import "library_view_controls.dart";
import "library_view_podcast.dart";
import "library_view_podcast_search.dart";
import "library_view_tracks.dart";

/// What fingers need of the library: taller rows, bigger buttons, and the
/// ways to select that a mouse has with Ctrl and Shift.
const double touchRowHeight = 32;
const double touchHeaderHeight = 30;
const double touchButtonHeight = 30;

/// How much bigger than on the desktop the text is.
const double touchTextScale = 1.2;

/// The widest the system's own text size makes it still bigger, so that the
/// rows, which have a fixed height, keep holding it.
const double touchMaxSystemScale = 1.15;

/// Room for five stars at the touch text size.
const double touchRatingWidth = 76;

/// The least width of the source tree, and of a dragged divider's target.
const double touchMinTreeWidth = 150;
const double touchDividerWidth = 14;

/// Shorter than this, there is no room for the details under the music.
const double touchDetailsBelow = 260;

/// Shorter than this (a window among others), the search field and the
/// buttons share a line, and rows and bars are tighter.
const double touchShortBelow = 480;
const double shortRowHeight = 26;
const double shortHeaderHeight = 24;
const double shortTabHeight = 32;
const double shortOptionsHeight = 32;
const double shortDividerWidth = 10;

/// Tells the library's parts that they are touched, and what selecting by
/// touch does.
class Touch extends InheritedWidget {
  const Touch({
    super.key,
    required this.short,
    required this.selecting,
    required this.onSelecting,
    required this.onSelectFrom,
    required this.onSelectAll,
    required super.child,
    this.compact = false,
    this.selectedCount = 0,
    this.allSelected = false,
  });

  /// Whether the library is as narrow as a phone: two-line rows, bigger
  /// targets, and the layout, sort and filters in the View sheet.
  final bool compact;

  /// How many rows are selected.
  final int selectedCount;

  /// Whether every row listed is selected, so that the All button is a None
  /// button.
  final bool allSelected;

  /// Whether the library has little height.
  final bool short;

  /// Whether a tap adds to the selection or takes from it, as a Ctrl-click
  /// does.
  final bool selecting;
  final VoidCallback onSelecting;

  /// Starts selecting several with the track at a path.
  final void Function(String path) onSelectFrom;
  final VoidCallback onSelectAll;

  /// Null on the desktop.
  static Touch? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<Touch>();

  static bool of(BuildContext context) => maybeOf(context) != null;

  @override
  bool updateShouldNotify(Touch old) =>
      old.selecting != selecting ||
      old.short != short ||
      old.compact != compact ||
      old.selectedCount != selectedCount ||
      old.allSelected != allSelected;
}

double rowHeightOf(BuildContext context) => switch (Touch.maybeOf(context)) {
  null => SkinList.rowHeight,
  Touch(compact: true, short: true) => compactShortRowHeight,
  Touch(compact: true) => compactRowHeight,
  Touch(short: true) => shortRowHeight,
  _ => touchRowHeight,
};

double headerHeightOf(BuildContext context) => switch (Touch.maybeOf(context)) {
  null => libraryHeaderHeight,
  Touch(short: true) => shortHeaderHeight,
  _ => touchHeaderHeight,
};

double dividerWidthOf(BuildContext context) => switch (Touch.maybeOf(context)) {
  null => PaneDivider.width,
  Touch(short: true) => shortDividerWidth,
  _ => touchDividerWidth,
};

/// A button of the library as fingers find it.
class TouchButton extends StatelessWidget {
  const TouchButton({
    required this.colors,
    required this.label,
    required this.onTap,
    this.semanticLabel,
    this.enabled = true,
    this.active = false,
    this.height,
    this.padding = 7,
    super.key,
  });

  final PlEditConfig colors;
  final String label;

  /// Taller or shorter than by touch.
  final double? height;

  /// Between the label and each side.
  final double padding;

  /// What a glyph [label] means.
  final String? semanticLabel;
  final VoidCallback onTap;
  final bool enabled;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final color = active ? colors.current : colors.normal;
    final height =
        this.height ??
        ((Touch.maybeOf(context)?.compact ?? false)
            ? compactTarget
            : touchButtonHeight);
    return Semantics(
      button: true,
      enabled: enabled,
      selected: active,
      label: semanticLabel,
      excludeSemantics: semanticLabel != null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled ? onTap : null,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: barRadius,
            color: active ? colors.selectedBg : colors.normalBg,
            border: Border.all(
              color: colors.normal.withAlpha(active ? 200 : 90),
            ),
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minWidth: 36,
              minHeight: height,
              maxHeight: height,
            ),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: padding),
              child: Center(
                widthFactor: 1,
                child: Text(
                  label,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: enabled ? color : color.withAlpha(100),
                    fontSize: 11,
                    height: 1,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The bottom row by touch: what the desktop's has, and the switch that
/// makes taps select several. It has no button to add with: the list of
/// sources ends in rows that do.
class TouchStatusRow extends StatelessWidget {
  const TouchStatusRow({super.key, required this.row, required this.touch});

  final StatusRow row;
  final Touch touch;

  /// More than other buttons, which these are wider than tall by.
  static const double statusButtonPadding = 14;

  @override
  Widget build(BuildContext context) {
    if (touch.compact) return CompactStatusRow(row: row, touch: touch);
    return ActionBar(
      colors: row.colors,
      status: row.status,
      short: touch.short,
      strip: StatusButtons(row: row, touch: touch),
    );
  }
}

/// The buttons of the bottom row by touch, outlined with an icon and a name,
/// as the library's other actions are: select (or done, and all or none while
/// selecting), then enqueue and play.
class StatusButtons extends StatelessWidget {
  const StatusButtons({super.key, required this.row, required this.touch});

  final StatusRow row;
  final Touch touch;

  @override
  Widget build(BuildContext context) {
    final l = row.localizations;
    final l10n = LibraryBrowserLocalizations.of(context);
    final colors = row.colors;
    return ButtonStrip(
      children: [
        if (touch.selecting) ...[
          OutlinedIconButton(
            key: const ValueKey("library-select-all"),
            colors: colors,
            icon: touch.allSelected ? Icons.deselect : Icons.select_all,
            label: touch.allSelected ? l10n.mlTouchNone : l10n.mlTouchAll,
            semantics: touch.allSelected ? l.selectNone : l.selectAll,
            onTap: touch.onSelectAll,
          ),
          OutlinedIconButton(
            key: const ValueKey("library-select"),
            colors: colors,
            icon: Icons.check,
            label: l10n.mlTouchDone,
            onTap: touch.onSelecting,
          ),
        ] else
          OutlinedIconButton(
            key: const ValueKey("library-select"),
            colors: colors,
            icon: Icons.checklist,
            label: l10n.mlTouchSelect,
            onTap: touch.onSelecting,
          ),
        OutlinedIconButton(
          key: const ValueKey("library-enqueue"),
          colors: colors,
          icon: Icons.playlist_add,
          // The same short names whatever is picked, so that the buttons keep
          // their size. With nothing picked they take everything listed.
          label: l10n.mlEnqueue,
          onTap: row.enabled ? row.onEnqueue : null,
        ),
        OutlinedIconButton(
          key: const ValueKey("library-play"),
          colors: colors,
          icon: Icons.play_arrow,
          label: l.play,
          onTap: row.enabled ? row.onPlay : null,
        ),
      ],
    );
  }
}

/// The buttons of a bar, on one line: all a little smaller where they don't
/// fit, and swiped through in a short window.
class ButtonStrip extends StatelessWidget {
  const ButtonStrip({required this.children, this.spacing = 6, super.key});

  final List<Widget> children;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    final line = Row(
      mainAxisSize: MainAxisSize.min,
      spacing: spacing,
      children: children,
    );
    return context.dependOnInheritedWidgetOfExactType<_OneLine>() == null
        ? FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: line,
          )
        : SingleChildScrollView(scrollDirection: Axis.horizontal, child: line);
  }
}

/// The bar under a list by touch, the same on every tab: an optional status
/// on a line of its own, and under it the [strip] of buttons, left-aligned. In a [short] window the
/// status and the buttons share the line.
class ActionBar extends StatelessWidget {
  const ActionBar({
    required this.colors,
    required this.strip,
    this.status,
    this.short = false,
    super.key,
  });

  final PlEditConfig colors;
  final Widget? status;
  final Widget strip;
  final bool short;

  @override
  Widget build(BuildContext context) {
    final status = this.status == null
        ? null
        : Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: this.status,
          );
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: colors.normal.withAlpha(90))),
      ),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: short && status != null
            ? Row(
                spacing: 6,
                children: [
                  Expanded(child: status),
                  Flexible(flex: 3, child: _OneLine(child: strip)),
                ],
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 6,
                children: [
                  ?status,
                  Align(alignment: Alignment.centerLeft, child: strip),
                ],
              ),
      ),
    );
  }
}

/// The icon of a section's tab.
IconData sectionIcon(LibrarySourceKind kind) => switch (kind) {
  LibrarySourceKind.local => Icons.library_music,
  LibrarySourceKind.videos => Icons.movie,
  LibrarySourceKind.remote => Icons.cloud,
  LibrarySourceKind.playlists => Icons.queue_music,
  LibrarySourceKind.podcasts => Icons.podcasts,
  LibrarySourceKind.audiobooks => Icons.menu_book,
  LibrarySourceKind.statistics => Icons.bar_chart,
  LibrarySourceKind.discs => Icons.album,
  LibrarySourceKind.radio => Icons.radio,
};

/// The icon of a source that is of no server.
IconData sourceIcon(LibrarySource source, LibrarySourceKind kind) =>
    source.icon ??
    switch (source.playList) {
      PlayList.mostPlayed => Icons.trending_up,
      PlayList.recentlyPlayed => Icons.history,
      PlayList.videos => Icons.movie,
      PlayList.podcasts => Icons.podcasts,
      null => sectionIcon(kind),
    };

/// The tree of sources as fingers find it above the library: a tab for each
/// section, and below them the sources of the open one: on a phone a button
/// that names the one picked and drops the list of them, else a line that is swiped
/// through. A tab goes back to the source last picked in it, or to its
/// first. A long press on a source opens its menu, if it has one.
class SourceTabs extends StatefulWidget {
  const SourceTabs({
    super.key,
    required this.colors,
    required this.localizations,
    required this.sections,
    required this.selectedId,
    required this.onSource,
    required this.sourceMenu,
    this.onEmptySection,
    this.listed = const {},
    this.podcasts,
    this.order = const [],
    this.onOrder,
  });

  /// The ids of the sections as their tabs were dragged into place, and what
  /// keeps a new order. A tab is dragged once it was long-pressed.
  final List<String> order;
  final ValueChanged<List<String>>? onOrder;

  /// What a phone's add button does in the podcasts, where they can be found.
  final PodcastDiscovery? podcasts;

  /// The ids of the sections whose sources are listed beside the library
  /// (a [PlaylistsPanel]), so that no line of them is shown here.
  final Set<String> listed;

  static const double tabHeight = 40;
  static const double optionsHeight = 40;

  /// Called with a section opened though it has no source to pick, and with
  /// null once a source is picked: the library shows nothing of the one it
  /// had before.
  final ValueChanged<String?>? onEmptySection;

  /// The least width of a tab, and of its icon and name.
  static const double minTabWidth = 56;

  /// How wide a source's logo or icon is.
  static const double logoWidth = 16;

  final PlEditConfig colors;
  final AppLocalizations localizations;
  final List<LibrarySourceSection> sections;
  final String selectedId;
  final ValueChanged<String> onSource;

  /// What opens a source's menu, if it has one.
  final VoidCallback? Function(LibrarySource source) sourceMenu;

  @override
  State<SourceTabs> createState() => SourceTabsState();
}

class SourceTabsState extends State<SourceTabs> {
  final ScrollController _tabScroll = ScrollController();
  final ScrollController _optionScroll = ScrollController();
  final GlobalKey _openTab = GlobalKey();
  final GlobalKey _selected = GlobalKey();

  /// The tab opened though it has no source to pick, until a source is.
  String? _opened;

  /// The source last picked in each section.
  final Map<String, String> _last = {};

  /// The tab and source that were last brought into view.
  (String, String)? _shown;

  @override
  void didUpdateWidget(SourceTabs old) {
    super.didUpdateWidget(old);
    if (old.selectedId != widget.selectedId) _opened = null;
  }

  @override
  void dispose() {
    _tabScroll.dispose();
    _optionScroll.dispose();
    super.dispose();
  }

  static bool _has(LibrarySourceSection section, String id) =>
      section.sources.any((source) => source.id == id);

  /// The section whose tab is open: the one opened by hand, else the one with
  /// the source picked.
  LibrarySourceSection? get _open =>
      widget.sections.where((s) => s.id == _opened).firstOrNull ??
      widget.sections.where((s) => _has(s, widget.selectedId)).firstOrNull ??
      widget.sections.firstOrNull;

  void _openSection(LibrarySourceSection section) {
    if (section.id == _open?.id) return;
    final last = _last[section.id];
    final source = last != null && _has(section, last)
        ? last
        // A tab opens on a source of its own: "All" is there to be picked.
        : (section.sources
                      .where((source) => !source.id.startsWith("all:"))
                      .firstOrNull ??
                  section.sources.firstOrNull)
              ?.id;
    setState(() => _opened = section.id);
    if (source != null) {
      widget.onEmptySection?.call(null);
      widget.onSource(source);
    } else {
      widget.onEmptySection?.call(section.id);
    }
  }

  /// The sections as their tabs are shown.
  List<LibrarySourceSection> get _tabs {
    final byId = {for (final s in widget.sections) s.id: s};
    return [
      for (final id in inOrder(byId.keys.toList(), widget.order)) byId[id]!,
    ];
  }

  /// Moves the tab at [from] to [to]. The places of the tabs that aren't
  /// shown just now are kept.
  void _move(int from, int to) {
    final ids = [for (final s in _tabs) s.id];
    ids.insert(to, ids.removeAt(from));
    widget.onOrder?.call(
      inOrder([
        ...widget.order,
        for (final id in ids)
          if (!widget.order.contains(id)) id,
      ], ids),
    );
  }

  /// Brings the open tab and the picked source into view, once for each: only
  /// these lines scroll, not what they are in.
  void _reveal(String tab) {
    final wanted = (tab, widget.selectedId);
    if (_shown == wanted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _shown = wanted;
      for (final (key, scroll) in [
        (_openTab, _tabScroll),
        (_selected, _optionScroll),
      ]) {
        final target = key.currentContext?.findRenderObject();
        if (target == null || !scroll.hasClients) continue;
        unawaited(scroll.position.ensureVisible(target, alignment: 0.5));
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = widget.colors;
    final touch = Touch.maybeOf(context);
    final short = touch?.short ?? false;
    final compact = touch?.compact ?? false;
    final open = _open;
    if (open == null) return const SizedBox.shrink();
    if (_has(open, widget.selectedId)) _last[open.id] = widget.selectedId;
    _reveal(open.id);
    // What the open tab and the line of its sources share, so that they read
    // as one.
    final panel = Color.alphaBlend(
      colors.normal.withAlpha(30),
      colors.normalBg,
    );
    final line = BorderSide(color: colors.normal.withAlpha(90));

    final options = [
      for (final source in open.sources)
        KeyedSubtree(
          key: source.id == widget.selectedId ? _selected : null,
          child: _SourceChip(
            tapKey: ValueKey("source:${source.id}"),
            colors: colors,
            compact: compact,
            label: source.label,
            leading: (color) => switch (source.type) {
              final type? => SourceTypeLogo(
                type,
                width: SourceTabs.logoWidth,
                textColor: color,
                iconColor: color,
              ),
              null => PlatformGlyph(
                sourceIcon(source, open.kind),
                size: SourceTabs.logoWidth - 2,
                color: color,
              ),
            },
            onTap: () => widget.onSource(source.id),
            picked: source.id == widget.selectedId,
            onLongPress: widget.sourceMenu(source),
          ),
        ),
      for (final action in open.actions)
        // Under the empty message, in a section with no sources.
        if (!(action.inPane && open.sources.isEmpty))
          _SourceChip(
            tapKey: ValueKey("action:${action.label}"),
            colors: colors,
            compact: compact,
            label: action.label,
            leading: (color) => PlatformGlyph(
              action.icon ?? Icons.add,
              size: SourceTabs.logoWidth - 2,
              color: color,
            ),
            onTap: action.onTap,
          ),
    ];

    final listing = widget.listed.contains(open.id);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: short
              ? shortTabHeight
              : (compact ? compactTarget : SourceTabs.tabHeight),
          // The tabs share the width; where their names don't fit in it, they
          // are swiped through.
          child: LayoutBuilder(
            builder: (context, box) {
              final tabs = _tabs;
              final width = max(
                SourceTabs.minTabWidth,
                box.maxWidth / tabs.length,
              );
              final reorder = WidgetsLocalizations.of(context);
              return ScrollConfiguration(
                behavior: ScrollConfiguration.of(
                  context,
                ).copyWith(scrollbars: false, overscroll: false),
                child: ReorderableList(
                  controller: _tabScroll,
                  scrollDirection: Axis.horizontal,
                  // Every tab is built, so that the open one can be
                  // scrolled to.
                  scrollCacheExtent: const ScrollCacheExtent.pixels(2000),
                  itemCount: tabs.length,
                  onReorderStart: (_) =>
                      unawaited(HapticFeedback.selectionClick()),
                  onReorderItem: _move,
                  itemBuilder: (context, index) {
                    final section = tabs[index];
                    return ReorderableDelayedDragStartListener(
                      key: ValueKey("tab:${section.id}"),
                      index: index,
                      enabled: widget.onOrder != null,
                      child: Semantics(
                        customSemanticsActions: widget.onOrder == null
                            ? null
                            : {
                                if (index > 0)
                                  CustomSemanticsAction(
                                    label: reorder.reorderItemLeft,
                                  ): () =>
                                      _move(index, index - 1),
                                if (index < tabs.length - 1)
                                  CustomSemanticsAction(
                                    label: reorder.reorderItemRight,
                                  ): () =>
                                      _move(index, index + 1),
                              },
                        child: _SectionTab(
                          section: section,
                          width: width,
                          active: section.id == open.id,
                          colors: colors,
                          localizations: widget.localizations,
                          panel: panel,
                          line: line,
                          short: short,
                          compact: compact,
                          tabKey: _openTab,
                          onTap: () => _openSection(section),
                        ),
                      ),
                    );
                  },
                ),
              );
            },
          ),
        ),
        // A section with no sources says so in the pane below, with the
        // buttons that add some.
        // The radio's one page lists its favorites itself.
        if (listing ||
            (compact &&
                open.kind == LibrarySourceKind.radio &&
                open.sources.length == 1) ||
            (open.sources.isEmpty && open.actions.every((a) => a.inPane)))
          DecoratedBox(
            decoration: BoxDecoration(border: Border(bottom: line)),
            child: const SizedBox(height: 0),
          )
        // A phone has one button naming the source, which lists them all,
        // and what adds to them always in sight beside it.
        else if (compact)
          DecoratedBox(
            decoration: BoxDecoration(
              color: panel,
              border: Border(bottom: line),
            ),
            child: SizedBox(
              height: short ? shortOptionsHeight : compactTarget + 8,
              child: _SourceLine(
                colors: colors,
                open: open,
                selectedId: widget.selectedId,
                onSource: widget.onSource,
                sourceMenu: widget.sourceMenu,
                onAddPodcast: open.kind == LibrarySourceKind.podcasts
                    ? widget.podcasts?.onAdd
                    : null,
              ),
            ),
          )
        else
          DecoratedBox(
            decoration: BoxDecoration(
              color: panel,
              border: Border(bottom: line),
            ),
            child: SizedBox(
              height: short
                  ? shortOptionsHeight
                  : (compact ? compactTarget + 8 : SourceTabs.optionsHeight),
              child: _SideScroll(
                // Each section starts at its own start.
                key: ValueKey("options:${open.id}"),
                controller: _optionScroll,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(width: 2),
                    if (options.isEmpty)
                      Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: Text(
                            LibraryBrowserLocalizations.of(
                              context,
                            ).mlSectionNoSources,
                          ),
                        ),
                      )
                    else
                      ...options,
                    const SizedBox(width: 2),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// [ids] with those [order] names put in its order; any other stays after the
/// one it followed.
List<String> inOrder(List<String> ids, List<String> order) {
  final result = [
    for (final id in order)
      if (ids.contains(id)) id,
  ];
  for (final (index, id) in ids.indexed) {
    if (result.contains(id)) continue;
    final after = index == 0 ? -1 : result.indexOf(ids[index - 1]);
    result.insert(after + 1, id);
  }
  return result;
}

/// A line of the source tabs that scrolls sideways, with no scrollbar.
class _SideScroll extends StatelessWidget {
  const _SideScroll({required this.controller, required this.child, super.key});

  final ScrollController controller;
  final Widget child;

  @override
  Widget build(BuildContext context) => ScrollConfiguration(
    behavior: ScrollConfiguration.of(
      context,
    ).copyWith(scrollbars: false, overscroll: false),
    child: SingleChildScrollView(
      controller: controller,
      scrollDirection: Axis.horizontal,
      child: child,
    ),
  );
}

/// The tab of a section over its sources.
class _SectionTab extends StatelessWidget {
  const _SectionTab({
    required this.section,
    required this.width,
    required this.active,
    required this.colors,
    required this.localizations,
    required this.panel,
    required this.line,
    required this.short,
    required this.compact,
    required this.tabKey,
    required this.onTap,
  });

  final LibrarySourceSection section;
  final double width;
  final bool active;
  final PlEditConfig colors;
  final AppLocalizations localizations;

  /// The fill of the open tab, which its line of sources shares.
  final Color panel;
  final BorderSide line;
  final bool short;
  final bool compact;

  /// The key the open tab has, to scroll it into view.
  final GlobalKey tabKey;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = active ? colors.current : colors.normal;

    return Semantics(
      key: active ? tabKey : null,
      button: true,
      selected: active,
      child: GestureDetector(
        key: ValueKey("section:${section.id}"),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: active ? panel : null,
            border: Border(bottom: active ? BorderSide.none : line),
          ),
          // The line that marks the open tab.
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(
              border: Border(
                top: active
                    ? BorderSide(color: color, width: 2)
                    : BorderSide.none,
              ),
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(minWidth: width),
              child: IntrinsicWidth(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      PlatformGlyph(
                        sectionIcon(section.kind),
                        size: short ? 14 : (compact ? 20 : 17),
                        color: color,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        sectionHeading(localizations, section),
                        maxLines: 1,
                        softWrap: false,
                        style: TextStyle(
                          color: color,
                          fontSize: short ? 9 : (compact ? 12 : 10),
                          height: 1.1,
                          fontWeight: active ? FontWeight.bold : null,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The button of a source, or of an action, in the line under the tabs.
class _SourceChip extends StatelessWidget {
  const _SourceChip({
    required this.tapKey,
    required this.label,
    required this.leading,
    required this.onTap,
    required this.colors,
    required this.compact,
    this.picked = false,
    this.onLongPress,
  });

  /// The key of what is tapped, inside the space around the button.
  final Key tapKey;
  final String label;
  final Widget Function(Color color) leading;
  final VoidCallback onTap;
  final PlEditConfig colors;
  final bool compact;
  final bool picked;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final color = picked ? colors.current : colors.normal;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
      child: Semantics(
        button: true,
        selected: picked,
        child: GestureDetector(
          key: tapKey,
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          onLongPress: onLongPress,
          onSecondaryTap: onLongPress,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: barRadius,
              color: picked ? colors.selectedBg : colors.normalBg,
              border: Border.all(
                color: colors.normal.withAlpha(picked ? 200 : 90),
              ),
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minWidth: compact ? 48 : 40,
                // The line is swiped through: a name is read in full.
                maxWidth: compact ? double.infinity : 200,
              ),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: compact ? 14 : 12),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    ExcludeSemantics(
                      child: SizedBox(
                        width: SourceTabs.logoWidth,
                        height: SourceTabs.logoWidth,
                        child: Center(child: leading(color)),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: color,
                          fontSize: compact ? 14 : 11,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The saved playlists listed down the left of the library, with what is done
/// to them all (a new playlist, saving the one playing...) as buttons under
/// them. Enqueue and Play for the one picked are with its tracks.
class PlaylistsPanel extends StatelessWidget {
  const PlaylistsPanel({
    super.key,
    required this.colors,
    required this.section,
    required this.selectedId,
    required this.onSource,
    required this.sourceMenu,
    required this.localizations,
    this.naming = false,
    this.defaultName = "",
    this.onNamed,
    this.onNamingCancelled,
    this.renamingId,
    this.onRenamed,
    this.onRenameCancelled,
  });

  /// The id of the playlist whose row asks for a new name, or null.
  final int? renamingId;
  final void Function(int id, String name)? onRenamed;
  final VoidCallback? onRenameCancelled;

  /// Whether a row at the top asks for the name of a new playlist.
  final bool naming;

  /// What the name asked for starts as, all of it picked to type over.
  final String defaultName;

  /// Hears the name that was asked for.
  final ValueChanged<String>? onNamed;
  final VoidCallback? onNamingCancelled;

  final PlEditConfig colors;
  final LibrarySourceSection section;
  final String selectedId;
  final ValueChanged<String> onSource;

  /// What opens a playlist's menu, if it has one.
  final VoidCallback? Function(LibrarySource source) sourceMenu;
  final AppLocalizations localizations;

  @override
  Widget build(BuildContext context) {
    final compact = Touch.maybeOf(context)?.compact ?? false;
    final size = compact ? 14.0 : 12.0;
    final height = compact ? compactTarget : 38.0;

    final ratings = RatingScope.of(context);
    return ColoredBox(
      color: colors.normalBg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: section.sources.isEmpty && !naming
                ? EmptyNote(
                    key: const ValueKey("library-empty-section"),
                    LibraryBrowserLocalizations.of(
                      context,
                    ).mlSectionNoSources,
                  )
                : ListView(
                    children: [
                      if (naming)
                        NewPlaylistRow(
                          colors: colors,
                          height: height,
                          size: size,
                          initial: defaultName,
                          cancelLabel: localizations.cancel,
                          confirmLabel: localizations.save,
                          onNamed: (name) => onNamed?.call(name),
                          onCancelled: () => onNamingCancelled?.call(),
                        ),
                      for (final source in section.sources)
                        if (source.playlistId != null &&
                            source.playlistId == renamingId)
                          NewPlaylistRow(
                            key: ValueKey("rename:${source.id}"),
                            colors: colors,
                            height: height,
                            size: size,
                            icon: Icons.edit_outlined,
                            initial: source.label,
                            cancelLabel: localizations.cancel,
                            confirmLabel: localizations.save,
                            onNamed: (name) =>
                                onRenamed?.call(source.playlistId!, name),
                            onCancelled: () => onRenameCancelled?.call(),
                          )
                        else
                          _PlaylistRow(
                            key: ValueKey("source:${source.id}"),
                            colors: colors,
                            height: height,
                            size: size,
                            icon: Icons.queue_music,
                            logo: source.type,
                            label: source.label,
                            onTap: () => onSource(source.id),
                            picked: !naming && source.id == selectedId,
                            onLongPress: sourceMenu(source),
                            trailing:
                                source.playlistId == null || ratings == null
                                ? null
                                : PlaylistStars(
                                    key: ValueKey("stars:${source.id}"),
                                    stars: ratings.ratingOf(
                                      SavedPlaylist.ratingKeyOf(
                                        source.playlistId!,
                                      ),
                                    ),
                                    color: !naming && source.id == selectedId
                                        ? colors.current
                                        : colors.normal,
                                    size: size,
                                    semanticLabel: source.label,
                                    onRate: (stars) => unawaited(
                                      ratings.rate([
                                        SavedPlaylist.ratingKeyOf(
                                          source.playlistId!,
                                        ),
                                      ], stars),
                                    ),
                                  ),
                          ),
                    ],
                  ),
          ),
          // What is done to the playlists as a whole: a new one, the queue
          // saved, a file imported.
          ActionBar(
            colors: colors,
            strip: ButtonStrip(
              children: [
                for (final action in section.actions)
                  OutlinedIconButton(
                    key: ValueKey("action:${action.label}"),
                    colors: colors,
                    icon: action.icon ?? Icons.add,
                    label: action.shortLabel ?? action.label,
                    semantics: action.label,
                    onTap: action.enabled ? action.onTap : null,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A playlist in the panel of playlists, with its stars after the name.
class _PlaylistRow extends StatelessWidget {
  const _PlaylistRow({
    required this.colors,
    required this.height,
    required this.size,
    required this.icon,
    required this.label,
    required this.onTap,
    this.logo,
    this.picked = false,
    this.onLongPress,
    this.trailing,
    super.key,
  });

  final PlEditConfig colors;
  final double height;
  final double size;
  final IconData icon;

  /// The server the playlist is kept by, whose logo stands in place of [icon].
  final RemoteSourceType? logo;
  final String label;
  final VoidCallback onTap;
  final bool picked;
  final VoidCallback? onLongPress;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final color = picked ? colors.current : colors.normal;
    return Semantics(
      button: true,
      selected: picked,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        onLongPress: onLongPress,
        onSecondaryTap: onLongPress,
        child: ColoredBox(
          color: picked ? colors.selectedBg : const Color(0x00000000),
          child: SizedBox(
            height: height,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Row(
                children: [
                  ExcludeSemantics(
                    child: switch (logo) {
                      final type? => SizedBox(
                        width: 16,
                        child: Center(
                          child: SourceTypeLogo(
                            type,
                            width: 12,
                            textColor: color,
                            iconColor: color,
                          ),
                        ),
                      ),
                      null => PlatformGlyph(icon, size: 16, color: color),
                    },
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: color,
                        fontSize: size,
                        fontWeight: picked ? FontWeight.bold : null,
                      ),
                    ),
                  ),
                  ?trailing,
                  if (onLongPress != null && Touch.maybeOf(context) != null)
                    RowMenuButton(color: color, onTap: onLongPress!),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// An outlined button of an icon and a name, as the library's list actions
/// are; dimmed with no [onTap].
class OutlinedIconButton extends StatelessWidget {
  const OutlinedIconButton({
    required this.colors,
    required this.icon,
    required this.label,
    required this.onTap,
    this.semantics,
    this.active = false,
    this.height,
    this.wrap = false,
    super.key,
  });

  final PlEditConfig colors;
  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  /// Whether a label that is too long for the room goes on a second line
  /// instead of being cut: for a button that is on a line of its own.
  final bool wrap;

  /// The button is on or is the main one: its colors are the picked row's.
  final bool active;

  /// Taller or shorter than usual by touch.
  final double? height;

  /// What a screen reader says, where the label is short.
  final String? semantics;

  @override
  Widget build(BuildContext context) {
    final compact = Touch.maybeOf(context)?.compact ?? false;
    final size = compact ? 14.0 : 12.0;
    final base = active ? colors.current : colors.normal;
    final color = onTap == null ? base.withAlpha(110) : base;
    return Semantics(
      button: true,
      enabled: onTap != null,
      selected: active,
      label: semantics,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: barRadius,
            color: active ? colors.selectedBg : colors.normalBg,
            border: Border.all(
              color: colors.normal.withAlpha(active ? 200 : 90),
            ),
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: height ?? (compact ? compactTarget - 8 : 34),
              maxHeight: wrap
                  ? double.infinity
                  : height ?? (compact ? compactTarget - 8 : 34),
            ),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: 10,
                vertical: wrap ? 6 : 0,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ExcludeSemantics(
                    child: PlatformGlyph(icon, size: 16, color: color),
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: ExcludeSemantics(
                      child: Text(
                        label,
                        maxLines: wrap ? 3 : 1,
                        softWrap: wrap,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: color,
                          fontSize: size,
                          fontWeight: active ? FontWeight.bold : null,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A row at the top of the playlists that asks for the name of a new one in
/// place: the usual name is picked to type over, Done on the keyboard (or
/// leaving the row) keeps it, and the cross, or an empty name, drops it.
class NewPlaylistRow extends StatefulWidget {
  const NewPlaylistRow({
    required this.colors,
    required this.height,
    required this.size,
    required this.initial,
    required this.cancelLabel,
    required this.confirmLabel,
    required this.onNamed,
    required this.onCancelled,
    this.icon = Icons.add,
    super.key,
  });

  final PlEditConfig colors;
  final double height;
  final double size;
  final String initial;

  /// What leads the row: a plus for a new playlist, a pencil to rename one.
  final IconData icon;
  final String cancelLabel;
  final String confirmLabel;
  final ValueChanged<String> onNamed;
  final VoidCallback onCancelled;

  @override
  State<NewPlaylistRow> createState() => _NewPlaylistRowState();
}

class _NewPlaylistRowState extends State<NewPlaylistRow> {
  late final TextEditingController _text =
      TextEditingController(
          text: widget.initial,
        )
        ..selection = TextSelection(
          baseOffset: 0,
          extentOffset: widget.initial.length,
        );
  final FocusNode _focus = FocusNode();
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (!_focus.hasFocus) _finish();
    });
    // Asked for once the row is on screen: the keyboard then comes up with
    // it, which an autofocus that the library's own focus beats does not do.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  /// Keeps the name, or drops the row when there is none; once.
  void _finish({bool keep = true}) {
    if (_done) return;
    _done = true;
    final name = _text.text.trim();
    if (keep && name.isNotEmpty) {
      widget.onNamed(name);
    } else {
      widget.onCancelled();
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = widget.colors;
    final style = TextStyle(color: colors.normal, fontSize: widget.size);
    // Drawn as a text field, not as a row of the list: outlined on the
    // list's own background, so it is not taken for the picked playlist.
    return Padding(
      padding: const EdgeInsets.all(6),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.normalBg,
          borderRadius: barRadius,
          border: Border.all(color: colors.current, width: 1.5),
        ),
        child: SizedBox(
          height: widget.height - 4,
          child: Padding(
            padding: const EdgeInsets.only(left: 10),
            child: Row(
              children: [
                ExcludeSemantics(
                  child: PlatformGlyph(
                    widget.icon,
                    size: 16,
                    color: colors.normal,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: EditableText(
                    key: const ValueKey("new-playlist-name"),
                    controller: _text,
                    focusNode: _focus,
                    style: style,
                    cursorColor: colors.current,
                    backgroundCursorColor: colors.normal,
                    selectionColor: colors.current.withAlpha(90),
                    maxLines: 1,
                    textInputAction: TextInputAction.done,
                    // A name is not a word to be corrected ("qw" became
                    // "Qantas"), but begins with a capital.
                    autocorrect: false,
                    enableSuggestions: false,
                    textCapitalization: TextCapitalization.sentences,
                    onSubmitted: (_) => _finish(),
                  ),
                ),
                _RowIconButton(
                  icon: Icons.close,
                  label: widget.cancelLabel,
                  size: widget.height - 4,
                  color: colors.current,
                  onTap: () => _finish(keep: false),
                ),
                _RowIconButton(
                  icon: Icons.check,
                  label: widget.confirmLabel,
                  size: widget.height - 4,
                  color: colors.current,
                  onTap: _finish,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A playlist's five stars at the end of its row: a tap on one chooses it
/// (on the one that is the rating, no rating); a finger dragged over them
/// rates as it goes, and the rating is kept where it is let go.
class PlaylistStars extends StatefulWidget {
  const PlaylistStars({
    required this.stars,
    required this.color,
    required this.size,
    required this.onRate,
    this.semanticLabel,
    super.key,
  });

  /// The rating, 0 to [maxRating].
  final int stars;
  final Color color;

  /// The font size of the row, which the stars follow.
  final double size;
  final String? semanticLabel;
  final ValueChanged<int> onRate;

  @override
  State<PlaylistStars> createState() => _PlaylistStarsState();
}

class _PlaylistStarsState extends State<PlaylistStars> {
  /// The rating under the finger while it drags, else null.
  int? _dragged;

  double get _glyph => widget.size * 1.3;
  static const double _margin = 12;
  double get _width => _glyph * maxRating;

  /// The stars end at the right of the box, after a margin on its left.
  int _at(double dx) => ((dx - _margin) / _glyph).ceil().clamp(0, maxRating);

  @override
  Widget build(BuildContext context) {
    final shown = _dragged ?? widget.stars;
    return Semantics(
      button: true,
      label: widget.semanticLabel,
      value: "$shown / $maxRating",
      onTap: () => widget.onRate(widget.stars),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: (details) {
          final stars = _at(details.localPosition.dx);
          // The star that is the rating, tapped again, takes it away.
          widget.onRate(stars == widget.stars ? 0 : stars);
        },
        onHorizontalDragStart: (details) =>
            setState(() => _dragged = _at(details.localPosition.dx)),
        onHorizontalDragUpdate: (details) =>
            setState(() => _dragged = _at(details.localPosition.dx)),
        onHorizontalDragCancel: () => setState(() => _dragged = null),
        onHorizontalDragEnd: (_) {
          final stars = _dragged;
          setState(() => _dragged = null);
          if (stars != null && stars != widget.stars) widget.onRate(stars);
        },
        child: SizedBox(
          width: _width + _margin,
          height: double.infinity,
          child: Align(
            alignment: Alignment.centerRight,
            child: ExcludeSemantics(
              child: SizedBox(
                width: _width,
                child: Row(
                  children: [
                    for (var star = 1; star <= maxRating; star++)
                      SizedBox(
                        width: _glyph,
                        child: Text(
                          star <= shown ? "\u2605" : "\u2606",
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          softWrap: false,
                          style: TextStyle(
                            color: star <= shown
                                ? widget.color
                                : widget.color.withAlpha(110),
                            fontSize: widget.size + 2,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A small icon button at the end of the row that names a playlist.
class _RowIconButton extends StatelessWidget {
  const _RowIconButton({
    required this.icon,
    required this.label,
    required this.size,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final double size;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox(
        width: size,
        height: size,
        child: PlatformGlyph(icon, size: 18, color: color),
      ),
    ),
  );
}

/// The button at the end of a row, by touch, for what a long press on the row
/// opens too.
class RowMenuButton extends StatelessWidget {
  const RowMenuButton({required this.color, required this.onTap, super.key});

  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: LibraryBrowserLocalizations.of(context).mlRowMore,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox(
        width: 40,
        height: 44,
        child: PlatformGlyph(Icons.more_horiz, size: 20, color: color),
      ),
    ),
  );
}

/// Marks the strip of buttons that has only one line to be on.
class _OneLine extends InheritedWidget {
  const _OneLine({required super.child});

  @override
  bool updateShouldNotify(_OneLine oldWidget) => false;
}

/// The source picked, as a button that lists those of the [open] section, and
/// the buttons that add to them at the right.
class _SourceLine extends StatelessWidget {
  const _SourceLine({
    required this.colors,
    required this.open,
    required this.selectedId,
    required this.onSource,
    required this.sourceMenu,
    this.onAddPodcast,
  });

  final PlEditConfig colors;
  final LibrarySourceSection open;
  final String selectedId;
  final ValueChanged<String> onSource;
  final VoidCallback? Function(LibrarySource source) sourceMenu;

  /// Finds a podcast, in place of the section's own add rows.
  final VoidCallback? onAddPodcast;

  @override
  Widget build(BuildContext context) {
    final l10n = LibraryBrowserLocalizations.of(context);
    final picked = open.sources.where((s) => s.id == selectedId).firstOrNull;
    final find = onAddPodcast;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 4,
        children: [
          Expanded(
            child: switch (open.sources) {
              [] => Center(child: Text(l10n.mlSectionNoSources)),
              // Nothing to choose from: the source's name, with its menu.
              [final only] => _SourceName(
                colors: colors,
                source: only,
                kind: open.kind,
                menu: sourceMenu(only),
              ),
              _ => _SourcePicker(
                colors: colors,
                open: open,
                picked: picked,
                onSource: onSource,
                sourceMenu: sourceMenu,
              ),
            },
          ),
          if (find != null)
            _AddButton(
              key: const ValueKey("add-podcast-button"),
              colors: colors,
              icon: Icons.add,
              label: l10n.mlAddPodcast,
              onTap: find,
            )
          else
            for (final action in open.actions)
              // Under the empty message, in a section with no sources.
              if (!(action.inPane && open.sources.isEmpty))
                _AddButton(
                  key: ValueKey("action:${action.label}"),
                  colors: colors,
                  icon: action.icon ?? Icons.add,
                  label: action.label,
                  onTap: action.enabled ? action.onTap : null,
                ),
        ],
      ),
    );
  }
}

/// The one source of a section, named, with its menu where it has one.
class _SourceName extends StatelessWidget {
  const _SourceName({
    required this.colors,
    required this.source,
    required this.kind,
    required this.menu,
  });

  final PlEditConfig colors;
  final LibrarySource source;
  final LibrarySourceKind kind;
  final VoidCallback? menu;

  @override
  Widget build(BuildContext context) => GestureDetector(
    key: const ValueKey("source-name"),
    behavior: HitTestBehavior.opaque,
    onLongPress: menu,
    child: Padding(
      padding: const EdgeInsets.only(left: 12),
      child: Row(
        spacing: 8,
        children: [
          _SourceIcon(source: source, kind: kind, color: colors.current),
          Expanded(
            child: Text(
              source.label,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.fade,
              style: TextStyle(color: colors.current, fontSize: 14),
            ),
          ),
          if (menu case final menu?)
            RowMenuButton(
              key: ValueKey("source-more:${source.id}"),
              color: colors.normal,
              onTap: menu,
            ),
        ],
      ),
    ),
  );
}

/// The source picked, as a button with the section's sources dropping from
/// it, or rising where there is more room above.
class _SourcePicker extends StatefulWidget {
  const _SourcePicker({
    required this.colors,
    required this.open,
    required this.picked,
    required this.onSource,
    required this.sourceMenu,
  });

  final PlEditConfig colors;
  final LibrarySourceSection open;
  final LibrarySource? picked;
  final ValueChanged<String> onSource;
  final VoidCallback? Function(LibrarySource source) sourceMenu;

  @override
  State<_SourcePicker> createState() => _SourcePickerState();
}

class _SourcePickerState extends State<_SourcePicker> {
  final _menu = MenuController();

  /// The room on the roomier side of the button, which the list scrolls in.
  double _room = 320;

  void _toggle() {
    if (_menu.isOpen) return _menu.close();
    final box = context.findRenderObject()! as RenderBox;
    final overlay =
        Overlay.of(context, rootOverlay: true).context.findRenderObject()!
            as RenderBox;
    final top = box.localToGlobal(Offset.zero, ancestor: overlay).dy;
    final inset = MediaQuery.paddingOf(context);
    final below = overlay.size.height - inset.bottom - top - box.size.height;
    setState(() => _room = max(below, top - inset.top) - 8);
    _menu.open();
  }

  @override
  Widget build(BuildContext context) {
    final colors = widget.colors;
    final l10n = LibraryBrowserLocalizations.of(context);
    final picked = widget.picked;
    final label = picked?.label ?? l10n.mlPickSource;
    // The app's own look, as its other menus: the library's skin colors
    // theme only the library.
    final theme = Theme.of(
      Navigator.maybeOf(context, rootNavigator: true)?.context ?? context,
    );
    return LayoutBuilder(
      builder: (context, constraints) => Theme(
        data: theme,
        child: MenuAnchor(
          controller: _menu,
          // Over the whole screen: the library's own overlay ends where it
          // does, which would cut the list off.
          useRootOverlay: true,
          consumeOutsideTap: true,
          style: MenuStyle(
            minimumSize: WidgetStatePropertyAll(Size(constraints.maxWidth, 0)),
            maximumSize: WidgetStatePropertyAll(
              Size(constraints.maxWidth, _room),
            ),
          ),
          menuChildren: [
            for (final source in widget.open.sources)
              GestureDetector(
                onLongPress: switch (widget.sourceMenu(source)) {
                  final menu? => () {
                    _menu.close();
                    menu();
                  },
                  null => null,
                },
                child: SizedBox(
                  width: constraints.maxWidth,
                  child: MenuItemButton(
                    key: ValueKey("source:${source.id}"),
                    // Plain rows: no outline of the theme's around each.
                    style: const ButtonStyle(
                      side: WidgetStatePropertyAll(BorderSide.none),
                      shape: WidgetStatePropertyAll(RoundedRectangleBorder()),
                    ),
                    leadingIcon: _SourceIcon(
                      source: source,
                      kind: widget.open.kind,
                      color: theme.colorScheme.onSurface,
                    ),
                    trailingIcon: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (source.id == picked?.id)
                          const PlatformGlyph(Icons.check),
                        if (widget.sourceMenu(source) case final menu?)
                          IconButton(
                            key: ValueKey("source-more:${source.id}"),
                            tooltip: l10n.mlRowMore,
                            icon: const PlatformGlyph(Icons.more_horiz),
                            onPressed: () {
                              _menu.close();
                              menu();
                            },
                          ),
                      ],
                    ),
                    onPressed: () => widget.onSource(source.id),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: max(0, constraints.maxWidth - 160),
                      ),
                      child: Text(
                        source.label,
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.fade,
                      ),
                    ),
                  ),
                ),
              ),
          ],
          builder: (context, menu, child) => Semantics(
            button: true,
            expanded: menu.isOpen,
            label: label,
            excludeSemantics: true,
            child: GestureDetector(
              key: const ValueKey("source-picker"),
              behavior: HitTestBehavior.opaque,
              onTap: _toggle,
              onLongPress: picked == null ? null : widget.sourceMenu(picked),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: barRadius,
                  color: colors.selectedBg,
                  border: Border.all(color: colors.normal.withAlpha(200)),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    spacing: 8,
                    children: [
                      if (picked != null)
                        _SourceIcon(
                          source: picked,
                          kind: widget.open.kind,
                          color: colors.current,
                        ),
                      Expanded(
                        child: Text(
                          label,
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: colors.current,
                            fontSize: 14,
                          ),
                        ),
                      ),
                      PlatformGlyph(
                        Icons.arrow_drop_down,
                        size: 22,
                        color: colors.current,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The logo of a source's server, or an icon for one of no server.
class _SourceIcon extends StatelessWidget {
  const _SourceIcon({
    required this.source,
    required this.kind,
    required this.color,
  });

  final LibrarySource source;
  final LibrarySourceKind kind;
  final Color color;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox.square(
      dimension: SourceTabs.logoWidth,
      child: Center(
        child: switch (source.type) {
          final type? => SourceTypeLogo(
            type,
            width: SourceTabs.logoWidth,
            textColor: color,
            iconColor: color,
          ),
          null => PlatformGlyph(
            sourceIcon(source, kind),
            size: SourceTabs.logoWidth,
            color: color,
          ),
        },
      ),
    ),
  );
}

/// A square button at the right of the source line.
class _AddButton extends StatelessWidget {
  const _AddButton({
    required this.colors,
    required this.icon,
    required this.label,
    required this.onTap,
    super.key,
  });

  final PlEditConfig colors;
  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    enabled: onTap != null,
    label: label,
    excludeSemantics: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: barRadius,
          color: colors.normalBg,
          border: Border.all(color: colors.normal.withAlpha(90)),
        ),
        child: SizedBox(
          width: compactTarget,
          child: PlatformGlyph(
            icon,
            size: 20,
            color: colors.normal.withAlpha(onTap == null ? 90 : 255),
          ),
        ),
      ),
    ),
  );
}
