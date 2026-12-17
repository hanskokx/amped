import "package:amped_core/amped_core.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  test("ignores case", () {
    expect(compareLogical("Abc", "aBC"), 0);
    expect(compareLogical("a", "B"), lessThan(0));
  });

  test("compares digit runs by value", () {
    expect(compareLogical("track 2", "track 10"), lessThan(0));
    expect(compareLogical("track 10", "track 2"), greaterThan(0));
    expect(compareLogical("a007", "a7"), 0);
    expect(compareLogical("a0", "a00"), 0);
  });

  test("compares equal-length digit runs digit by digit", () {
    expect(compareLogical("x123", "x124"), lessThan(0));
    expect(compareLogical("x129", "x124"), greaterThan(0));
  });

  test("a digit sorts before any other character", () {
    expect(compareLogical("1", "a"), lessThan(0));
    expect(compareLogical("a", "1"), greaterThan(0));
  });

  test("a prefix sorts first", () {
    expect(compareLogical("ab", "abc"), lessThan(0));
    expect(compareLogical("abc", "ab"), greaterThan(0));
    expect(compareLogical("", ""), 0);
  });

  test("differing characters decide", () {
    expect(compareLogical("abd", "abc"), greaterThan(0));
  });
}
