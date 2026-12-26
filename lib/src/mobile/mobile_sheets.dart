import "dart:async";

import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_playlist/amped_playlist.dart";
import "package:flutter/foundation.dart" show Uint8List;
import "package:material_ui/material_ui.dart";
import "package:window_dock/window_dock.dart" show NativeMenuItem;

import "../common/item_info.dart";
import "../player/eq_presets.dart";
import "../player/player_state.dart";
import "eq_preview.dart";
import "mobile_file_info.dart";
import "mobile_menu_sheet.dart" show TouchMenuSection;

/// The pages and sheets the phone shows about the playing music: the file
/// info of the picked tracks, one after another, and the equalizer's presets.
/// They need the screen, so the shell gives this its navigator and the sheet
/// that shows a menu.
class MobileSheets {
  MobileSheets({
    required this.player,
    required this.localizations,
    required this._navigator,
    required this._showItems,
    required this._showMessage,
    required this._readCover,
    required this._filePage,
    this.sources,
  });

  /// Where the items come from; without them, only files and streams are told apart.
  final LibrarySourceManager? sources;

  final PlayerState player;
  final AppLocalizations localizations;

  final NavigatorState? Function() _navigator;

  /// Shows [items] as a sheet, with [previews] beside them and [sections]
  /// grouping them.
  final Future<void> Function(
    List<NativeMenuItem> items, {
    Map<NativeMenuItem, Widget> previews,
    List<TouchMenuSection> sections,
    Map<String, IconData> icons,
  })
  _showItems;
  final void Function(String message) _showMessage;
  final Future<Uint8List?> Function(String location) _readCover;

  /// The page of a file on the phone, number [position] of [total].
  final Widget Function(String path, int position, int total) _filePage;

  /// File info of the picked tracks, or of the current one with none picked.
  Future<void> showSelectedFileInfo() {
    final playlist = player.playlist;
    final picked = [
      for (final index in playlist.selected.toList()..sort())
        playlist.entries[index],
    ];
    return showFileInfoOf(
      picked.isEmpty ? [?playlist.currentEntry] : picked,
    );
  }

  /// One entry after another, until one is cancelled or backed out of.
  Future<void> showFileInfoOf(List<PlaylistEntry> entries) async {
    if (entries.isEmpty) {
      _showMessage(localizations.mobilePlaylistEmpty);
      return;
    }
    for (final (index, entry) in entries.indexed) {
      final navigator = _navigator();
      if (navigator == null) return;
      final position = index + 1;
      final ok = await navigator.push(
        MaterialPageRoute<bool>(
          builder: (_) => entry.isUrl
              ? MobileTrackDetails(
                  entry: entry,
                  localizations: localizations,
                  readCover: _readCover,
                  info: ItemInfo.of(
                    entry.location,
                    text: localizations,
                    sources: sources,
                    entry: entry,
                  ),
                  position: position,
                  total: entries.length,
                )
              : _filePage(entry.location, position, entries.length),
        ),
      );
      if (ok != true) return;
    }
  }

  /// What is known of the items at [locations], on one page: for tracks of a
  /// server and podcast episodes, which are no files to open File Info on.
  Future<void> showItemInfo(List<String> locations) async {
    final navigator = _navigator();
    if (navigator == null || locations.isEmpty) return;
    final entries = {
      for (final entry in player.playlist.entries) entry.location: entry,
    };
    await navigator.push(
      MaterialPageRoute<void>(
        builder: (context) => PlatformScaffold(
          appBar: PlatformAppBar(title: Text(localizations.itemInfoTitle)),
          body: SafeArea(
            top: false,
            child: ItemInfoList(
              items: [
                for (final location in locations)
                  ItemInfo.of(
                    location,
                    text: localizations,
                    sources: sources,
                    entry: entries[location],
                  ),
              ],
              readCover: ItemInfo.coverReader(sources, _readCover),
            ),
          ),
        ),
      ),
    );
  }

  /// What is known of a whole podcast, audiobook or TV show, on one page.
  Future<void> showCollectionInfo(SourceCollection collection) async {
    final navigator = _navigator();
    if (navigator == null) return;
    await navigator.push(
      MaterialPageRoute<void>(
        builder: (context) => PlatformScaffold(
          appBar: PlatformAppBar(title: Text(localizations.itemInfoTitle)),
          body: SafeArea(
            top: false,
            child: ItemInfoList(
              items: [
                ItemInfo.collection(
                  collection,
                  text: localizations,
                  sources: sources,
                ),
              ],
              readCover: ItemInfo.coverReader(sources, _readCover),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> showEqPresets() async {
    final presets = await player.eqPresets.load();
    // The preset the sliders are at: the last applied when it still is,
    // else the first that matches (AUTO applies presets without recording).
    final last = await player.eqPresets.lastPreset();
    bool isCurrent(EqPreset preset) =>
        preset.preamp == player.preamp &&
        EqPreset(name: "", preamp: player.preamp, bands: player.eqBands) ==
            EqPreset(name: "", preamp: preset.preamp, bands: preset.bands);
    final matching = presets.values.where(isCurrent).toList();
    final active = matching.isEmpty
        ? null
        : matching.firstWhere(
            (preset) => preset.name == last,
            orElse: () => matching.first,
          );
    final previews = <NativeMenuItem, Widget>{};
    NativeMenuItem entry(EqPreset preset) {
      final item = NativeMenuItem(
        label: preset.name,
        checked: preset == active,
        onSelected: () {
          player.applyEq(preset.preamp, preset.bands);
          unawaited(player.eqPresets.setLastPreset(preset.name));
        },
      );
      previews[item] = EqPreview(bands: preset.bands);
      return item;
    }

    // Each kind by name, those that come with the app first.
    int byName(EqPreset a, EqPreset b) =>
        a.name.toLowerCase().compareTo(b.name.toLowerCase());
    final all = presets.values.toList()..sort(byName);
    final builtIn = [
      for (final preset in all)
        if (EqPresets.isBuiltin(preset.name)) entry(preset),
    ];
    final custom = [
      for (final preset in all)
        if (!EqPresets.isBuiltin(preset.name)) entry(preset),
    ];
    // Headings are only of use once there is something to tell apart.
    final sections = custom.isEmpty
        ? const <TouchMenuSection>[]
        : [
            if (builtIn.isNotEmpty)
              (
                id: "builtIn",
                title: localizations.visBuiltInHeading,
                items: builtIn,
              ),
            (
              id: "custom",
              title: localizations.visCustomHeading,
              items: custom,
            ),
          ];
    await _showItems(
      [
        NativeMenuItem(
          label: localizations.reset,
          onSelected: () => player.applyEq(31, List.filled(10, 31)),
        ),
        const NativeMenuItem.separator(),
        ...builtIn,
        ...custom,
      ],
      previews: previews,
      sections: sections,
      icons: {localizations.reset: Icons.restart_alt},
    );
  }
}
