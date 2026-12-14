import "dart:async";
import "dart:math";

import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_media_source/amped_media_source.dart" show maxRating;
import "package:flutter/services.dart" show TextCapitalization, TextInputAction;
import "package:flutter/widgets.dart";
import "package:material_ui/material_ui.dart" show Icons;

import "../widgets/empty_note.dart";
import "library_view_chrome.dart";
import "library_view_compact.dart";
import "library_view_controls.dart";
import "library_view_podcast.dart";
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
    if (touch.compact) return compactStatusRow(row, touch);
    return ActionBar(
      colors: row.colors,
      status: row.status,
      short: touch.short,
      buttons: statusButtons(row, touch),
    );
  }
}

/// The buttons of the bottom row by touch, outlined with an icon and a name,
/// as the library's other actions are: select (or done, and all or none while
/// selecting), then enqueue and play. [height] is theirs when not the usual.
List<Widget> statusButtons(StatusRow row, Touch touch) {
  final l = row.localizations;
  final colors = row.colors;
  return [
    if (touch.selecting) ...[
      OutlinedIconButton(
        key: const ValueKey("library-select-all"),
        colors: colors,
        icon: touch.allSelected ? Icons.deselect : Icons.select_all,
        label: touch.allSelected ? l.mlTouchNone : l.mlTouchAll,
        semantics: touch.allSelected ? l.selectNone : l.selectAll,
        onTap: touch.onSelectAll,
      ),
      OutlinedIconButton(
        key: const ValueKey("library-select"),
        colors: colors,
        icon: Icons.check,
        label: l.mlTouchDone,
        onTap: touch.onSelecting,
      ),
    ] else
      OutlinedIconButton(
        key: const ValueKey("library-select"),
        colors: colors,
        icon: Icons.checklist,
        label: l.mlTouchSelect,
        onTap: touch.onSelecting,
      ),
    OutlinedIconButton(
      key: const ValueKey("library-enqueue"),
      colors: colors,
      icon: Icons.playlist_add,
      label: row.enqueueText,
      onTap: row.enabled ? row.onEnqueue : null,
    ),
    OutlinedIconButton(
      key: const ValueKey("library-play"),
      colors: colors,
      icon: Icons.play_arrow,
      label: row.playText,
      onTap: row.enabled ? row.onPlay : null,
    ),
  ];
}

/// Buttons on one line, which scrolls sideways where they are too many for the
/// width.
class ButtonStrip extends StatelessWidget {
  const ButtonStrip({required this.children, this.spacing = 6, super.key});

  final List<Widget> children;
  final double spacing;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      spacing: spacing,
      children: children,
    ),
  );
}

/// The bar under a list by touch, the same on every tab: an optional status
/// on a line of its own, and under it the [buttons] on one line, left-aligned,
/// which scrolls sideways where they do not fit. In a [short] window the
/// status and the buttons share the line.
class ActionBar extends StatelessWidget {
  const ActionBar({
    required this.colors,
    required this.buttons,
    this.status,
    this.short = false,
    super.key,
  });

  final PlEditConfig colors;
  final Widget? status;
  final List<Widget> buttons;
  final bool short;

