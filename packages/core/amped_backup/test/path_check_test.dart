import "package:amped_backup/amped_backup.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  List<MissingFolder> missing(
    List<String> locations, {
    Set<String> there = const {},
  }) => findMissingPaths(locations, exists: there.contains);

  test("missing files are grouped by their folder with a count", () {
    expect(
      missing(
        ["/m/b/1.mp3", "/m/a/1.mp3", "/m/a/2.mp3", "/m/a/3.mp3"],
        there: {"/m/a/3.mp3"},
      ),
      [(folder: "/m/a", count: 2), (folder: "/m/b", count: 1)],
    );
  });

  test("the same file is counted once", () {
    expect(missing(["/m/1.mp3", "/m/1.mp3"]), [(folder: "/m", count: 1)]);
  });

  test("web and server addresses and relative names are not checked", () {
    expect(
      missing([
        "http://host/a.mp3",
        "amped://source/item",
        "cdda:1",
        "song.mp3",
        "",
      ]),
      isEmpty,
    );
  });

  test("file URLs are checked as paths", () {
    expect(missing(["file:///m/a%20b.mp3"]), [(folder: "/m", count: 1)]);
    expect(missing(["file:///m/a.mp3"], there: {"/m/a.mp3"}), isEmpty);
  });

  test("a Windows path is grouped by its backslash parent", () {
    expect(missing([r"C:\Music\a.mp3", r"\\nas\share\b.mp3"]), [
      (folder: r"C:\Music", count: 1),
      (folder: r"\\nas\share", count: 1),
    ]);
  });

  test("a folder at the root is grouped under the root", () {
    expect(missing(["/a"]), [(folder: "/", count: 1)]);
  });
}
