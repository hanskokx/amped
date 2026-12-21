import "package:amped_dvd/amped_dvd.dart";
import "package:flutter_test/flutter_test.dart";

import "fakes.dart";

void main() {
  group("titleFromLabel", () {
    test("writes a label in capitals as a title", () {
      expect(titleFromLabel("THE_MATRIX"), "The Matrix");
      expect(titleFromLabel("BLADE.RUNNER"), "Blade Runner");
    });

    test("leaves a label that already has its case", () {
      expect(titleFromLabel("The Matrix"), "The Matrix");
    });

    test("drops a disc number or a format at the end", () {
      expect(titleFromLabel("THE_MATRIX_D1"), "The Matrix");
      expect(titleFromLabel("ALIENS_DISC_2_WS"), "Aliens");
      expect(titleFromLabel("Heat DVD"), "Heat");
    });

    test("a label that says nothing about the film is none", () {
      expect(titleFromLabel("DVD_VIDEO"), isNull);
      expect(titleFromLabel("DVDVIDEO"), isNull);
      expect(titleFromLabel("DISC1"), isNull);
      expect(titleFromLabel("UNTITLED"), isNull);
      expect(titleFromLabel(""), isNull);
    });
  });

  group("confidentMatch", () {
    const matrix = MovieMatch(title: "The Matrix", year: 1999);
    const reloaded = MovieMatch(title: "The Matrix Reloaded", year: 2003);

    test("takes the one film that has the title", () {
      expect(confidentMatch("the matrix", [reloaded, matrix]), matrix);
    });

    test("ignores case and punctuation", () {
      expect(confidentMatch("THE MATRIX!", [matrix]), matrix);
    });

    test("two films of the title is no answer", () {
      const dune84 = MovieMatch(title: "Dune", year: 1984);
      const dune21 = MovieMatch(title: "Dune", year: 2021);
      expect(confidentMatch("Dune", [dune84, dune21]), isNull);
    });

    test("a film that only starts with the title is no answer", () {
      expect(confidentMatch("The Matrix", [reloaded]), isNull);
      expect(confidentMatch("", [matrix]), isNull);
    });
  });

  group("MovieLookupApi", () {
    test("keeps the films, drops the rest, and strips the qualifier", () {
      final films = MovieLookupApi.parse(
        wikipediaAnswer([
          ("The Matrix", "1999 science fiction action film"),
          ("The Matrix (franchise)", "American media franchise"),
          ("Dune (2021 film)", "2021 film by Denis Villeneuve"),
          ("The Matrix (soundtrack)", "Soundtrack album"),
          ("Matrix film series", "Film series"),
        ]),
      );
      expect([for (final f in films) f.title], ["The Matrix", "Dune"]);
      expect(films.first.year, 1999);
      expect(films.first.summary, "About The Matrix.");
      expect(films.first.thumbnail, "https://upload.example/0.jpg");
      expect(films.last.year, 2021);
    });

    test("an answer with nothing in it is no films", () {
      expect(MovieLookupApi.parse("{}"), isEmpty);
      expect(MovieLookupApi.parse('{"query":{}}'), isEmpty);
    });

    test("searches by the title and the word film, and says who asks nothing of the user", () async {
      final http = FakeHttp({
        "The Matrix film": wikipediaAnswer([("The Matrix", "1999 film")]),
      });
      final result = await MovieLookupApi(http: http.call).search("The Matrix");
      expect(result.isSuccess, isTrue);
      expect(result.value, hasLength(1));
      expect(http.asked.single.host, "en.wikipedia.org");
      expect(http.asked.single.queryParameters.keys, isNot(contains("email")));
    });

    test("an unreachable service is a failure, not an exception", () async {
      final http = FakeHttp({})..offline = true;
      final result = await MovieLookupApi(http: http.call).search("x");
      expect(result.isFailure, isTrue);
    });

    test("an error status is a failure", () async {
      final result = await MovieLookupApi(http: FakeHttp({}).call).search("x");
      expect(result.isFailure, isTrue);
    });
  });
}
