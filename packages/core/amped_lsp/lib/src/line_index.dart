/// Converts between offsets and LSP positions (line and UTF-16 column, both
/// from 0), which is what Dart string offsets are.
class LineIndex {
  LineIndex(this.text) {
    starts.add(0);
    for (var i = text.indexOf("\n"); i >= 0; i = text.indexOf("\n", i + 1)) {
      starts.add(i + 1);
    }
  }

  final String text;
  final List<int> starts = [];

  int offsetOf(int line, int character) {
    if (line >= starts.length) return text.length;
    final end = line + 1 < starts.length ? starts[line + 1] - 1 : text.length;
    final offset = starts[line] + character;
    return offset > end ? end : offset;
  }

  Map<String, Object?> position(int offset) {
    var low = 0;
    var high = starts.length - 1;
    while (low < high) {
      final middle = (low + high + 1) ~/ 2;
      if (starts[middle] > offset) {
        high = middle - 1;
      } else {
        low = middle;
      }
    }
    return {"line": low, "character": offset - starts[low]};
  }

  Map<String, Object?> range(int offset, int length) => {
    "start": position(offset),
    "end": position(offset + length),
  };
}
