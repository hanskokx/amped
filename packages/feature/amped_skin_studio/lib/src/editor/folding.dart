/// The blocks of [text] that fold: each line followed by ones indented more
/// than it, to the last of those. Lines count from 0.
Map<int, int> foldRegions(String text) {
  final lines = text.split("\n");
  final indents = [for (final line in lines) _indentOf(line)];
  final out = <int, int>{};
  // The blocks still open, the outermost first.
  final open = <int>[];
  var last = 0;
  void close(int indent) {
    while (open.isNotEmpty && indents[open.last]! >= indent) {
      final start = open.removeLast();
      if (last > start) out[start] = last;
    }
  }

  for (var i = 0; i < lines.length; i++) {
    final indent = indents[i];
    if (indent == null) continue;
    close(indent);
    open.add(i);
    last = i;
  }
  close(0);
  return out;
}

/// How deep each line is indented, in steps of [step] columns. A blank line is
/// as deep as the shallower of the lines around it.
List<int> indentLevels(String text, {int step = 2}) {
  final indents = [for (final line in text.split("\n")) _indentOf(line)];
  var above = 0;
  final out = List<int>.filled(indents.length, 0);
  for (var i = 0; i < indents.length; i++) {
    var indent = indents[i];
    if (indent == null) {
      var below = 0;
      for (var j = i + 1; j < indents.length; j++) {
        if (indents[j] case final next?) {
          below = next;
          break;
        }
      }
      indent = above < below ? above : below;
    } else {
      above = indent;
    }
    out[i] = indent ~/ step;
  }
  return out;
}

// The columns before the first thing on the line; null for a blank line.
int? _indentOf(String line) {
  var columns = 0;
  for (var i = 0; i < line.length; i++) {
    if (line[i] == " ") {
      columns++;
    } else if (line[i] == "\t") {
      columns += 2;
    } else {
      return columns;
    }
  }
  return null;
}
