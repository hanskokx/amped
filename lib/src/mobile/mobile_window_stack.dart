import "dart:async";
import "dart:convert";
import "dart:math";
import "dart:ui" show Offset, Rect, Size;

import "package:amped_core/amped_core.dart";
import "package:amped_skin/amped_skin.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter/foundation.dart";

/// The windows of the player on a phone or tablet.
const List<SkinWindow> stackWindows = [
  SkinWindow.main,
  SkinWindow.video,
  SkinWindow.eq,
  SkinWindow.pl,
  SkinWindow.vis,
  SkinWindow.albumArt,
  SkinWindow.library,
];

/// Where the player's windows are, in columns from the left and from the top
/// down, and the sizes the resizable ones were given. A phone held upright
/// shows the columns one under another. Closed windows keep their places.
class WindowStack extends ChangeNotifier {
  WindowStack();

  /// The playlist shares its column with the visualizer, which it makes room
  /// for until it is given a size. Without a playlist to fill the column, the
  /// visualizer does.
  static const List<List<SkinWindow>> defaultColumns = [
    [SkinWindow.main, SkinWindow.video, SkinWindow.eq],
    [SkinWindow.pl, SkinWindow.vis],
    [SkinWindow.albumArt],
    [SkinWindow.library],
  ];

  static const String prefsKey = "amped.mobile_window_stack";

  /// Every window of [stackWindows] once, with no empty column.
  List<List<SkinWindow>> get columns => _columns;
  List<List<SkinWindow>> _columns = defaultColumns;

  /// The sizes, in skin pixels, of the windows that were resized. A width of
  /// zero stands for the column's own.
  final Map<SkinWindow, Size> _sizes = {};

  Size? sizeOf(SkinWindow window) => _sizes[window];

  /// Takes [columns] as where the windows are. A caller that is already
  /// building them passes [notify] false.
  void arrange(List<List<SkinWindow>> columns, {bool notify = true}) {
    final tidied = tidy(columns);
    if (_same(tidied, _columns)) return;
    _columns = tidied;
    if (notify) notifyListeners();
    unawaited(save());
  }

  /// Gives [window] a [size]. A gesture passes [keep] false for each step and
  /// saves when it ends.
  void resize(SkinWindow window, Size size, {bool keep = true}) {
    if (_sizes[window] == size) return;
    _sizes[window] = size;
    notifyListeners();
    if (keep) unawaited(save());
  }

  Future<void> save() async {
    // Before the await, so a later change is saved by its own call.
    final value = jsonEncode({
      "columns": [
        for (final column in _columns) [for (final w in column) w.key],
      ],
      "sizes": {
        for (final MapEntry(:key, :value) in _sizes.entries)
          key.key: [value.width, value.height],
      },
    });
    await injector<KeyValueStore>().setString(prefsKey, value);
  }

  Future<void> load() async {
    final saved = injector<KeyValueStore>().getString(prefsKey);
    if (saved == null) return;
    try {
      final json = jsonDecode(saved) as Map<String, dynamic>;
      SkinWindow? named(Object? key) =>
          stackWindows.where((w) => w.key == key).firstOrNull;
      _columns = tidy([
        for (final column in json["columns"] as List<dynamic>)
          [for (final key in column as List<dynamic>) ?named(key)],
      ]);
      _sizes.clear();
      for (final MapEntry(:key, :value)
          in (json["sizes"] as Map<String, dynamic>).entries) {
        final window = named(key);
        if (window == null) continue;
        final [width, height] = value as List<dynamic>;
        _sizes[window] = Size(
          (width as num).toDouble(),
          (height as num).toDouble(),
        );
      }
      notifyListeners();
    } on Object {
      // What can't be read is as if nothing was saved.
      _columns = defaultColumns;
      _sizes.clear();
    }
  }

  /// [columns] with each window once and none empty. A window that is
  /// missing goes under the others.
  static List<List<SkinWindow>> tidy(List<List<SkinWindow>> columns) {
    final seen = <SkinWindow>{};
    final result = [
      for (final column in columns)
        [
          for (final window in column)
            if (stackWindows.contains(window) && seen.add(window)) window,
        ],
    ]..removeWhere((column) => column.isEmpty);
    for (final window in stackWindows) {
      if (seen.contains(window)) continue;
      if (result.isEmpty) result.add([]);
      result.last.add(window);
    }
    return result;
  }

