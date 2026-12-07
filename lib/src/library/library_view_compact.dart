part of "library_view.dart";

/// What a phone's library has over the tablet's: bigger targets, and the
/// layout, sort and filters behind one View button, in a sheet with words
/// instead of a line of glyphs. It is chosen by the library's width alone
/// ([LibraryView.sourcesOnTop]), so a window that grows or shrinks across the
/// breakpoint changes layout with its state (source, search, sort, layout,
/// selection) kept, the same view building both.
const double _compactTarget = 48;

/// What the View sheet holds, of the source shown.
class _ViewSpec {
  const _ViewSpec({
    required this.localizations,
    required this.colors,
    this.layouts,
    this.sortChoices = const [],
    this.filters,
    this.onRefresh,
  });

  final AppLocalizations localizations;
  final PlEditConfig colors;

  /// The layouts to pick from.
  final _LayoutButtons? layouts;

  /// The columns to sort by, with the direction on the one sorted by.
  final List<NativeMenuItem> sortChoices;

  /// Filters such as hiding what was listened to.
  final Widget? filters;

  /// Reads the source anew.
  final VoidCallback? onRefresh;

  /// Opens the sheet from [context], which is in the touch library.
  Future<void> show(BuildContext context) {
    final touch = _Touch.maybeOf(context);
    final l = localizations;
    final font = colors.fontName.isEmpty ? "Arial" : colors.fontName;
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: colors.normalBg,
      shape: Border(top: BorderSide(color: colors.normal, width: 2)),
      builder: (sheet) {
        void close() => Navigator.of(sheet).pop();
        Widget heading(String text) => Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
          child: Text(
            text.toUpperCase(),
            style: TextStyle(
              color: colors.normal.withAlpha(170),
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.2,
            ),
          ),
        );
        final content = Material(
          color: colors.normalBg,
          textStyle: TextStyle(color: colors.normal, fontFamily: font),
          child: SafeArea(
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
                    child: Text(
                      l.mlTouchView,
                      style: TextStyle(
                        color: colors.current,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  if (layouts case final layouts?) ...[
                    heading(l.mlTouchViewLayout),
                    layouts.forSheet(close),
                  ],
                  if (sortChoices.isNotEmpty) ...[
                    heading(l.mlTouchViewSort),
                    for (final choice in sortChoices)
                      _SheetRow(
                        key: ValueKey("view-sort:${choice.label}"),
                        colors: colors,
                        label: choice.label,
                        on: choice.checked,
                        onTap: () {
                          close();
                          choice.onSelected?.call();
                        },
                      ),
                  ],
                  if (filters case final filters?) ...[
                    heading(l.mlTouchViewFilters),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      // A filter was chosen: the sheet has done its part.
                      child: Listener(
                        onPointerUp: (_) => scheduleMicrotask(close),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: filters,
                          ),
                        ),
                      ),
                    ),
                  ],
                  if (onRefresh case final refresh?) ...[
                    const SizedBox(height: 8),
                    _SheetRow(
                      key: const ValueKey("view-refresh"),
                      colors: colors,
                      label: l.mlTouchRefresh,
                      icon: Icons.refresh,
                      onTap: () {
                        close();
                        refresh();
                      },
                    ),
                  ],
                  const SizedBox(height: 8),
                ],
              ),
            ),
          ),
        );
        if (touch == null) return content;
        return _Touch(
          short: touch.short,
          selecting: touch.selecting,
          onSelecting: touch.onSelecting,
          onSelectAll: touch.onSelectAll,
          child: content,
        );
      },
    );
  }
}

/// A row of the View sheet: an icon, what it says, and a tick when it is the
/// choice made.
class _SheetRow extends StatelessWidget {
  const _SheetRow({
    required this.colors,
    required this.label,
    required this.onTap,
    this.on = false,
    this.icon,
    super.key,
  });

  final PlEditConfig colors;
  final String label;
  final VoidCallback onTap;
  final bool on;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final color = on ? colors.current : colors.normal;
    return Semantics(
      button: true,
      selected: on,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ColoredBox(
          color: on ? colors.selectedBg : colors.normalBg,
          child: SizedBox(
            height: _compactTarget,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                children: [
                  if (icon != null) ...[
                    ExcludeSemantics(child: Icon(icon, size: 20, color: color)),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: color,
                        fontSize: 16,
                        fontWeight: on ? FontWeight.bold : null,
                      ),
                    ),
                  ),
                  if (on)
                    ExcludeSemantics(
                      child: Icon(Icons.check, size: 20, color: color),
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

/// The layouts as rows with their names, for the View sheet.
Widget _layoutSheetRows(_LayoutButtons buttons) => _SheetLayouts(buttons);

class _SheetLayouts extends StatefulWidget {
  const _SheetLayouts(this.buttons);

  final _LayoutButtons buttons;

  @override
  State<_SheetLayouts> createState() => _SheetLayoutsState();
}

class _SheetLayoutsState extends State<_SheetLayouts> {
  /// The cover width while the slider is dragged: the sheet isn't rebuilt by
  /// the library meanwhile.
  double? _size;

  static const _icons = {
    MusicLayout.tracks: Icons.view_list,
    MusicLayout.browser: Icons.view_sidebar,
    MusicLayout.split: Icons.view_agenda,
    MusicLayout.covers: Icons.grid_view,
  };

  @override
  Widget build(BuildContext context) {
    final b = widget.buttons;
    final colors = b.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final own in [
          MusicLayout.tracks,
          MusicLayout.browser,
          MusicLayout.split,
          MusicLayout.covers,
        ])
          if (b.layouts.contains(own)) ...[
            _SheetRow(
              key: ValueKey("view-layout:${own.name}"),
              colors: colors,
              label: b._labelOf(own),
              icon: _icons[own],
              on: b.layout == own,
              onTap: () {
                b.onLayout(own);
                b.onPicked?.call();
              },
            ),
            if (own == MusicLayout.covers &&
                b.layout == own &&
                b.onCoverSize != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 4, 14, 8),
                child: Row(
                  children: [
                    Text(b.localizations.mlCoverSize),
                    const SizedBox(width: 12),
                    Expanded(
                      child: SizedBox(
                        height: _compactTarget,
                        child: _SizeSlider(
                          colors: colors,
                          value:
                              _size ??
                              b.coverSize ??
                              CoverGrid.defaultTileWidth,
                          min: CoverGrid.minTileWidth,
                          max: CoverGrid.maxTileWidth,
                          onChanged: (size) {
                            setState(() => _size = size);
                            b.onCoverSize!(size);
                          },
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
      ],
    );
  }
}

/// The View button, beside the search field.
class _ViewButton extends StatelessWidget {
  const _ViewButton({required this.colors, required this.spec});

  final PlEditConfig colors;
  final _ViewSpec spec;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: GestureDetector(
      key: const ValueKey("library-view"),
      behavior: HitTestBehavior.opaque,
      onTap: () => unawaited(spec.show(context)),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.normalBg,
          border: Border.all(color: colors.normal.withAlpha(140)),
        ),
        child: SizedBox(
          height: _compactTarget,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ExcludeSemantics(
                  child: Icon(Icons.tune, size: 18, color: colors.normal),
                ),
                const SizedBox(width: 6),
                Text(
                  spec.localizations.mlTouchView,
                  maxLines: 1,
                  softWrap: false,
                  style: TextStyle(
                    color: colors.normal,
                    fontWeight: FontWeight.bold,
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
