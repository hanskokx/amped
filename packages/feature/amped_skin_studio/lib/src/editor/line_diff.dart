import "dart:math";
import "dart:typed_data";

/// Whether a line of a comparison is in both texts, only the old or only the
/// new.
enum DiffKind { same, removed, added }

/// The lines that turn [before] into [after], keeping the most they share.
List<(DiffKind, String)> lineDiff(String before, String after) {
  final a = before.split("\n"), b = after.split("\n");
  var head = 0;
  while (head < a.length && head < b.length && a[head] == b[head]) {
    head++;
  }
  var tail = 0;
  while (tail < a.length - head &&
      tail < b.length - head &&
      a[a.length - 1 - tail] == b[b.length - 1 - tail]) {
    tail++;
  }
  final n = a.length - head - tail, m = b.length - head - tail;
  // The length of the most the rest of each has in common.
  final common = [for (var i = 0; i <= n; i++) Int32List(m + 1)];
  for (var i = n - 1; i >= 0; i--) {
    for (var j = m - 1; j >= 0; j--) {
      common[i][j] = a[head + i] == b[head + j]
          ? common[i + 1][j + 1] + 1
          : max(common[i + 1][j], common[i][j + 1]);
    }
  }
  final out = [for (var i = 0; i < head; i++) (DiffKind.same, a[i])];
  var i = 0, j = 0;
  while (i < n || j < m) {
    if (i < n && j < m && a[head + i] == b[head + j]) {
      out.add((DiffKind.same, a[head + i]));
      i++;
      j++;
    } else if (i < n && (j == m || common[i + 1][j] >= common[i][j + 1])) {
      out.add((DiffKind.removed, a[head + i++]));
    } else {
      out.add((DiffKind.added, b[head + j++]));
    }
  }
  return out..addAll([
    for (var k = a.length - tail; k < a.length; k++) (DiffKind.same, a[k]),
  ]);
}