  static bool _same(List<List<SkinWindow>> a, List<List<SkinWindow>> b) =>
      a.length == b.length &&
      [
        for (var i = 0; i < a.length; i++) listEquals(a[i], b[i]),
      ].every((same) => same);
}

/// How a window's size is found.
@immutable
class WindowSpec {
  /// A window as tall as [height].
  const WindowSpec.fixed(this.height)
    : minHeight = height,
      resized = null,
      resizable = false,
      fills = null,
      width = null;

  /// A resizable window. Until it is [resized] it is [height] tall or, when
  /// [fills] is given, takes what its column leaves of it.
  const WindowSpec.resizable({
    required this.minHeight,
    required this.height,
    this.resized,
    this.fills,
    this.width,
  }) : resizable = true;

  /// A window that isn't resizable but gives up height for a short column.
  const WindowSpec.shrinkable({required this.height, required this.minHeight})
    : resized = null,
      resizable = false,
      fills = null,
      width = null;

  final double height, minHeight;
  final double? resized;
  final bool resizable;

  /// The height of the screen a window with no size of its own fills.
  final double? fills;

  /// The width it was resized to, where windows can be widened.
  final double? width;

  bool get flexible => fills != null && resized == null;
}

/// A window's place on the canvas, in skin pixels.
@immutable
class PlacedWindow {
  const PlacedWindow(this.window, this.column, this.index, this.rect);

  final SkinWindow window;
  final int column, index;
  final Rect rect;
}

/// The columns as they show, with every window's place.
@immutable
class StackArrangement {
  const StackArrangement(this.columns, this.places, this.lefts, this.widths);

  final List<List<SkinWindow>> columns;
  final Map<SkinWindow, PlacedWindow> places;

  /// Each column's left edge and width.
  final List<double> lefts, widths;

  Size get size => Size(
    max(
      widths.isEmpty ? 0 : lefts.last + widths.last,
      places.values.fold(0, (widest, p) => max(widest, p.rect.right)),
    ),
    places.values.fold(0, (tallest, p) => max(tallest, p.rect.bottom)),
  );
}

/// Works out where the windows go.
@immutable
class StackMetrics {
  const StackMetrics({
    required this.singleColumn,
    required this.columnHeight,
    required this.columnWidth,
    required this.specs,
    this.sideWidth,
    this.maximumWidth,
  });

  /// Whether every window is in one column, which scrolls down as far as it
  /// needs to. Otherwise a column holds what fits in [columnHeight], and the
  /// rest moves on to the next.
  final bool singleColumn;
  final double columnHeight;

  /// The main window's width, and that of a column with nothing wider.
  final double columnWidth;

  /// The width of the columns without the main window, when they have more.
  final double? sideWidth;

  /// The most a window can be widened to, or null where none can be.
  final double? maximumWidth;

  final Map<SkinWindow, WindowSpec> specs;

  /// The most a resizable window can grow to. In a single column it leaves a
  /// title bar's worth of the screen to scroll by.
  double maximumHeight(SkinWindow window) => max(
    specs[window]!.minHeight,
    singleColumn ? columnHeight - SkinWindow.shadeHeight * 2 : columnHeight,
  );

  /// The least height [window] is packed into a column at.
  double _packed(SkinWindow window) {
    final spec = specs[window]!;
    // The visualizer moves on rather than start out lower than it is.
    if (spec.flexible && window != SkinWindow.vis) return spec.minHeight;
    return _wanted(window);
  }

  double _wanted(SkinWindow window) {
    final spec = specs[window]!;
    if (spec.resizable) {
      return (spec.resized ?? spec.height).clamp(
        spec.minHeight,
        maximumHeight(window),
      );
    }
    if (singleColumn) return spec.height;
    return max(spec.minHeight, min(spec.height, columnHeight));
  }

