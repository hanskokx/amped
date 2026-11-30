part of "library_view.dart";

/// What fingers need of the library: taller rows, bigger buttons, and the
/// ways to select that a mouse has with Ctrl and Shift.
const double _touchRowHeight = 32;
const double _touchHeaderHeight = 30;
const double _touchButtonHeight = 30;

/// How much bigger than on the desktop the text is.
const double _touchTextScale = 1.2;

/// The widest the system's own text size makes it still bigger, so that the
/// rows, which have a fixed height, keep holding it.
const double _touchMaxSystemScale = 1.15;

/// Room for five stars at the touch text size.
const double _touchRatingWidth = 76;

/// The least width of the source tree, and of a dragged divider's target.
const double _touchMinTreeWidth = 150;
const double _touchDividerWidth = 14;

/// Shorter than this, there is no room for the details under the music.
const double _touchDetailsBelow = 260;

/// Shorter than this (a window among others), the search field and the
/// buttons share a line, and rows and bars are tighter.
const double _touchShortBelow = 420;
const double _shortRowHeight = 26;
const double _shortHeaderHeight = 24;
const double _shortBarHeight = 34;
const double _shortDividerWidth = 10;

/// Tells the library's parts that they are touched, and what selecting by
/// touch does.
class _Touch extends InheritedWidget {
  const _Touch({
    required this.short,
    required this.selecting,
    required this.onSelecting,
    required this.onSelectAll,
    required super.child,
  });

  /// Whether the library has little height.
  final bool short;

  /// Whether a tap adds to the selection or takes from it, as a Ctrl-click
  /// does.
  final bool selecting;
  final VoidCallback onSelecting;
  final VoidCallback onSelectAll;

  /// Null on the desktop.
  static _Touch? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_Touch>();

  static bool of(BuildContext context) => maybeOf(context) != null;

  @override
  bool updateShouldNotify(_Touch old) =>
      old.selecting != selecting || old.short != short;
}

double _rowHeightOf(BuildContext context) => switch (_Touch.maybeOf(context)) {
  null => _SkinList.rowHeight,
  _Touch(short: true) => _shortRowHeight,
  _ => _touchRowHeight,
};

double _headerHeightOf(BuildContext context) =>
    switch (_Touch.maybeOf(context)) {
      null => _headerHeight,
      _Touch(short: true) => _shortHeaderHeight,
      _ => _touchHeaderHeight,
    };

double _dividerWidthOf(BuildContext context) =>
    switch (_Touch.maybeOf(context)) {
      null => _PaneDivider.width,
      _Touch(short: true) => _shortDividerWidth,
      _ => _touchDividerWidth,
    };

/// A button of the library as fingers find it.
class _TouchButton extends StatelessWidget {
  const _TouchButton({
    required this.colors,
    required this.label,
    required this.onTap,
    this.semanticLabel,
    this.enabled = true,
    this.active = false,
    super.key,
  });

  final PlEditConfig colors;
  final String label;

