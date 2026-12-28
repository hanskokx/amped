import "dart:async";
import "dart:io";

import "package:amped_classic_skin/amped_classic_skin.dart" show PlEditConfig;
import "package:amped_home_widget/amped_home_widget.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_preferences/amped_preferences.dart";
import "package:amped_skin/amped_skin.dart" show baseSkinName;
import "package:amped_skins/amped_skins.dart";
import "package:amped_storage/amped_storage.dart";
import "package:amped_theme/amped_theme.dart";
import "package:flutter/services.dart";
import "package:material_ui/material_ui.dart";
import "package:path_provider/path_provider.dart";

import "../app/fallback_cover.dart";
import "../app/media_session.dart";
import "../app/skin_tint.dart";
import "home_widget_skin.dart";

/// Which colors the home widgets wear, as saved.
class HomeWidgetStyleSetting extends ChangeNotifier {
  HomeWidgetStyleSetting(this._store);

  final KeyValueStore _store;

  HomeWidgetStyle get value =>
      homeWidgetStyleFrom(_store.getString(homeWidgetStyleKey));

  void set(HomeWidgetStyle style) {
    if (style == value) return;
    _store.setString(homeWidgetStyleKey, style.name).ignore();
    notifyListeners();
  }
}

/// The General page's group for the home widgets.
List<PreferenceGroup> homeWidgetPreferences(
  HomeWidgetStyleSetting setting,
  AppLocalizations localizations,
) => [
  PreferenceGroup(
    id: "homeWidgets",
    title: localizations.homeWidgetGroup,
    icon: Icons.widgets_outlined,
    items: [
      PreferenceChoice<HomeWidgetStyle>(
        id: "homeWidgetStyle",
        label: localizations.homeWidgetStyle,
        value: setting.value,
        values: HomeWidgetStyle.values,
        labelOf: (style) => switch (style) {
          HomeWidgetStyle.amped => localizations.homeWidgetStyleAmped,
          HomeWidgetStyle.system => localizations.homeWidgetStyleSystem,
          HomeWidgetStyle.skin => localizations.homeWidgetStyleSkin,
        },
        subtitleOf: (style) => switch (style) {
          HomeWidgetStyle.amped => localizations.homeWidgetStyleAmpedHint,
          HomeWidgetStyle.system => localizations.homeWidgetStyleSystemHint,
          HomeWidgetStyle.skin => localizations.homeWidgetStyleSkinHint,
        },
        onChanged: setting.set,
      ),
    ],
  ),
];

/// Passes what `NowPlaying` says on to the home widgets.
class HomeWidgetSession implements MediaSession {
  HomeWidgetSession(this.publisher);

  final HomeWidgetPublisher publisher;

  @override
  Future<void> setNowPlaying(Map<String, Object?> info) => publisher.setTrack(
    state:
        HomeWidgetPlayState.values.asNameMap()[info["state"]] ??
        HomeWidgetPlayState.stopped,
    title: info["title"] as String? ?? "",
    artist: info["artist"] as String? ?? "",
  );

  @override
  Future<void> setArtwork(Uint8List? bytes) => publisher.setCover(bytes);

  @override
  Future<void> dispose() async {}
}

/// Takes the home widgets' commands. A skip while [stopped] plays too: only
/// choosing the track would look like nothing happened.
void Function(String command) homeWidgetCommands(
  void Function(String command) handle, {
  required bool Function() stopped,
}) => (command) {
  handle(command);
  if ((command == "next" || command == "previous") && stopped()) handle("play");
};

/// The home widgets' colors: the skin's list colors, or for the base skin,
/// which has none of its own, those of Amped's theme.
HomeWidgetColors homeWidgetColors({
  required String skinName,
  required PlEditConfig pledit,
  required Color? artworkAccent,
  required AppearanceService appearance,
  required Brightness platformBrightness,
}) {
  if (skinName != baseSkinName) {
    return HomeWidgetColors.readable(
      background: pledit.normalBg,
      text: pledit.normal,
      accent: skinTintAccent(
        skinName: skinName,
        colors: pledit,
        artworkAccent: artworkAccent,
      )!,
    );
  }
  final palette = AmpedPalette.tinted(
    switch (appearance.mode) {
      ThemeMode.light => Brightness.light,
      ThemeMode.dark => Brightness.dark,
      ThemeMode.system => platformBrightness,
    },
    appearance.color,
    text: appearance.textColor,
  );
  return HomeWidgetColors.readable(
    background: palette.background,
    text: palette.text,
    accent: palette.accent,
  );
}

/// The phone app's home widgets: a publisher that stays in the colors of the
/// skin and the theme.
class MobileHomeWidgets with WidgetsBindingObserver {
  MobileHomeWidgets({
    required this.skins,
    required this.appearance,
    required this.setting,
  }) {
    publisher = HomeWidgetPublisher(
      folder: () async => Directory(
        "${(await getApplicationSupportDirectory()).path}/home_widget",
      ),
      fallback: readFallbackCover,
      skin: (title, artist) => renderHomeWidgetSkin(
        skins.current.classicData,
        title: title,
        artist: artist,
      ),
      style: setting.value,
      colors: _colors,
    );
  }

  final SkinManager skins;
  final AppearanceService appearance;
  final HomeWidgetStyleSetting setting;
  late final HomeWidgetPublisher publisher;

  HomeWidgetColors get _colors => homeWidgetColors(
    skinName: skins.active.name,
    pledit: skins.current.classicData.pledit,
    artworkAccent: skins.current.classicData.artworkAccent,
    appearance: appearance,
    platformBrightness:
        WidgetsBinding.instance.platformDispatcher.platformBrightness,
  );

  /// Dresses the widgets now, and again after every change to their look.
  void start() {
    Listenable.merge([skins, appearance, setting]).addListener(_dress);
    WidgetsBinding.instance.addObserver(this);
    _dress();
  }

  @override
  void didChangePlatformBrightness() => _dress();

  void _dress() =>
      unawaited(publisher.setLook(style: setting.value, colors: _colors));
}
