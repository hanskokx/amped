import "package:amped/src/mobile/mobile_menu_sheet.dart" show TouchMenuSection;
import "package:amped/src/mobile/mobile_sheets.dart";
import "package:amped/src/player/audio_engine.dart";
import "package:amped/src/player/player_assembly.dart";
import "package:amped/src/player/player_state.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";
import "package:window_dock/window_dock.dart" show NativeMenuItem;

KeyValueStore settings = MemoryKeyValueStore();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final text = lookupAppLocalizations(const Locale("en"));
  late PlayerState player;
  late List<String> messages;
  late List<NativeMenuItem> shown;
  late MobileSheets sheets;

  setUp(() {
    settings = MemoryKeyValueStore();
    player = PlayerAssembly.create(store: settings, engine: AudioEngine());
    messages = [];
    shown = [];
    sheets = MobileSheets(
      player: player,
      localizations: text,
      navigator: () => null,
      showItems:
          (
            items, {
            Map<NativeMenuItem, Widget> previews = const {},
            List<TouchMenuSection> sections = const [],
            Map<String, IconData> icons = const {},
          }) async {
            shown = items;
          },
      showMessage: messages.add,
      readCover: (_) async => null,
      filePage: (path, position, total) => const SizedBox(),
    );
  });

  test("file info of an empty playlist says it is empty", () async {
    await sheets.showSelectedFileInfo();

    expect(messages, [text.mobilePlaylistEmpty]);
  });

  test("file info of no entries says the playlist is empty", () async {
    await sheets.showFileInfoOf([]);

    expect(messages, [text.mobilePlaylistEmpty]);
  });

  test("the presets sheet leads with Reset, then the presets", () async {
    await sheets.showEqPresets();

    expect(shown.first.label, text.reset);
    expect(shown[1].label, isEmpty);
    final presets = await player.eqPresets.load();
    final names = shown.map((item) => item.label).toSet();
    for (final preset in presets.values) {
      expect(names, contains(preset.name));
    }
  });

  test("picking Reset puts the equalizer back at the middle", () async {
    await sheets.showEqPresets();

    shown.first.onSelected!();

    expect(player.preamp, 31);
    expect(player.eqBands, List.filled(10, 31));
  });

  test("picking a preset applies it", () async {
    await sheets.showEqPresets();
    final presets = await player.eqPresets.load();
    final preset = presets.values.first;

    shown.firstWhere((item) => item.label == preset.name).onSelected!();

    expect(player.preamp, preset.preamp);
    expect(player.eqBands, preset.bands);
  });
}