  /// Moves what doesn't fit under the rest of its column to the top of the
  /// next, which may push more along. [held], a window being dropped, is cut
  /// down to fit rather than moved, while its least height allows it.
  (List<List<SkinWindow>>, double?) _flow(
    List<List<SkinWindow>> columns,
    SkinWindow? held,
    bool keepEmpty,
  ) {
    final shown = [
      for (final column in columns)
        [
          for (final window in column)
            if (specs.containsKey(window)) window,
        ],
    ];
    if (!keepEmpty) shown.removeWhere((column) => column.isEmpty);
    if (singleColumn) {
      final all = [for (final column in shown) ...column];
      return ([if (all.isNotEmpty) all], null);
    }
    final result = <List<SkinWindow>>[];
    double? heldHeight;
    var carried = <SkinWindow>[];
    for (var i = 0; i < shown.length || carried.isNotEmpty; i++) {
      final waiting = [...carried, if (i < shown.length) ...shown[i]];
      final column = <SkinWindow>[];
      var used = 0.0;
      var next = 0;
      for (; next < waiting.length; next++) {
        final window = waiting[next];
        var height = _packed(window);
        final room = columnHeight - used;
        if (window == held && height > room) {
          final least = specs[window]!.minHeight;
          if (room >= least || column.isEmpty) {
            height = max(least, room);
            heldHeight = height;
          }
        }
        if (column.isNotEmpty && used + height > columnHeight) break;
        column.add(window);
        used += height;
      }
      carried = waiting.sublist(next);
      result.add(column);
    }
    return (result, heldHeight);
  }

  /// Where the open windows of [columns], those with a spec, show. While a
  /// window is dragged out, [keepEmpty] keeps the column it leaves empty in
  /// its place.
  StackArrangement arrange(
    List<List<SkinWindow>> columns, {
    SkinWindow? held,
    bool keepEmpty = false,
  }) {
    final (flowed, heldHeight) = _flow(columns, held, keepEmpty);
    final places = <SkinWindow, PlacedWindow>{};
    final lefts = <double>[];
    final widths = <double>[];
    var left = 0.0;
    // The windows widened past their columns, which reach over the ones after.
    final spans = <Rect>[];
    for (var i = 0; i < flowed.length; i++) {
      var column = flowed[i];
      final base = column.contains(SkinWindow.main)
          ? columnWidth
          : sideWidth ?? columnWidth;
      double widthOf(SkinWindow window) {
        final spec = specs[window]!;
        if (window == SkinWindow.main || window == SkinWindow.eq) {
          return columnWidth;
        }
        final widest = maximumWidth;
        final wanted = spec.width;
        if (widest == null || wanted == null || wanted <= 0) return base;
        return wanted.clamp(columnWidth, max(columnWidth, widest));
      }

      double heightOf(SkinWindow window) =>
          window == held && heldHeight != null ? heldHeight : _wanted(window);

      // A window widened past its column spans the columns after it. What
      // fits above it stays; the rest of the column moves on to a new one, and
      // a column with nothing that fits moves past it.
      var ceiling = double.infinity;
      while (true) {
        final reaching = spans.where((span) => span.right > left);
        ceiling = reaching.fold(
          double.infinity,
          (top, span) => min(top, span.top),
        );
        var at = 0.0;
        var fitting = 0;
        for (final window in column) {
          final spec = specs[window]!;
          at += spec.flexible ? spec.minHeight : heightOf(window);
          if (at > ceiling + 0.001) break;
          fitting++;
        }
        if (fitting == column.length) break;
        if (fitting > 0) {
          flowed.insert(i + 1, column.sublist(fitting));
          column = column.sublist(0, fitting);
          flowed[i] = column;
          break;
        }
        left = reaching.map((span) => span.right).reduce(min);
      }

      // One window with no size of its own takes what the others leave: the
      // playlist, or else the visualizer.
      final unsized = column.where((w) => specs[w]!.flexible);
      final flexible = unsized.contains(SkinWindow.pl)
          ? SkinWindow.pl
          : unsized.firstOrNull;
      double? filled;
      if (flexible != null) {
        final spec = specs[flexible]!;
        // A single column scrolls, so only some windows take from the
        // screen: those that stay at its top, a shaded playlist, and for the
        // visualizer a playlist above it.
        bool takes(SkinWindow window) =>
            !singleColumn ||
            window == SkinWindow.main ||
            window == SkinWindow.eq ||
            window == SkinWindow.pl &&
                (specs[window]!.height == SkinWindow.shadeHeight ||
                    flexible == SkinWindow.vis &&
                        column.indexOf(window) < column.indexOf(flexible));
        var others = 0.0;
        for (final window in column) {
          if (window != flexible && takes(window)) others += heightOf(window);
        }
        filled = max(
          spec.minHeight,
          min(min(spec.fills!, columnHeight), ceiling) - others,
        );
      }

      final heights = [
        for (final window in column)
          window == flexible ? filled! : heightOf(window),
      ];
      var top = 0.0;
      var widest = 0.0;
      for (var j = 0; j < column.length; j++) {
        final window = column[j];
        final width = widthOf(window);
        final rect = Rect.fromLTWH(left, top, width, heights[j]);
        places[window] = PlacedWindow(window, i, j, rect);
        top += heights[j];
        if (width > base) {
          spans.add(rect);
        } else {
          widest = max(widest, width);
        }
      }
      if (widest == 0) widest = base;
      lefts.add(left);
      widths.add(widest);
      left += widest;
    }
    return StackArrangement(flowed, places, lefts, widths);
  }

