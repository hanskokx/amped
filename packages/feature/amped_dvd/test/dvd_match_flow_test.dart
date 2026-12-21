import "package:amped_core/amped_core.dart";
import "package:amped_dvd/amped_dvd.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "fakes.dart";

DvdDisc _disc({List<MovieMatch> candidates = const []}) => DvdDisc(
  disc: dvdDisc(label: "DUNE"),
  sourceId: "dvd-abc123",
  title: "Dune",
  known: DvdFilmKnown.no,
  candidates: candidates,
);

void main() {
  const dune84 = MovieMatch(
    title: "Dune",
    year: 1984,
    description: "1984 film",
  );
  const dune21 = MovieMatch(
    title: "Dune",
    year: 2021,
    description: "2021 film",
  );

  Widget host({
    required DvdDisc disc,
    required Future<Result<List<MovieMatch>, AppError>> Function(String) search,
    void Function(MovieMatch)? onPick,
    void Function(String)? onName,
    VoidCallback? onClose,
  }) => MaterialApp(
    localizationsDelegates: DvdLocalizations.localizationsDelegates,
    home: Scaffold(
      body: DvdMatchFlow(
        disc: disc,
        search: search,
        onPick: onPick ?? (_) {},
        onName: onName ?? (_) {},
        onClose: onClose ?? () {},
      ),
    ),
  );

  testWidgets(
    "the films the disc could be are listed with a note that Amped is unsure; picking one chooses it",
    (tester) async {
      MovieMatch? picked;
      var closed = false;
      await tester.pumpWidget(
        host(
          disc: _disc(candidates: [dune84, dune21]),
          search: (_) async => const Result.ok([]),
          onPick: (film) => picked = film,
          onClose: () => closed = true,
        ),
      );

      expect(find.textContaining("not sure"), findsOneWidget);
      expect(find.text("Dune (1984)"), findsOneWidget);

      await tester.tap(find.text("Dune (2021)"));
      expect(picked, dune21);
      expect(closed, isTrue);
    },
  );

  testWidgets("searching shows what was found", (tester) async {
    String? asked;
    await tester.pumpWidget(
      host(
        disc: _disc(),
        search: (query) async {
          asked = query;
          return const Result.ok([dune21]);
        },
      ),
    );
    expect(
      find.text("No film found. Try another title, or use what you typed."),
      findsOneWidget,
    );

    await tester.enterText(find.byType(TextField), "Dune 2021");
    await tester.tap(find.text("Search"));
    await tester.pumpAndSettle();

    expect(asked, "Dune 2021");
    expect(find.text("Dune (2021)"), findsOneWidget);
  });

  testWidgets(
    "a search that fails says so, and the typed name can still be used",
    (tester) async {
      String? named;
      await tester.pumpWidget(
        host(
          disc: _disc(),
          search: (_) async => const Result.error(NetworkError("offline")),
          onName: (name) => named = name,
        ),
      );

      await tester.tap(find.text("Search"));
      await tester.pumpAndSettle();
      expect(find.textContaining("did not work"), findsOneWidget);

      await tester.enterText(find.byType(TextField), "  My Film ");
      await tester.tap(find.text("Use This Name"));
      expect(named, "My Film");
    },
  );
}