  /// What a glyph [label] means.
  final String? semanticLabel;
  final VoidCallback onTap;
  final bool enabled;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final color = active ? colors.current : colors.normal;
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
            color: active ? colors.selectedBg : colors.normalBg,
            border: Border.all(
              color: colors.normal.withAlpha(active ? 200 : 90),
            ),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minWidth: 36,
              minHeight: _touchButtonHeight,
              maxHeight: _touchButtonHeight,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 7),
              child: Center(
                widthFactor: 1,
                child: Text(
                  label,
                  maxLines: 1,
                  softWrap: false,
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
/// makes taps select several.
class _TouchStatusRow extends StatelessWidget {
  const _TouchStatusRow({required this.row, required this.touch});

  final _StatusRow row;
  final _Touch touch;

  /// What the status keeps of the width, beside the buttons.
  static const double _statusWidth = 56;

  @override
  Widget build(BuildContext context) {
    final l = row.localizations;
    final buttons = [
      _TouchButton(
        key: const ValueKey("library-select"),
        colors: row.colors,
        label: l.mlTouchSelect,
        active: touch.selecting,
        onTap: touch.onSelecting,
      ),
      if (touch.selecting)
        _TouchButton(
          key: const ValueKey("library-select-all"),
          colors: row.colors,
          label: l.mlTouchAll,
          semanticLabel: l.selectAll,
          onTap: touch.onSelectAll,
        ),
      _TouchButton(
        key: const ValueKey("library-enqueue"),
        colors: row.colors,
        label: row.enqueueLabel,
        enabled: row.enabled,
        onTap: row.onEnqueue,
      ),
      _TouchButton(
        key: const ValueKey("library-play"),
        colors: row.colors,
        label: row.playLabel,
        enabled: row.enabled,
        onTap: row.onPlay,
      ),
    ];
    return Padding(
      padding: const EdgeInsets.all(3),
      child: LayoutBuilder(
        builder: (context, box) => Row(
          children: [
            _TouchButton(
              key: const ValueKey("library-add"),
              colors: row.colors,
              label: "+",
              semanticLabel: row.addLabel,
              onTap: row.onAdd,
            ),
            const SizedBox(width: 6),
            Expanded(child: row.status),
            const SizedBox(width: 4),
            // Smaller in a box too narrow for them all.
            ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: max(0, box.maxWidth - 46 - _statusWidth),
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final (i, button) in buttons.indexed) ...[
                      if (i > 0) const SizedBox(width: 3),
                      button,
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The tree of sources laid on its side, above the library: the sections'
/// headings, which fold them as in the tree, each followed by its sources,
/// in one line that is swiped through. A long press on a playlist opens its
/// menu.
class _SourceBar extends StatefulWidget {
  const _SourceBar({
    required this.colors,
    required this.localizations,
    required this.sections,
    required this.collapsed,
    required this.selectedId,
    required this.onSection,
    required this.onSource,
    required this.onSourceMenu,
  });

  static const double height = 40;

  final PlEditConfig colors;
  final AppLocalizations localizations;
  final List<LibrarySourceSection> sections;
  final Set<String> collapsed;
  final String selectedId;
  final ValueChanged<String> onSection;
  final ValueChanged<String> onSource;
  final ValueChanged<LibrarySource> onSourceMenu;

  @override
  State<_SourceBar> createState() => _SourceBarState();
}

class _SourceBarState extends State<_SourceBar> {
  final ScrollController _scroll = ScrollController();
  final GlobalKey _selected = GlobalKey();

  /// The source that was last brought into view.
  String? _shown;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Brings the picked source into view, once for each pick: only this bar
  /// scrolls, not what it is in.
  void _reveal() {
    if (_shown == widget.selectedId) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _selected.currentContext?.findRenderObject();
      if (!mounted || target == null || !_scroll.hasClients) return;
      _shown = widget.selectedId;
      unawaited(_scroll.position.ensureVisible(target, alignment: 0.5));
    });
  }

  @override
  Widget build(BuildContext context) {
    _reveal();
    final colors = widget.colors;
    Widget heading(LibrarySourceSection section) {
      final folded = widget.collapsed.contains(section.id);
      return GestureDetector(
        key: ValueKey("section:${section.id}"),
        behavior: HitTestBehavior.opaque,
        onTap: () => widget.onSection(section.id),
        child: Padding(
          padding: const EdgeInsets.only(left: 8, right: 3),
          child: Center(
            child: Text(
              "${folded ? "▸" : "▾"} "
              "${_sectionHeading(widget.localizations, section)}",
              maxLines: 1,
              softWrap: false,
              style: TextStyle(
                color: colors.normal,
                fontSize: 11,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
      );
    }

    Widget chip(
      Key key,
      String label,
      VoidCallback onTap, {
      bool picked = false,
      VoidCallback? onLongPress,
    }) => Padding(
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
              color: picked ? colors.selectedBg : colors.normalBg,
              border: Border.all(
                color: colors.normal.withAlpha(picked ? 200 : 90),
              ),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 40, maxWidth: 180),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Center(
                  widthFactor: 1,
                  child: Text(
                    label,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: picked ? colors.current : colors.normal,
                      fontSize: 11,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: colors.normal.withAlpha(90))),
      ),
      child: SizedBox(
        height: (_Touch.maybeOf(context)?.short ?? false)
            ? _shortBarHeight
            : _SourceBar.height,
        child: ScrollConfiguration(
          behavior: ScrollConfiguration.of(
            context,
          ).copyWith(scrollbars: false, overscroll: false),
          child: SingleChildScrollView(
            controller: _scroll,
            scrollDirection: Axis.horizontal,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final section in widget.sections) ...[
                  heading(section),
                  if (!widget.collapsed.contains(section.id)) ...[
                    for (final source in section.sources)
                      KeyedSubtree(
                        key: source.id == widget.selectedId ? _selected : null,
                        child: chip(
                          ValueKey("source:${source.id}"),
                          source.label,
                          () => widget.onSource(source.id),
                          picked: source.id == widget.selectedId,
                          onLongPress: source.playlistId == null
                              ? null
                              : () => widget.onSourceMenu(source),
                        ),
                      ),
                    for (final action in section.actions)
                      chip(
                        ValueKey("action:${action.label}"),
                        action.label,
                        action.onTap,
                      ),
                  ],
                ],
                const SizedBox(width: 8),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
