import "package:jaspr/dom.dart";

/// Grid layouts that sections share.
abstract class Columns {
  /// [count] columns of the same width.
  static GridTemplate equal(int count) => GridTemplate(
    columns: GridTracks([
      GridTrack.repeat(TrackRepeat(count), [const GridTrack(TrackSize.fr(1))]),
    ]),
  );

  /// One column, as wide as the grid.
  static GridTemplate get single => equal(1);

  /// Two columns in the ratio [first] to [second].
  static GridTemplate ratio(double first, double second) => GridTemplate(
    columns: GridTracks([GridTrack(TrackSize.fr(first)), GridTrack(TrackSize.fr(second))]),
  );

  /// One column that may shrink below its content, which a wide child (such
  /// as a code listing) needs to scroll instead of stretching the page.
  static GridTemplate get shrinkable => const GridTemplate(
    columns: GridTracks([GridTrack(TrackSize.minmax(TrackSize(Unit.zero), TrackSize.fr(1)))]),
  );
}
