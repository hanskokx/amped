import "dart:io";

import "package:amped_l10n/amped_l10n.dart";
import "package:amped_playlist/amped_playlist.dart";
import "package:amped_playlist/src/generated/playlist_localizations.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";
import "package:window_dock/window_dock.dart";

void main() {
  final l = lookupAppLocalizations(const Locale("en"));
  final l10n = lookupPlaylistLocalizations(const Locale("en"));
  late Directory dir;
  late Playlist playlist;

  setUp(() async {
    dir = Directory.systemTemp.createTempSync("playlist_menu");
    playlist = Playlist();
    await playlist.add([
      for (final n in ["b.mp3", "a.mp3", "c.mp3"])
        (File("${dir.path}/$n")..createSync()).path,
    ]);
  });
  tearDown(() => dir.deleteSync(recursive: true));

  NativeMenuItem item(List<NativeMenuItem> items, String label) =>
      items.firstWhere((i) => i.label == label);

  test("the Remove menu removes, crops and clears", () {
    final menu = PlaylistMenu.remove(playlist, l);
    expect(menu.map((i) => i.label), [
      l.removeSelected,
      l10n.cropSelected,
      l.clearPlaylist,
      l.remove,
    ]);
    playlist.select({0});
    item(menu, l.removeSelected).onSelected!();
    expect(playlist.entries, hasLength(2));
    playlist.select({0});
    item(menu, l10n.cropSelected).onSelected!();
    expect(playlist.entries, hasLength(1));
    item(menu, l.clearPlaylist).onSelected!();
    expect(playlist.entries, isEmpty);
    final misc = item(menu, l.remove).children;
    expect(misc.map((i) => i.label), [
      l10n.removeMissingFiles,
      l10n.physicallyRemoveFiles,
    ]);
    item(misc, l10n.removeMissingFiles).onSelected!();
  });

  test("the Select menu selects, deselects and inverts", () {
    final menu = PlaylistMenu.select(playlist, l);
    item(menu, l.selectAll).onSelected!();
    expect(playlist.selected, {0, 1, 2});
    item(menu, l.invertSelection).onSelected!();
    expect(playlist.selected, isEmpty);
    playlist.select({1});
    item(menu, l.selectNone).onSelected!();
    expect(playlist.selected, isEmpty);
  });

  test("the Sort menu sorts and reverses the list", () async {
    final sort = PlaylistMenu.sort(playlist, l);
    String names() =>
        playlist.entries.map((e) => e.location.split("/").last).join(",");
    for (final label in [
      l.sortByTitle,
      l.sortByFilename,
      l.sortByPath,
      l.sortByArtist,
      l.sortByAlbum,
      l.sortByArtistAlbum,
    ]) {
      item(sort, label).onSelected!();
    }
    await Future<void>.delayed(const Duration(milliseconds: 200));
    item(sort, l.sortByFilename).onSelected!();
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(names(), "a.mp3,b.mp3,c.mp3");
    item(sort, l.reverseList).onSelected!();
    expect(names(), "c.mp3,b.mp3,a.mp3");
    item(sort, l.randomizeList).onSelected!();
    expect(playlist.entries, hasLength(3));
  });

  test("the Misc menu nests File info, Sort and Misc", () async {
    var infoOpened = false;
    var rebuilt = false;
    final menu = PlaylistMenu.misc(
      playlist,
      l,
      onFileInfo: () => infoOpened = true,
      onRebuildTitles: () => rebuilt = true,
    );
    final info = item(menu, l.fileInfo).children;
    item(info, l.fileInfoEllipsis).onSelected!();
    expect(infoOpened, isTrue);
    expect(info.map((i) => i.label), contains(l10n.playlistEntryEllipsis));
    expect(item(menu, l.sort).children, isNotEmpty);
    final options = item(menu, l.misc).children;
    item(options, l.rebuildTitles).onSelected!();
    expect(rebuilt, isTrue);
    // Without a handler it rebuilds the selected titles itself.
    final plain = PlaylistMenu.miscOptions(playlist, l);
    playlist.select({0});
    item(plain, l.rebuildTitles).onSelected!();
    await Future<void>.delayed(const Duration(milliseconds: 100));
  });
}
