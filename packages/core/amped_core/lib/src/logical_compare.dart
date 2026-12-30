/// Orders names the way people read them, numbers by their value.
abstract final class LogicalOrder {
  /// The classic player's "logical" string order: case-insensitive, with runs
  /// of digits compared by value, and a digit sorting before any other
  /// character.
  static int compare(String a, String b) =>
      compareLowered(a.toLowerCase(), b.toLowerCase());

  /// [compare] for strings already lowercased.
  static int compareLowered(String a, String b) {
    bool isDigit(String s, int i) =>
        s.codeUnitAt(i) >= 0x30 && s.codeUnitAt(i) <= 0x39;
    int digitsEnd(String s, int i) {
      while (i < s.length && isDigit(s, i)) {
        i++;
      }
      return i;
    }

    int zerosEnd(String s, int i, int end) {
      while (i < end - 1 && s.codeUnitAt(i) == 0x30) {
        i++;
      }
      return i;
    }

    var i = 0, j = 0;
    while (i < a.length && j < b.length) {
      final digitA = isDigit(a, i), digitB = isDigit(b, j);
      if (digitA != digitB) return digitA ? -1 : 1;
      if (digitA) {
        // Compare the numbers by value, however long: without leading
        // zeros, the longer is bigger, and equal lengths compare digitwise.
        final endA = digitsEnd(a, i), endB = digitsEnd(b, j);
        final startA = zerosEnd(a, i, endA), startB = zerosEnd(b, j, endB);
        final byLength = (endA - startA).compareTo(endB - startB);
        if (byLength != 0) return byLength;
        for (var k = 0; k < endA - startA; k++) {
          final byDigit = a
              .codeUnitAt(startA + k)
              .compareTo(
                b.codeUnitAt(startB + k),
              );
          if (byDigit != 0) return byDigit;
        }
        i = endA;
        j = endB;
      } else {
        final byChar = a.codeUnitAt(i).compareTo(b.codeUnitAt(j));
        if (byChar != 0) return byChar;
        i++;
        j++;
      }
    }
    return (a.length - i).compareTo(b.length - j);
  }
}
