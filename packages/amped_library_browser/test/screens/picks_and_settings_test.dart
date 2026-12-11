import "package:amped_library_browser/amped_library_browser.dart";
import "package:amped_library_browser/src/screens/library_view_picks.dart";
import "package:amped_library_browser/src/screens/library_view_view_settings.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group("what is picked", () {
    late Picks picks;
    late int remembered;

    setUp(() {
      remembered = 0;
      picks = Picks(
        changed: (change) => change(),
        remember: () => remembered++,
      );
    });

    test("a plain pick replaces what was picked", () {
      picks.selectTrack("b", ["a", "b", "c"]);
      picks.selectTrack("c", ["a", "b", "c"]);

      expect(picks.selected, {"c"});
      expect(picks.cursor, "c");
    });

    test("picking while selecting adds to the picks, and again takes away", () {
      picks.selecting = true;
      picks.selectTrack("a", ["a", "b", "c"]);
      picks.selectTrack("c", ["a", "b", "c"]);
      expect(picks.selected, {"a", "c"});

      picks.selectTrack("a", ["a", "b", "c"]);
      expect(picks.selected, {"c"});
    });

    test("a range picks from the anchor to the one picked", () {
      picks.selectTrack("a", ["a", "b", "c", "d"]);
      picks.rangeNext = true;
      picks.selectTrack("c", ["a", "b", "c", "d"]);

      expect(picks.selected, {"a", "b", "c"});
      // The anchor stays where the range started.
      expect(picks.trackAnchor, "a");
    });

    test("an artist pick clears the albums, series and tracks", () {
      picks.albums = {"Album"};
      picks.series = {"Series"};
      picks.selected = {"x"};

      picks.pickArtist("Artist", ["Artist", "Other"]);

      expect(picks.artists, {"Artist"});
      expect(picks.albums, isEmpty);
      expect(picks.series, isEmpty);
      expect(picks.selected, isEmpty);
      expect(remembered, 1);
    });

    test("an album pick sets its artist unless adding to the picks", () {
      picks.pickAlbum("Artist", "Album", ["Album"]);
      expect(picks.artists, {"Artist"});
      expect(picks.albums, {"Album"});

      picks.selecting = true;
      picks.pickAlbum("Other", "Second", ["Album", "Second"]);
      expect(picks.artists, {"Artist"});
      expect(picks.albums, {"Album", "Second"});
    });

    test("an album pick on its own leaves the artists as they are", () {
      picks.artists = {"Artist"};

      picks.pickAlbumOnly("Album", ["Album"]);

      expect(picks.artists, {"Artist"});
      expect(picks.albums, {"Album"});
    });

    test("picking all clears every panel", () {
      picks
        ..artists = {"a"}
        ..albums = {"b"}
        ..categories = {"c"}
        ..lists = {"d"}
        ..series = {"e"}
        ..selected = {"f"};

      picks.pickAll();

      expect(picks.artists, isEmpty);
      expect(picks.albums, isEmpty);
      expect(picks.categories, isEmpty);
      expect(picks.lists, isEmpty);
      expect(picks.series, isEmpty);
      expect(picks.selected, isEmpty);
      expect(remembered, 1);
    });
  });

  group("how the view is set", () {
    late ViewSettings settings;
    late int remembered;

    setUp(() {
      remembered = 0;
      settings = ViewSettings(
        changed: (change) => change(),
        remember: () => remembered++,
      );
    });

    test("sorting by a column reverses it when sorted again", () {
      settings.sortBy(LibraryColumn.title);
      expect(settings.sortColumn, LibraryColumn.title);
      expect(settings.sortAscending, isTrue);

      settings.sortBy(LibraryColumn.title);
      expect(settings.sortAscending, isFalse);
      expect(remembered, 2);
    });

    test("dates start with the newest, and the best rated come first", () {
      settings.sortBy(LibraryColumn.title);
      settings.sortBy(LibraryColumn.published);
      expect(settings.sortAscending, isFalse);

      settings.sortMusicBy(LibraryColumn.rating);
      expect(settings.musicSortAscending, isFalse);

      settings.sortMusicBy(LibraryColumn.title);
      expect(settings.musicSortAscending, isTrue);
    });

    test("a column moves to where the target is", () {
      settings.musicColumns = [
        LibraryColumn.artist,
        LibraryColumn.album,
        LibraryColumn.title,
      ];

      settings.moveColumn(
        LibraryColumn.artist,
        LibraryColumn.title,
        music: true,
      );

      expect(settings.musicColumns, [
        LibraryColumn.album,
        LibraryColumn.title,
        LibraryColumn.artist,
      ]);
    });

    test("a column moved onto itself changes nothing", () {
      settings.moveColumn(LibraryColumn.title, LibraryColumn.title);

      expect(remembered, 0);
    });

    test("a column is never made narrower than its least, and resets", () {
      settings.resizeColumn(LibraryColumn.title, 1);
      expect(settings.columnWidths[LibraryColumn.title], greaterThan(1));

      settings.resizeColumn(LibraryColumn.title, 5000);
      expect(settings.columnWidths[LibraryColumn.title], 800);

      settings.resetColumn(LibraryColumn.title);
      expect(settings.columnWidths, isEmpty);
    });

    test("a divider hands width from one panel to the next", () {
      settings.resizePanels("music", 2, 0, 100, 400, [50, 50]);

      expect(settings.splitShares["music"], [0.75, 0.25]);
    });

    test("a divider stops where a panel reaches its least width", () {
      settings.resizePanels("music", 2, 0, 1000, 400, [50, 100]);

      expect(settings.splitShares["music"]![1], closeTo(0.25, 1e-9));
    });

    test("the split stays within the height", () {
      settings.moveSplit(5);
      expect(settings.splitFraction, 0.9);

      settings.moveSplit(-5);
      expect(settings.splitFraction, 0.1);
    });

    test("the details panel grows within what there is", () {
      settings.growDetails(30, 50);
      settings.growDetails(40, 50);
      expect(settings.detailsExtra, 50);

      settings.growDetails(-200, 50);
      expect(settings.detailsExtra, 0);
    });

    test("the cover folds away and comes back", () {
      settings.toggleCover();
      expect(settings.coverCollapsed, isTrue);

      settings.toggleCover();
      expect(settings.coverCollapsed, isFalse);
    });
  });
}
