import "package:amped/src/app/tray_popup.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:fluent_ui/fluent_ui.dart" as fluent;
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:window_dock/window_dock.dart";

void main() {
  for (final look in PlatformLook.values) {
    testWidgets("the tray player is ${look.name}'s and fits its window", (
      tester,
    ) async {
      var plays = 0;
      final card = NativePlayerCard(
        title: "A title far too long to fit across the little window",
        subtitle: "and an artist with much the same trouble",
        playing: true,
        shuffle: true,
        repeatMode: 1,
        hasTracks: true,
        elapsedSec: 30,
        durationSec: 200,
        onPrevious: () {},
        onTogglePlay: () => plays++,
        onNext: () {},
        onShuffle: () {},
        onRepeat: () {},
        showArtwork: true,
        showProgress: true,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: PlatformLookScope(
            look: look,
            child: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: TrayPopup.width,
                height: TrayPopupView.heightFor(card),
                child: TrayPopupCard(card: card),
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      expect(tester.takeException(), isNull);
      expect(find.byType(PlatformIconButton), findsNWidgets(5));
      expect(find.byType(PlatformProgressBar), findsOneWidget);
      expect(
        find.byType(fluent.IconButton),
        look == PlatformLook.fluent ? findsNWidgets(5) : findsNothing,
      );
      await tester.tap(find.byType(PlatformIconButton).at(2));
      await tester.pump(const Duration(seconds: 1));
      expect(plays, 1);
    });
  }
}
