import "package:amped_audio_cd/amped_audio_cd.dart";
import "package:flutter_test/flutter_test.dart";

const _all = {
  RipToken.artist: "Miles Davis",
  RipToken.album: "Kind of Blue",
  RipToken.year: "1959",
  RipToken.track: "01",
  RipToken.title: "So What",
  RipToken.trackArtist: "Miles Davis",
  RipToken.type: "mp3",
  RipToken.quality: "V2",
};

List<String> _render(
  String template, [
  Map<RipToken, String?> changes = const {},
]) => renderRipTemplate(template, {..._all, ...changes});

void main() {
  test("the default template is artist and album folders, numbered tracks", () {
    expect(_render(RipSettings.defaultTemplate), [
      "Miles Davis",
      "Kind of Blue (1959)",
      "01 - So What.mp3",
    ]);
  });

  test("every token is replaced, and / or \\ starts a folder", () {
    expect(
      _render(r"{artist}/{album} ({year})\{track artist}/{track}. {title}"),
      ["Miles Davis", "Kind of Blue (1959)", "Miles Davis", "01. So What"],
    );
  });

  test("a missing value takes its brackets and separator with it", () {
    const none = <RipToken, String?>{RipToken.year: null};
    expect(_render("{album} ({year})/{title}", none).first, "Kind of Blue");
    expect(_render("{album} [{year}]/{title}", none).first, "Kind of Blue");
    expect(_render("{year} - {album}/{title}", none).first, "Kind of Blue");
    expect(_render("{album} - {year}/{title}", none).first, "Kind of Blue");
    expect(
      _render("{artist} - {year} - {album}/{title}", none).first,
      "Miles Davis - Kind of Blue",
    );
    expect(_render(RipSettings.defaultTemplate, {RipToken.artist: null}), [
      "Kind of Blue (1959)",
      "01 - So What.mp3",
    ]);
  });

  test("a folder with nothing in it is left out", () {
    expect(_render("{year}/{title}", {RipToken.year: null}), ["So What"]);
    expect(_render("/{album}//{title}/"), ["Kind of Blue", "So What"]);
  });

  test("values are never tidied or split", () {
    expect(
      _render("{artist}/{title}", {
        RipToken.artist: "AC/DC",
        RipToken.title: "Intro () - ",
      }),
      ["AC_DC", "Intro () -"],
    );
  });

  test("a template cannot leave the folder, or name what files refuse", () {
    expect(_render("../..: {album}/{title}"), [
      "_",
      "_ Kind of Blue",
      "So What",
    ]);
  });

  test("a template that renders to no name falls back to the track", () {
    expect(_render("{year}", {RipToken.year: null}), ["01 - So What"]);
  });

  test("an unknown token is left as written", () {
    expect(_render("{genre}/{title}").first, "{genre}");
  });
}
