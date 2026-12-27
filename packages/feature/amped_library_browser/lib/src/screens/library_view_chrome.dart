import "dart:math";

import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:flutter/widgets.dart";
import "package:material_ui/material_ui.dart" show Icons;

import "../widgets/select_area.dart";
import "library_view_columns.dart";
import "library_view_compact.dart";
import "library_view_controls.dart";
import "library_view_toolbar.dart";
import "library_view_touch.dart";

/// A list of rows 14 high with the skin's scrollbar, scrolled a row at a
/// time by the wheel.
class SkinList extends StatefulWidget {
  const SkinList({
    super.key,
    required this.skin,
    required this.colors,
    required this.itemCount,
    required this.itemBuilder,
    this.controller,
    this.showScrollbar = true,
    this.itemHeight,
    this.picks,
  });

  static const double rowHeight = 22;

  /// How tall a row is by touch, when not as tall as the library's rows.
  final double? itemHeight;

  final ClassicSkinData? skin;
  final PlEditConfig colors;
  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;

  /// Scrolls the list, when something else (a scrollbar elsewhere) needs to
  /// follow it; the list makes its own otherwise.
  final ScrollController? controller;

  /// Whether the scrollbar is drawn beside the rows.
  final bool showScrollbar;

  /// What each row stands for, for a box drawn over them; null for rows
  /// that are not picked that way.
  final List<BoxPick?>? picks;

  @override
  State<SkinList> createState() => SkinListState();
}

class SkinListState extends State<SkinList> {
  ScrollController? _own;

  @override
  void dispose() {
    _own?.dispose();
    super.dispose();
  }

  ScrollController get _controller =>
      widget.controller ?? (_own ??= ScrollController());

  void _scrollRows(int rows) {
    if (!_controller.hasClients) return;
    final position = _controller.position;
    // Land on whole rows.
    final row = (position.pixels / SkinList.rowHeight).round() + rows;
    _controller.jumpTo(
      (row * SkinList.rowHeight).clamp(0, position.maxScrollExtent),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (Touch.of(context)) {
      final swiped = ScrollConfiguration(
        behavior: ScrollConfiguration.of(
          context,
        ).copyWith(scrollbars: false, overscroll: false),
        child: ListView.builder(
          controller: _controller,
          // Even a short list can be pulled down, to read the source anew.
          physics: const AlwaysScrollableScrollPhysics(
            parent: ClampingScrollPhysics(),
          ),
          padding: EdgeInsets.zero,
          itemCount: widget.itemCount,
          itemExtent: widget.itemHeight ?? rowHeightOf(context),
          itemBuilder: widget.itemBuilder,
        ),
      );
      return _BesideScrollbar(
        owner: widget,
        controller: _controller,
        rows: swiped,
      );
    }
    final rows = SkinWheelScroll(
      rowsPerNotch: 1,
      onScroll: _scrollRows,
      // Hide the platform scrollbar; the skinned one replaces it.
      child: ScrollConfiguration(
        behavior: ScrollConfiguration.of(
          context,
        ).copyWith(scrollbars: false, overscroll: false),
        child: ListView.builder(
          controller: _controller,
          // The wheel and the scrollbar do the scrolling.
          physics: const NeverScrollableScrollPhysics(),
          itemCount: widget.itemCount,
          itemExtent: SkinList.rowHeight,
          itemBuilder: widget.itemBuilder,
        ),
      ),
    );
    return _BesideScrollbar(
      owner: widget,
      controller: _controller,
      rows: switch (widget.picks) {
        final picks? => SelectArea(
          controller: _controller,
          geometry: const RowGeometry(SkinList.rowHeight),
          picks: picks,
          color: widget.colors.current,
          child: rows,
        ),
        null => rows,
      },
    );
  }
}

/// [rows] with their scrollbar, when it is shown.
class _BesideScrollbar extends StatelessWidget {
  const _BesideScrollbar({
    required this.owner,
    required this.controller,
    required this.rows,
  });

  final SkinList owner;
  final ScrollController controller;
  final Widget rows;

  @override
  Widget build(BuildContext context) {
    if (!owner.showScrollbar) return rows;
    // No bar in a list too narrow to hold it (a pane dragged nearly shut).
    // The list stays at one place in the tree either way: two lists on the
    // one controller, even for a frame, is an error.
    return LayoutBuilder(
      builder: (context, box) => Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: rows),
          if (box.maxWidth > SkinScrollbar.width)
            SizedBox(
              width: SkinScrollbar.width,
              child: ListScrollbar(
                skin: owner.skin,
                colors: owner.colors,
                controller: controller,
              ),
            ),
        ],
      ),
    );
  }
}

/// The scrollbar of a list: the skin's own, or one in the list colors for
/// skins that have none.
class ListScrollbar extends StatelessWidget {
  const ListScrollbar({
    super.key,
    required this.skin,
    required this.colors,
    required this.controller,
    this.axis = Axis.vertical,
  });

