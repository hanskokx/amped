import "dart:io";

import "package:amped_downloads/amped_downloads.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  test("the free space of a disk is a plausible number of bytes", () {
    final free = freeBytesOn(Directory.systemTemp.path);
    if (!(Platform.isMacOS || Platform.isLinux)) {
      expect(free, anyOf(isNull, isPositive));
      return;
    }
    expect(free, isNotNull);
    // More than a megabyte and less than a petabyte.
    expect(free, inInclusiveRange(1 << 20, 1 << 50));
  });

  test("a path that doesn't exist has no free space to report", () {
    expect(freeBytesOn("/no/such/folder/at/all"), isNull);
  });

  test("the disk is at least as large as what is free on it", () {
    final space = diskSpaceOn(Directory.systemTemp.path);
    if (space == null) return;
    expect(space.free, greaterThan(0));
    expect(space.total, greaterThanOrEqualTo(space.free));
  });
}
