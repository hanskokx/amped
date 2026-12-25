import "package:cupertino_ui/cupertino_ui.dart" show CupertinoIcons;
import "package:fluent_ui/fluent_ui.dart" show FluentIcons;
import "package:material_ui/material_ui.dart";
import "package:yaru/icons.dart";

import "platform_look.dart";

/// The platform's own drawing of a Material icon the app names, or that icon
/// where it has none.
IconData platformIconFor(IconData icon, PlatformLook look) {
  final own = _own[icon];
  if (own == null) return icon;
  return switch (look) {
    PlatformLook.amped || PlatformLook.material => icon,
    PlatformLook.drawnGlass => own.$1,
    PlatformLook.fluent => own.$2,
    PlatformLook.yaru => own.$3,
  };
}

final Map<IconData, (IconData, IconData, IconData)> _own = {
  Icons.search: (CupertinoIcons.search, FluentIcons.search, YaruIcons.search),
  Icons.sort: (
    CupertinoIcons.sort_down,
    FluentIcons.sort,
    YaruIcons.ordered_list,
  ),
  Icons.tune: (
    CupertinoIcons.slider_horizontal_3,
    FluentIcons.settings,
    YaruIcons.settings,
  ),
  Icons.volume_up_outlined: (
    CupertinoIcons.speaker_2,
    FluentIcons.volume3,
    YaruIcons.speaker_high,
  ),
  Icons.movie_outlined: (
    CupertinoIcons.film,
    FluentIcons.video,
    YaruIcons.video,
  ),
  Icons.library_music_outlined: (
    CupertinoIcons.music_albums,
    FluentIcons.music_in_collection,
    YaruIcons.music_note,
  ),
  Icons.dns_outlined: (
    CupertinoIcons.tray_2,
    FluentIcons.server,
    YaruIcons.server,
  ),
  Icons.download_for_offline_outlined: (
    CupertinoIcons.arrow_down_circle,
    FluentIcons.download,
    YaruIcons.download,
  ),
  Icons.notifications_outlined: (
    CupertinoIcons.bell,
    FluentIcons.ringer,
    YaruIcons.notification,
  ),
  Icons.web_asset_outlined: (
    CupertinoIcons.macwindow,
    FluentIcons.system,
    YaruIcons.window,
  ),
  Icons.palette_outlined: (
    CupertinoIcons.paintbrush,
    FluentIcons.color,
    YaruIcons.colors,
  ),
  Icons.inventory_2_outlined: (
    CupertinoIcons.archivebox,
    FluentIcons.archive,
    YaruIcons.package_deb,
  ),
  Icons.cloud_download_outlined: (
    CupertinoIcons.cloud_download,
    FluentIcons.cloud_download,
    YaruIcons.cloud,
  ),
  Icons.graphic_eq: (
    CupertinoIcons.waveform,
    FluentIcons.equalizer,
    YaruIcons.music_note,
  ),
  Icons.system_update_alt: (
    CupertinoIcons.arrow_down_square,
    FluentIcons.sync,
    YaruIcons.update,
  ),
  Icons.album_outlined: (
    CupertinoIcons.smallcircle_circle,
    FluentIcons.music_note,
    YaruIcons.media_play,
  ),
  Icons.devices_outlined: (
    CupertinoIcons.device_laptop,
    FluentIcons.devices3,
    YaruIcons.computer,
  ),
};

/// What an icon stands for; each platform draws it from its own set.
enum PlatformIcon {
  settings,
  play,
  folder,
  color,
  search;

  IconData of(PlatformLook look) => switch (look) {
    PlatformLook.amped || PlatformLook.material => switch (this) {
      settings => Icons.settings,
      play => Icons.play_arrow,
      folder => Icons.folder_outlined,
      color => Icons.palette_outlined,
      search => Icons.search,
    },
    PlatformLook.drawnGlass => switch (this) {
      settings => CupertinoIcons.gear,
      play => CupertinoIcons.play_fill,
      folder => CupertinoIcons.folder,
      color => CupertinoIcons.paintbrush,
      search => CupertinoIcons.search,
    },
    PlatformLook.fluent => switch (this) {
      settings => FluentIcons.settings,
      play => FluentIcons.play,
      folder => FluentIcons.folder_open,
      color => FluentIcons.color,
      search => FluentIcons.search,
    },
    PlatformLook.yaru => switch (this) {
      settings => YaruIcons.settings,
      play => YaruIcons.media_play,
      folder => YaruIcons.folder,
      color => YaruIcons.colors,
      search => YaruIcons.search,
    },
  };
}
