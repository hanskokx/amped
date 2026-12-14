import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_library_browser/src/screens/library_view_touch.dart";
import "package:flutter/services.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart" show Icons;

void main() {
  final l = lookupAppLocalizations(const Locale("en"));

  Future<({List<String> named, List<String> cancelled})> show(
    WidgetTester tester,
  ) async {
    final named = <String>[];
    final cancelled = <String>[];
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(
          data: const MediaQueryData(size: Size(400, 600)),
          child: PlaylistsPanel(
            colors: const PlEditConfig(),
            localizations: l,
            section: const LibrarySourceSection(
              id: "playlists",
              kind: LibrarySourceKind.playlists,
              sources: [],
            ),
            selectedId: "",
            onSource: (_) {},
            sourceMenu: (_) => null,
            naming: true,
            defaultName: "New playlist",
            onNamed: named.add,
            onNamingCancelled: () => cancelled.add("cancelled"),
          ),
        ),
      ),
    );
    await tester.pump();
    return (named: named, cancelled: cancelled);
  }

  testWidgets("a new playlist is named in a row, the usual name picked", (
    tester,
  ) async {
    final result = await show(tester);

    final field = tester.widget<EditableText>(find.byType(EditableText));
    expect(field.controller.text, "New playlist");
    expect(field.focusNode.hasFocus, isTrue);
    expect(field.controller.selection.isCollapsed, isFalse);

    await tester.enterText(find.byType(EditableText), "Road trip");
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();

    expect(result.named, ["Road trip"]);
    expect(result.cancelled, isEmpty);
  });

  testWidgets("the cross drops the row without making a playlist", (
    tester,
  ) async {
    final result = await show(tester);

    await tester.tap(find.byIcon(Icons.close));
    await tester.pump();

    expect(result.named, isEmpty);
    expect(result.cancelled, hasLength(1));
  });

  testWidgets("an empty name drops the row", (tester) async {
    final result = await show(tester);

    await tester.enterText(find.byType(EditableText), "  ");
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();

    expect(result.named, isEmpty);
    expect(result.cancelled, hasLength(1));
  });

  testWidgets(
    "a playlist is renamed in its own row, starting as it is called",
    (
      tester,
    ) async {
      final renamed = <String>[];
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: MediaQuery(
            data: const MediaQueryData(size: Size(400, 600)),
            child: PlaylistsPanel(
              colors: const PlEditConfig(),
              localizations: l,
              section: const LibrarySourceSection(
                id: "playlists",
                kind: LibrarySourceKind.playlists,
                sources: [
                  LibrarySource(id: "playlist:1", label: "Mix", playlistId: 1),
                  LibrarySource(id: "playlist:2", label: "Gym", playlistId: 2),
                ],
              ),
              selectedId: "playlist:1",
              onSource: (_) {},
              sourceMenu: (_) => null,
              renamingId: 2,
              onRenamed: (id, name) => renamed.add("$id:$name"),
              onRenameCancelled: () {},
            ),
          ),
        ),
      );
      await tester.pump();

      // The other playlist stays a row; this one is the field.
      expect(find.text("Mix"), findsOneWidget);
      expect(find.byType(EditableText), findsOneWidget);
      expect(
        tester.widget<EditableText>(find.byType(EditableText)).controller.text,
        "Gym",
      );

      await tester.enterText(find.byType(EditableText), "Cardio");
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();

      expect(renamed, ["2:Cardio"]);
    },
  );

  testWidgets("a playlist's stars rate by a tap and by a drag", (
    tester,
  ) async {
    final rated = <int>[];
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: SizedBox(
            height: 38,
            child: PlaylistStars(
              stars: 1,
              color: const Color(0xFF00FF00),
              size: 12,
              onRate: rated.add,
            ),
          ),
        ),
      ),
    );

    final box = tester.getRect(find.byType(PlaylistStars));
    // The five stars end at the right; a drag to the fourth rates 4.
    const glyph = 12 * 1.3;
    final left = box.right - glyph * 5;
    await tester.dragFrom(
      Offset(left + glyph * 0.5, box.center.dy),
      const Offset(glyph * 3, 0),
    );
    expect(rated, [4]);

    // A tap on the third star chooses it; on the one that is it, clears it.
    await tester.tapAt(Offset(left + glyph * 2.5, box.center.dy));
    expect(rated, [4, 3]);
    await tester.tapAt(Offset(left + glyph * 0.5, box.center.dy));
    expect(rated, [4, 3, 0]);
  });
}
