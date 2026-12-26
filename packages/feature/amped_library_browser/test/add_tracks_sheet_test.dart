import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_library_browser/amped_library_browser.dart";
import "package:amped_library_browser/src/screens/library_view_add_tracks.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

const PlEditConfig _skin = PlEditConfig(
  normal: Color(0xFF00FF00),
  current: Color(0xFFFFFFFF),
  normalBg: Color(0xFF000000),
  selectedBg: Color(0xFF0000FF),
);

void main() {
  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => AddTracksSheet.show(
                context,
                colors: _skin,
                localizations: lookupLibraryBrowserLocalizations(
                  const Locale("en"),
                ),
                playlistName: "Road trip",
                sources: [
                  LibrarySource(
                    id: "a",
                    label: "Music",
                    library: MediaLibrary(),
                  ),
                ],
                inPlaylist: const {},
                onAdd: (_) {},
              ),
              child: const Text("open"),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text("open"));
    await tester.pumpAndSettle();
  }

  PlatformMaterial surface(WidgetTester tester) => tester.widget(
    find.ancestor(
      of: find.byType(AddTracksSheet),
      matching: find.byType(PlatformMaterial),
    ),
  );

  testWidgets(
    "on glass the sheet lets the glass show, in the app's colors",
    (tester) async {
      await open(tester);

      expect(surface(tester).type, MaterialType.transparency);
      final colors = tester
          .widget<AddTracksSheet>(find.byType(AddTracksSheet))
          .colors;
      final scheme = Theme.of(
        tester.element(find.byType(AddTracksSheet)),
      ).colorScheme;
      expect(colors.normal, scheme.onSurface);
      expect(colors.current, scheme.onSurface);
      expect(colors.selectedBg, scheme.primaryContainer);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    "elsewhere the sheet keeps the skin's colors",
    (tester) async {
      await open(tester);

      expect(surface(tester).color, _skin.normalBg);
      expect(
        tester.widget<AddTracksSheet>(find.byType(AddTracksSheet)).colors,
        _skin,
      );
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );
}
