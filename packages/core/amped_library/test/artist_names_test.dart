import "package:amped_library/amped_library.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  List<String> split(
    String artist, {
    bool splitAmpersands = true,
    String? known,
  }) => ArtistNames.split(
    artist,
    splitAmpersands: splitAmpersands,
    isArtist: (run) => run == known,
  );

  test("candidates are the runs of neighboring parts, longest first", () {
    expect(ArtistNames.candidates("A, B & C", splitAmpersands: true), [
      "A, B & C",
      "A, B",
      "B & C",
    ]);
  });

  test("a feature credit always splits", () {
    expect(
      ArtistNames.candidates(
        "Florence + The Machine feat. Guest",
        splitAmpersands: false,
      ),
      ["Florence + The Machine"],
    );
    expect(
      ArtistNames.candidates("Guest feat. Duo", splitAmpersands: true),
      isEmpty,
    );
    expect(split("Guest w/ Duo"), ["Guest", "Duo"]);
  });

  test("a run that is an artist stays whole", () {
    expect(split("A, B & C", known: "B & C"), ["A", "B & C"]);
    expect(split("AC/DC ft. Guest", known: "AC/DC"), ["AC/DC", "Guest"]);
  });
}
