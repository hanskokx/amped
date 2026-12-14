import "dart:async";
import "dart:math";

import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:flutter/widgets.dart";
import "package:material_ui/material_ui.dart" show Icons;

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
    final buttons = statusButtons(row, touch);
    // In a short window the status and the buttons share one line.
    if (touch.short) {
      return Padding(
        padding: const EdgeInsets.all(2),
        child: Row(
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: row.status,
              ),
            ),
            const SizedBox(width: 4),
            Flexible(flex: 3, child: statusButtonRow(buttons)),
          ],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.all(6),
      child: Column(
        // The status has a line of its own: the buttons take most of the
        // width of a narrow screen.
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 6,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: row.status,
          ),
          ButtonStrip(spacing: 6, children: buttons),
        ],
      ),
    );
  }
}

/// The buttons of the bottom row by touch, outlined with an icon and a name,
/// as the library's other actions are: select (or done, and all or none while
/// selecting), then enqueue and play. [height] is theirs when not the usual.
List<Widget> statusButtons(StatusRow row, Touch touch, {double? height}) {
  final l = row.localizations;
  final colors = row.colors;
  return [
    if (touch.selecting) ...[
      OutlinedIconButton(
        key: const ValueKey("library-select-all"),
        colors: colors,
        height: height,
        icon: touch.allSelected ? Icons.deselect : Icons.select_all,
        label: touch.allSelected ? l.mlTouchNone : l.mlTouchAll,
        semantics: touch.allSelected ? l.selectNone : l.selectAll,
        onTap: touch.onSelectAll,
      ),
      OutlinedIconButton(
        key: const ValueKey("library-select"),
        colors: colors,
        height: height,
        icon: Icons.check,
        label: l.mlTouchDone,
        onTap: touch.onSelecting,
      ),
    ] else
      OutlinedIconButton(
        key: const ValueKey("library-select"),
        colors: colors,
        height: height,
        icon: Icons.checklist,
        label: l.mlTouchSelect,
        onTap: touch.onSelecting,
      ),
    OutlinedIconButton(
      key: const ValueKey("library-enqueue"),
      colors: colors,
      height: height,
      icon: Icons.playlist_add,
      label: row.enqueueText,
      onTap: row.enabled ? row.onEnqueue : null,
    ),
    OutlinedIconButton(
      key: const ValueKey("library-play"),
      colors: colors,
      height: height,
      active: true,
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

/// [buttons] on one line, smaller in a box too narrow for them all.
Widget statusButtonRow(List<Widget> buttons) => FittedBox(
  fit: BoxFit.scaleDown,
  child: Row(
    mainAxisSize: MainAxisSize.min,
    spacing: 4,
    children: buttons,
  ),
);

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
        if (listing)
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
  });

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
    final line = BorderSide(color: colors.normal.withAlpha(90));

    Widget row({
      required Key key,
      required IconData icon,
      required String label,
      required VoidCallback onTap,
      bool picked = false,
      VoidCallback? onLongPress,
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
                  ],
                ),
              ),
            ),
          ),
        ),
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
            child: section.sources.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(10),
                    child: Text(
                      key: const ValueKey("library-empty-section"),
                      localizations.mlSectionNoSources,
                      style: TextStyle(color: colors.normal, fontSize: size),
                    ),
                  )
                : ListView(
                    children: [
                      for (final source in section.sources)
                        row(
                          key: ValueKey("source:${source.id}"),
                          icon: Icons.queue_music,
                          label: source.label,
                          onTap: () => onSource(source.id),
                          picked: source.id == selectedId,
                          onLongPress: sourceMenu(source),
                        ),
                    ],
                  ),
          ),
          // What is done to the playlists as a whole: a new one, the queue
          // saved, a file imported. A line is started where the next would
          // not fit, so the names stay whole in a narrow pane.
          DecoratedBox(
            decoration: BoxDecoration(border: Border(top: line)),
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: ButtonStrip(
                children: [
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
            ),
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
    super.key,
  });

  final PlEditConfig colors;
  final IconData icon;
  final String label;
  final VoidCallback? onTap;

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
          child: SizedBox(
            height: height ?? (compact ? compactTarget - 8 : 34),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ExcludeSemantics(child: Icon(icon, size: 16, color: color)),
                  const SizedBox(width: 6),
                  Flexible(
                    child: ExcludeSemantics(
                      child: Text(
                        label,
                        maxLines: 1,
                        softWrap: false,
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
