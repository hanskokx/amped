import "package:amped_core/amped_core.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  test("ignores case", () {
    expect(LogicalOrder.compare("Abc", "aBC"), 0);
    expect(LogicalOrder.compare("a", "B"), lessThan(0));
  });

  test("compares digit runs by value", () {
    expect(LogicalOrder.compare("track 2", "track 10"), lessThan(0));
    expect(LogicalOrder.compare("track 10", "track 2"), greaterThan(0));
    expect(LogicalOrder.compare("a007", "a7"), 0);
    expect(LogicalOrder.compare("a0", "a00"), 0);
  });

  test("compares equal-length digit runs digit by digit", () {
    expect(LogicalOrder.compare("x123", "x124"), lessThan(0));
    expect(LogicalOrder.compare("x129", "x124"), greaterThan(0));
  });

  test("a digit sorts before any other character", () {
    expect(LogicalOrder.compare("1", "a"), lessThan(0));
    expect(LogicalOrder.compare("a", "1"), greaterThan(0));
  });

  test("a prefix sorts first", () {
    expect(LogicalOrder.compare("ab", "abc"), lessThan(0));
    expect(LogicalOrder.compare("abc", "ab"), greaterThan(0));
    expect(LogicalOrder.compare("", ""), 0);
  });

  test("differing characters decide", () {
    expect(LogicalOrder.compare("abd", "abc"), greaterThan(0));
  });
}