  /// The columns to keep now that [window] has opened, or null where its kept
  /// place will do. That place is no good if the window doesn't fit under what
  /// is above it there, or moves an open window to another column: it goes
  /// under the windows of the first column with room, or else into a new one.
  /// A single column scrolls, so there a window keeps its place.
  List<List<SkinWindow>>? placeOpened(
    List<List<SkinWindow>> columns,
    SkinWindow window,
  ) {
    if (singleColumn) return null;
    final others = StackMetrics(
      singleColumn: singleColumn,
      columnHeight: columnHeight,
      columnWidth: columnWidth,
      sideWidth: sideWidth,
      maximumWidth: maximumWidth,
      specs: {...specs}..remove(window),
    ).arrange(columns).columns;
    bool leavesOthers(List<List<SkinWindow>> shown) {
      final rest = [
        for (final column in shown)
          [
            for (final other in column)
              if (other != window) other,
          ],
      ]..removeWhere((column) => column.isEmpty);
      return rest.length == others.length &&
          [
            for (var i = 0; i < rest.length; i++)
              listEquals(rest[i], others[i]),
          ].every((same) => same);
    }

    // The open windows above it where it is kept, which it must stay under: one
    // that spills into the next column goes on top of what is there.
    final kept = columns.firstWhere((column) => column.contains(window));
    final above = kept
        .take(kept.indexOf(window))
        .where(specs.containsKey)
        .toSet();
    final now = arrange(columns).columns;
    final spilled =
        above.isNotEmpty &&
        !now.any((c) => c.contains(window) && c.any(above.contains));
    if (!spilled && leavesOthers(now)) return null;
    for (var i = 0; i <= others.length; i++) {
      final candidate = insert(others, window, i, specs.length);
      final shown = arrange(candidate).columns;
      if (leavesOthers(shown) &&
          i < shown.length &&
          shown[i].contains(window)) {
        return keepClosed(shown, columns);
      }
    }
    return keepClosed(insert(others, window, others.length, 0), columns);
  }

  /// Where a window dragged to [point] would go among [base], the windows
  /// without it: the column, which may be one past the last, and the place in
  /// it, before the first window whose middle is below the point.
  (int, int) dropTarget(StackArrangement base, Offset point) {
    var column = 0;
    if (!singleColumn) {
      while (column < base.columns.length &&
          point.dx >= base.lefts[column] + base.widths[column]) {
        column++;
      }
    }
    if (column >= base.columns.length) {
      return singleColumn ? (0, 0) : (base.columns.length, 0);
    }
    var index = 0;
    for (final window in base.columns[column]) {
      if (point.dy < base.places[window]!.rect.center.dy) break;
      index++;
    }
    return (column, index);
  }

  /// [columns] with [window] put at [index] of [column].
  static List<List<SkinWindow>> insert(
    List<List<SkinWindow>> columns,
    SkinWindow window,
    int column,
    int index,
  ) {
    final result = [
      for (final c in columns) [...c],
    ];
    while (result.length <= column) {
      result.add([]);
    }
    result[column].insert(min(index, result[column].length), window);
    return result;
  }

  /// The columns to keep for [shown], an arrangement of the open windows:
  /// every window of [before] that isn't in it stays after the one it
  /// followed.
  static List<List<SkinWindow>> keepClosed(
    List<List<SkinWindow>> shown,
    List<List<SkinWindow>> before,
  ) {
    final result = [
      for (final column in shown) [...column],
    ];
    final open = {for (final column in shown) ...column};
    SkinWindow? previous;
    for (final window in [for (final column in before) ...column]) {
      if (!open.contains(window)) {
        var placed = false;
        for (final column in result) {
          final at = previous == null ? -1 : column.indexOf(previous);
          if (at < 0) continue;
          column.insert(at + 1, window);
          placed = true;
          break;
        }
        if (!placed) {
          if (result.isEmpty) result.add([]);
          result.first.insert(0, window);
        }
      }
      previous = window;
    }
    return result;
  }
}
