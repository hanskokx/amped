import "package:amped/src/main_window/presets_window.dart";
import "package:amped/src/player/eq_presets.dart";
import "package:amped/src/player/player_assembly.dart";
import "package:amped/src/player/player_state.dart";
import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_core/amped_core.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_playlist/amped_playlist.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter/gestures.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

import "shell_fakes.dart";

Widget localizedApp(Widget child) => MaterialApp(
  supportedLocales: AppLocalizations.supportedLocales,
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  home: Scaffold(body: child),
);

void main() {
  late ClassicSkinData skin;

  setUp(
    () => Injector.instance.registerOnce<KeyValueStore>(MemoryKeyValueStore()),
  );

  tearDown(() => Injector.instance.reset());

  Future<void> pump(WidgetTester tester, PresetsMode mode) async {
    skin = (await tester.runAsync(loadBaseSkin))!;
    await tester.pumpWidget(
      localizedApp(PresetsWindow(mode: mode, skin: skin)),
    );
    await tester.pump();
  }

  /// The Load action button.
  SkinTextButton action(WidgetTester tester) => tester.widget<SkinTextButton>(
    find.byWidgetPredicate(
      (w) => w is SkinTextButton && w.label == "Load",
    ),
  );

  testWidgets("shows the preset list in load mode with no name field", (
    tester,
  ) async {
    await pump(tester, PresetsMode.load);

    expect(find.text("Classical"), findsOneWidget);
    expect(find.byType(EditableText), findsNothing);
  });

  testWidgets("delete mode has a Delete action and no name field", (
    tester,
  ) async {
    await pump(tester, PresetsMode.delete);

    expect(
      find.byWidgetPredicate((w) => w is SkinTextButton && w.label == "Delete"),
      findsOneWidget,
    );
    expect(find.byType(EditableText), findsNothing);
  });

  testWidgets("save mode adds the name field", (tester) async {
    await pump(tester, PresetsMode.save);

    expect(find.text("Preset name"), findsOneWidget);
    expect(find.byType(EditableText), findsOneWidget);
  });

  testWidgets("selecting a preset enables the Load action", (tester) async {
    await pump(tester, PresetsMode.load);

    expect(action(tester).onPressed, isNull);

    await tester.tap(find.text("Classical"));
    // The list rows have an onDoubleTap in load mode, so the single-tap
    // callback only fires after the double-tap timeout elapses.
    await tester.pump(const Duration(milliseconds: 350));
    expect(action(tester).onPressed, isNotNull);
  });

  testWidgets("the wheel scrolls the list one line at a time", (tester) async {
    skin = (await tester.runAsync(loadBaseSkin))!;
    await tester.pumpWidget(
      localizedApp(
        Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 256,
            height: 100,
            child: PresetsWindow(mode: PresetsMode.load, skin: skin),
          ),
        ),
      ),
    );
    await tester.pump();

    final list = find.byType(ListView);
    double offset() => tester
        .state<ScrollableState>(
          find.descendant(of: list, matching: find.byType(Scrollable)),
        )
        .position
        .pixels;

    expect(offset(), 0);
    await tester.sendEventToBinding(
      PointerScrollEvent(
        position: tester.getCenter(list),
        scrollDelta: const Offset(0, 50),
      ),
    );
    await tester.pump();
    expect(offset(), 13);

    await tester.sendEventToBinding(
      PointerScrollEvent(
        position: tester.getCenter(list),
        scrollDelta: const Offset(0, -50),
      ),
    );
    await tester.pump();
    expect(offset(), 0);
  });

  testWidgets("Escape closes the window, in every mode", (tester) async {
    skin = (await tester.runAsync(loadBaseSkin))!;
    for (final mode in PresetsMode.values) {
      var closed = 0;
      await tester.pumpWidget(
        localizedApp(
          PresetsWindow(mode: mode, skin: skin, onClose: () => closed++),
        ),
      );
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      expect(closed, 1, reason: "$mode");
    }
  });

  group("with a player", () {
    late PlayerState player;

    setUp(() {
      player = PlayerAssembly.create(
        store: MemoryKeyValueStore(),
        engine: QuietEngine(),
        playlist: Playlist(),
      );
    });

    Future<void> show(
      WidgetTester tester,
      PresetsMode mode, {
      bool autoLoad = false,
      VoidCallback? onClose,
    }) async {
      skin = (await tester.runAsync(loadBaseSkin))!;
      await tester.pumpWidget(
        localizedApp(
          PresetsWindow(
            mode: mode,
            skin: skin,
            player: player,
            autoLoad: autoLoad,
            onClose: onClose,
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
    }

    Finder button(String label) => find.byWidgetPredicate(
      (w) => w is SkinTextButton && w.label == label,
    );

    Future<void> press(WidgetTester tester, String label) async {
      final widget = tester.widget<SkinTextButton>(button(label));
      widget.onPressed!();
      await tester.pump();
      await tester.pump();
    }

    testWidgets("Load applies the preset picked, and remembers it", (
      tester,
    ) async {
      await show(tester, PresetsMode.load);
      await tester.tap(find.text("Classical"));
      await tester.pump(const Duration(milliseconds: 350));
      final classical = (await tester.runAsync(
        () => player.eqPresets.byName("Classical"),
      ))!;
      await press(tester, "Load");
      expect(player.eqBands, classical.bands);
      expect(player.preamp, classical.preamp);
      expect(
        await tester.runAsync(() => player.eqPresets.lastPreset()),
        "Classical",
      );
    });

    testWidgets("a double tap loads the preset", (tester) async {
      await show(tester, PresetsMode.load);
      // The first tap picks it, once it is known not to be a double one.
      await tester.tap(find.text("Classical"));
      await tester.pump(const Duration(milliseconds: 350));
      await tester.tap(find.text("Classical"));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(find.text("Classical"));
      await tester.pump();
      await tester.pump();
      final classical = (await tester.runAsync(
        () => player.eqPresets.byName("Classical"),
      ))!;
      expect(player.eqBands, classical.bands);
      await tester.pump(const Duration(milliseconds: 400));
    });

    testWidgets("Default puts the equalizer back", (tester) async {
      await show(tester, PresetsMode.load);
      player.applyEq(10, List.filled(10, 5));
      await press(tester, "Default");
      expect(player.eqBands, List.filled(10, 31));
    });

    testWidgets("Save asks for a name, then keeps the equalizer under it", (
      tester,
    ) async {
      await show(tester, PresetsMode.save);
      await press(tester, "Save");
      expect(
        find.text(
          AppLocalizations.of(tester.element(find.byType(PresetsWindow)))
              .enterPresetName,
        ),
        findsOneWidget,
      );
      player.applyEq(20, List.filled(10, 7));
      await tester.enterText(find.byType(EditableText), "  My mix ");
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
      await tester.pump();
      final saved = await tester.runAsync(
        () => player.eqPresets.byName("My mix"),
      );
      expect(saved?.preamp, 20);
      expect(saved?.bands, List.filled(10, 7));
      expect(find.text("My mix"), findsOneWidget);
    });

    testWidgets("Delete removes the preset picked", (tester) async {
      await tester.runAsync(
        () => player.eqPresets.save(
          const EqPreset(
            name: "Gone",
            preamp: 31,
            bands: [
              31,
              31,
              31,
              31,
              31,
              31,
              31,
              31,
              31,
              31,
            ],
          ),
        ),
      );
      await show(tester, PresetsMode.delete);
      await tester.tap(find.text("Gone"));
      await tester.pump();
      await press(tester, "Delete");
      expect(find.text("Gone"), findsNothing);
      expect(
        await tester.runAsync(() => player.eqPresets.byName("Gone")),
        isNull,
      );
    });

    testWidgets("the auto-load list is of the files' own presets", (
      tester,
    ) async {
      await tester.runAsync(
        () => player.playlist.add(["/music/song.mp3"]),
      );
      await show(tester, PresetsMode.save, autoLoad: true);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump();
      expect(
        tester.widget<EditableText>(find.byType(EditableText)).controller.text,
        "song.mp3",
      );
      await press(tester, "Save");
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
      expect(find.text("song.mp3"), findsWidgets);
      // The presets themselves are not touched.
      expect(
        await tester.runAsync(() => player.eqPresets.byName("song.mp3")),
        isNull,
      );
    });

    testWidgets("the button it is given closes it, and the mode may change", (
      tester,
    ) async {
      var closed = 0;
      await show(tester, PresetsMode.load, onClose: () => closed++);
      await press(tester, "Close");
      expect(closed, 1);
      await tester.pumpWidget(
        localizedApp(
          PresetsWindow(mode: PresetsMode.delete, skin: skin, player: player),
        ),
      );
      await tester.pump();
      expect(button("Delete"), findsOneWidget);
    });
  });
}