  @override
  Widget build(BuildContext context) {
    final strip = ButtonStrip(children: buttons);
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
                  Flexible(flex: 3, child: strip),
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
/// section, and below them the sources of the open one, in a line that is
/// swiped through. A tab goes back to the source last picked in it, or to its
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
  });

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

    Widget scrolling(ScrollController controller, Widget child, {Key? key}) =>
        ScrollConfiguration(
          behavior: ScrollConfiguration.of(
            context,
          ).copyWith(scrollbars: false, overscroll: false),
          child: SingleChildScrollView(
            key: key,
            controller: controller,
            scrollDirection: Axis.horizontal,
            child: child,
          ),
        );

    Widget tab(LibrarySourceSection section, double width) {
      final active = section.id == open.id;
      final color = active ? colors.current : colors.normal;
      return Semantics(
        key: active ? _openTab : null,
        button: true,
        selected: active,
        child: GestureDetector(
          key: ValueKey("section:${section.id}"),
          behavior: HitTestBehavior.opaque,
          onTap: () => _openSection(section),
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
                        Icon(
                          sectionIcon(section.kind),
                          size: short ? 14 : (compact ? 20 : 17),
                          color: color,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          sectionHeading(widget.localizations, section),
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

    Widget chip(
      Key key,
      String label,
      Widget Function(Color color) leading,
      VoidCallback onTap, {
      bool picked = false,
      VoidCallback? onLongPress,
      Widget? trailing,
    }) {
      final color = picked ? colors.current : colors.normal;
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
        child: Semantics(
          button: true,
          selected: picked,
          child: GestureDetector(
            key: key,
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

    Widget icon(IconData data, Color color) =>
        Icon(data, size: SourceTabs.logoWidth - 2, color: color);

    final options = [
      for (final source in open.sources)
        KeyedSubtree(
          key: source.id == widget.selectedId ? _selected : null,
          child: chip(
            ValueKey("source:${source.id}"),
            source.label,
            (color) => switch (source.type) {
              final type? => SourceTypeLogo(
                type,
                width: SourceTabs.logoWidth,
                textColor: color,
                iconColor: color,
              ),
              null => icon(sourceIcon(source, open.kind), color),
            },
            () => widget.onSource(source.id),
            picked: source.id == widget.selectedId,
            onLongPress: widget.sourceMenu(source),
          ),
        ),
      for (final action in open.actions)
        // Under the empty message, in a section with no sources.
        if (!(action.inPane && open.sources.isEmpty))
          chip(
            ValueKey("action:${action.label}"),
            action.label,
            (color) => icon(action.icon ?? Icons.add, color),
            action.onTap,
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
              final width = max(
                SourceTabs.minTabWidth,
                box.maxWidth / widget.sections.length,
              );
              return scrolling(
                _tabScroll,
                Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final section in widget.sections) tab(section, width),
                  ],
                ),
              );
            },
          ),
        ),
        // A section with no sources says so in the pane below, with the
        // buttons that add some.
        if (listing ||
            (open.sources.isEmpty && open.actions.every((a) => a.inPane)))
          DecoratedBox(
            decoration: BoxDecoration(border: Border(bottom: line)),
            child: const SizedBox(height: 0),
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
              child: scrolling(
                // Each section starts at its own start.
                key: ValueKey("options:${open.id}"),
                _optionScroll,
                Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(width: 2),
                    if (options.isEmpty)
                      Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: Text(widget.localizations.mlSectionNoSources),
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

    Widget row({
      required Key key,
      required IconData icon,
      required String label,
      required VoidCallback onTap,
      bool picked = false,
      VoidCallback? onLongPress,
      Widget? trailing,
    }) {
      final color = picked ? colors.current : colors.normal;
      return Semantics(
        button: true,
        selected: picked,
        child: GestureDetector(
          key: key,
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
                    ExcludeSemantics(child: Icon(icon, size: 16, color: color)),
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
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    final ratings = RatingScope.of(context);
    Widget? starsOf(LibrarySource source, {required bool picked}) {
      final id = source.playlistId;
      if (id == null || ratings == null) return null;
      final key = SavedPlaylist.ratingKeyOf(id);
      return PlaylistStars(
        key: ValueKey("stars:${source.id}"),
        stars: ratings.ratingOf(key),
        color: picked ? colors.current : colors.normal,
        size: size,
        semanticLabel: source.label,
        onRate: (stars) => unawaited(ratings.rate([key], stars)),
      );
    }

    Widget button({
      required Key key,
      required IconData icon,
      required String label,
      required VoidCallback? onTap,
      String? semantics,
    }) => OutlinedIconButton(
      key: key,
      colors: colors,
      icon: icon,
      label: label,
      onTap: onTap,
      semantics: semantics,
    );

    return ColoredBox(
      color: colors.normalBg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: section.sources.isEmpty && !naming
                ? EmptyNote(
                    key: const ValueKey("library-empty-section"),
                    localizations.mlSectionNoSources,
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
                          row(
                            key: ValueKey("source:${source.id}"),
                            icon: Icons.queue_music,
                            label: source.label,
                            onTap: () => onSource(source.id),
                            picked: !naming && source.id == selectedId,
                            onLongPress: sourceMenu(source),
                            trailing: starsOf(
                              source,
                              picked: !naming && source.id == selectedId,
                            ),
                          ),
                    ],
                  ),
          ),
          // What is done to the playlists as a whole: a new one, the queue
          // saved, a file imported.
          ActionBar(
            colors: colors,
            buttons: [
              for (final action in section.actions)
                button(
                  key: ValueKey("action:${action.label}"),
                  icon: action.icon ?? Icons.add,
                  label: action.shortLabel ?? action.label,
                  semantics: action.label,
                  onTap: action.enabled ? action.onTap : null,
                ),
            ],
          ),
        ],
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
                  ExcludeSemantics(child: Icon(icon, size: 16, color: color)),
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
    Widget icon(IconData data, String label, VoidCallback onTap) => Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          width: widget.height - 4,
          height: widget.height - 4,
          child: Icon(data, size: 18, color: colors.current),
        ),
      ),
    );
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
                  child: Icon(widget.icon, size: 16, color: colors.normal),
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
                icon(
                  Icons.close,
                  widget.cancelLabel,
                  () => _finish(keep: false),
                ),
                icon(Icons.check, widget.confirmLabel, _finish),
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