  final ClassicSkinData? skin;
  final PlEditConfig colors;
  final ScrollController controller;
  final Axis axis;

  @override
  Widget build(BuildContext context) => switch (skin) {
    final skin? => SkinScrollbar(
      skin: skin,
      controller: controller,
      axis: axis,
    ),
    null => ThemedScrollbar(
      colors: colors,
      controller: controller,
      axis: axis,
    ),
  };
}

/// The search text. An [EditableText] needs an [Overlay] for its selection
/// handles, which the embedded window doesn't have, so it gets its own.
class SearchField extends StatefulWidget {
  const SearchField({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.colors,
    this.fontSize = 11,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final PlEditConfig colors;
  final double fontSize;

  @override
  State<SearchField> createState() => SearchFieldState();
}

class SearchFieldState extends State<SearchField> {
  late final OverlayEntry _entry = OverlayEntry(
    builder: (context) => EditableText(
      controller: widget.controller,
      focusNode: widget.focusNode,
      style: TextStyle(
        color: legible(widget.colors),
        fontSize: widget.fontSize,
        fontFamily: widget.colors.fontName.isEmpty
            ? "Arial"
            : widget.colors.fontName,
      ),
      cursorColor: legible(widget.colors),
      backgroundCursorColor: widget.colors.selectedBg,
      selectionColor: widget.colors.selectedBg,
    ),
  );

  @override
  void didUpdateWidget(SearchField oldWidget) {
    super.didUpdateWidget(oldWidget);
    _entry.markNeedsBuild();
  }

  @override
  void dispose() {
    _entry
      ..remove()
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MouseRegion(
    cursor: SystemMouseCursors.text,
    child: Overlay(initialEntries: [_entry]),
  );
}

/// The search bar above a library, as the playlist's: a box with the hint in
/// it, a magnifier at its right end that gives way to a button that clears the
/// search once there is text to clear.
class LibrarySearchBar extends StatelessWidget {
  const LibrarySearchBar({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.colors,
    required this.hint,
    this.clearLabel,
    this.height = barHeight,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final PlEditConfig colors;

  /// What the empty box says.
  final String hint;

  /// What the clear button is called, for those who can't see it.
  final String? clearLabel;
  final double height;

  @override
  Widget build(BuildContext context) {
    final tint = colors.normal;
    final fontSize = height > barHeight ? 14.0 : 12.0;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final empty = controller.text.isEmpty;
        final button = height - 10;
        return SizedBox(
          height: height,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: barRadius,
              border: Border.all(color: tint.withAlpha(140)),
              color: colors.normalBg,
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(6, 0, 4, 0),
              child: Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: focusNode.requestFocus,
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Stack(
                          children: [
                            if (empty)
                              IgnorePointer(
                                child: Text(
                                  hint,
                                  maxLines: 1,
                                  style: TextStyle(
                                    color: tint.withAlpha(150),
                                    fontSize: fontSize,
                                  ),
                                ),
                              ),
                            SizedBox(
                              height: fontSize + 6,
                              child: SearchField(
                                controller: controller,
                                focusNode: focusNode,
                                colors: colors,
                                fontSize: fontSize,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  if (empty)
                    ExcludeSemantics(
                      child: SizedBox(
                        key: const ValueKey("library-search-icon"),
                        width: button,
                        height: button,
                        child: PlatformGlyph(
                          Icons.search,
                          size: button - 4,
                          color: tint,
                        ),
                      ),
                    )
                  else
                    Semantics(
                      button: true,
                      label: clearLabel,
                      excludeSemantics: clearLabel != null,
                      child: Tap(
                        behavior: HitTestBehavior.opaque,
                        onTap: controller.clear,
                        child: DecoratedBox(
                          key: const ValueKey("library-search-clear"),
                          decoration: BoxDecoration(
                            borderRadius: barRadius,
                            color: tint.withAlpha(30),
                            border: Border.all(color: tint.withAlpha(180)),
                          ),
                          child: SizedBox(
                            width: button,
                            height: button,
                            child: PlatformGlyph(
                              Icons.close,
                              size: button - 6,
                              color: colors.current,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// The bar between the artists and the tracks: drag it sideways to resize
/// the panes.
class PaneDivider extends StatelessWidget {
  const PaneDivider({super.key, required this.color, required this.onDrag});

  /// The width of the bar, a wider target than its line.
  static const double width = 5;

  final Color color;

  /// Called with how far the pointer moved sideways.
  final ValueChanged<double> onDrag;

  @override
  Widget build(BuildContext context) {
    final bar = SizedBox(
      width: dividerWidthOf(context),
      child: Center(
        // A clear line, not a hint of one.
        child: SizedBox(
          width: dividerLine,
          child: ColoredBox(color: color.withAlpha(215)),
        ),
      ),
    );
    if (Touch.of(context)) {
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onHorizontalDragUpdate: (details) => onDrag(details.delta.dx),
        child: bar,
      );
    }
    return MouseRegion(
      cursor: SystemMouseCursors.resizeColumn,
      child: Listener(
        behavior: HitTestBehavior.opaque,
        // Moves while a button is down; hovering is a different event.
        onPointerMove: (event) => onDrag(event.delta.dx),
        child: bar,
      ),
    );
  }
}

/// A scrollbar in the skin's list colours, for skins that have no scrollbar
/// bitmaps of their own: dragging the thumb scrolls, pressing the track
/// pages.
class ThemedScrollbar extends StatefulWidget {
  const ThemedScrollbar({
    super.key,
    required this.colors,
    required this.controller,
    this.axis = Axis.vertical,
  });

  final PlEditConfig colors;
  final ScrollController controller;
  final Axis axis;

  @override
  State<ThemedScrollbar> createState() => ThemedScrollbarState();
}

class ThemedScrollbarState extends State<ThemedScrollbar> {
  /// Where in the thumb the press was, while dragging.
  double? _grab;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_changed);
  }

  @override
  void didUpdateWidget(ThemedScrollbar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_changed);
      widget.controller.addListener(_changed);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_changed);
    super.dispose();
  }

  void _changed() => setState(() {});

  /// The thumb's top and height in a track of [track] pixels, or null when
  /// everything fits.
  (double, double)? _thumb(double track) {
    final controller = widget.controller;
    if (controller.positions.length != 1) return null;
    final position = controller.position;
    // Not before the list has been laid out once.
    if (!position.hasContentDimensions) return null;
    final max = position.maxScrollExtent;
    if (max <= 0) return null;
    final view = position.viewportDimension;
    final height = (track * view / (view + max))
        .clamp(min(16.0, track), track)
        .toDouble();
    return ((track - height) * position.pixels / max, height);
  }

  void _dragTo(double y, double track) {
    final thumb = _thumb(track);
    if (thumb == null) return;
    final position = widget.controller.position;
    final room = track - thumb.$2;
    if (room <= 0) return;
    final top = (y - (_grab ?? thumb.$2 / 2)).clamp(0.0, room);
    widget.controller.jumpTo(top / room * position.maxScrollExtent);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final horizontal = widget.axis == Axis.horizontal;
      final track = horizontal ? constraints.maxWidth : constraints.maxHeight;
      final thumb = _thumb(track);
      double along(Offset offset) => horizontal ? offset.dx : offset.dy;
      // The list's size changes (a new search, a resize) don't notify the
      // controller: look again once it has been laid out.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _thumb(track) != thumb) setState(() {});
      });
      return Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (event) {
          final thumb = _thumb(track);
          if (thumb == null) return;
          final y = along(event.localPosition);
          _grab = y >= thumb.$1 && y <= thumb.$1 + thumb.$2
              ? y - thumb.$1
              : null;
          if (_grab == null) _dragTo(y, track);
        },
        onPointerMove: (event) => _dragTo(along(event.localPosition), track),
        onPointerUp: (_) => _grab = null,
        onPointerCancel: (_) => _grab = null,
        child: CustomPaint(
          size: Size.infinite,
          painter: ThemedScrollbarPainter(
            thumb: thumb,
            track: widget.colors.normalBg,
            color: widget.colors.normal,
            horizontal: horizontal,
          ),
        ),
      );
    },
  );
}

class ThemedScrollbarPainter extends CustomPainter {
  const ThemedScrollbarPainter({
    required this.thumb,
    required this.track,
    required this.color,
    required this.horizontal,
  });

  final (double, double)? thumb;
  final Color track;
  final Color color;
  final bool horizontal;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = track);
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = color.withValues(alpha: 0.15),
    );
    final thumb = this.thumb;
    if (thumb == null) return;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        horizontal
            ? Rect.fromLTWH(thumb.$1 + 1, 1, thumb.$2 - 2, size.height - 2)
            : Rect.fromLTWH(1, thumb.$1 + 1, size.width - 2, thumb.$2 - 2),
        const Radius.circular(2),
      ),
      Paint()..color = color.withValues(alpha: 0.6),
    );
  }

  @override
  bool shouldRepaint(ThemedScrollbarPainter oldDelegate) =>
      horizontal != oldDelegate.horizontal ||
      thumb != oldDelegate.thumb ||
      track != oldDelegate.track ||
      color != oldDelegate.color;
}

/// Hands the rows of the track lists the ratings, which they show.
class RatingScope extends InheritedNotifier<Ratings> {
  const RatingScope({required super.notifier, required super.child, super.key});

  static Ratings? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<RatingScope>()?.notifier;
}
