import "dart:typed_data";

import "package:amped/src/app/media_session.dart";
import "package:amped/src/mobile/mobile_home_widget.dart";
import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_home_widget/amped_home_widget.dart";
import "package:amped_skin/amped_skin.dart";
import "package:amped_storage/amped_storage.dart";
import "package:amped_theme/amped_theme.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

class _Session implements MediaSession {
  _Session({this.fails = false});

  final bool fails;
  final infos = <Map<String, Object?>>[];
  final art = <Uint8List?>[];
  var disposed = false;

  @override
  Future<void> setNowPlaying(Map<String, Object?> info) async {
    if (fails) throw StateError("no");
    infos.add(info);
  }

  @override
  Future<void> setArtwork(Uint8List? bytes) async {
    if (fails) throw StateError("no");
    art.add(bytes);
  }

  @override
  Future<void> dispose() async => disposed = true;
}

class _Publisher extends Fake implements HomeWidgetPublisher {
  final tracks = <(HomeWidgetPlayState, String, String)>[];
  final covers = <Uint8List?>[];

  @override
  Future<void> setTrack({
    required HomeWidgetPlayState state,
    required String title,
    required String artist,
  }) async => tracks.add((state, title, artist));

  @override
  Future<void> setCover(Uint8List? bytes) async => covers.add(bytes);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test("every session hears of a change, past one that fails", () async {
    final failing = _Session(fails: true);
    final working = _Session();
    final both = CombinedMediaSession([failing, working]);
    await both.setNowPlaying({"state": "playing"});
    await both.setArtwork(null);
    await both.dispose();
    expect(working.infos, hasLength(1));
    expect(working.art, [null]);
    expect((failing.disposed, working.disposed), (true, true));
  });

  test("a skip from stopped plays, as the tap asked for music", () {
    final heard = <String>[];
    var stopped = true;
    final take = homeWidgetCommands(heard.add, stopped: () => stopped);
    take("next");
    take("previous");
    expect(heard, ["next", "play", "previous", "play"]);
    heard.clear();
    take("togglePlayPause");
    stopped = false;
    take("next");
    expect(heard, ["togglePlayPause", "next"]);
  });

  test("the player's news becomes the widgets'", () async {
    final publisher = _Publisher();
    final session = HomeWidgetSession(publisher);
    await session.setNowPlaying({
      "state": "paused",
      "title": "Song",
      "artist": "Band",
    });
    await session.setNowPlaying({
      "state": "stopped",
      "title": null,
      "artist": null,
    });
    final bytes = Uint8List.fromList([1]);
    await session.setArtwork(bytes);
    expect(publisher.tracks, [
      (HomeWidgetPlayState.paused, "Song", "Band"),
      (HomeWidgetPlayState.stopped, "", ""),
    ]);
    expect(publisher.covers, [bytes]);
  });

  test("the style is saved, and Amped's unless changed", () {
    final store = MemoryKeyValueStore();
    var told = 0;
    final setting = HomeWidgetStyleSetting(store)..addListener(() => told++);
    expect(setting.value, HomeWidgetStyle.amped);
    setting
      ..set(HomeWidgetStyle.system)
      ..set(HomeWidgetStyle.system);
    expect(setting.value, HomeWidgetStyle.system);
    expect(store.getString(homeWidgetStyleKey), "system");
    expect(told, 1);
    expect(HomeWidgetStyleSetting(store).value, HomeWidgetStyle.system);
  });

  group("colors", () {
    const pledit = PlEditConfig(
      normalBg: Color(0xFF102030),
      normal: Color(0xFFF0F0F0),
      selectedBg: Color(0xFF00C000),
    );

    HomeWidgetColors colorsFor(
      String skin, {
      ThemeMode mode = ThemeMode.system,
      Brightness platform = Brightness.dark,
    }) {
      final appearance = AppearanceService(MemoryKeyValueStore())
        ..setMode(mode);
      return homeWidgetColors(
        skinName: skin,
        pledit: pledit,
        artworkAccent: null,
        appearance: appearance,
        platformBrightness: platform,
      );
    }

    test("a skin gives its list colors", () {
      final colors = colorsFor("Some skin");
      expect(colors.background, const Color(0xFF102030));
      expect(colors.text, const Color(0xFFF0F0F0));
      expect(colors.accent, const Color(0xFF00C000));
    });

    test("the base skin follows Amped's theme", () {
      expect(colorsFor(baseSkinName).background, AmpedPalette.site.background);
      expect(
        colorsFor(baseSkinName, platform: Brightness.light).background,
        AmpedPalette.light.background,
      );
      expect(
        colorsFor(baseSkinName, mode: ThemeMode.light).background,
        AmpedPalette.light.background,
      );
    });
  });
}
