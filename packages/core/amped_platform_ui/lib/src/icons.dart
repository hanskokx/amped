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
  Icons.speaker: (
    CupertinoIcons.speaker_2_fill,
    FluentIcons.volume3,
    YaruIcons.speaker_high,
  ),
  Icons.speaker_group: (
    CupertinoIcons.hifispeaker_fill,
    FluentIcons.volume3,
    YaruIcons.speaker_high,
  ),
  Icons.computer: (
    CupertinoIcons.device_desktop,
    FluentIcons.t_v_monitor,
    YaruIcons.computer,
  ),
  Icons.account_circle_outlined: (
    CupertinoIcons.person_crop_circle,
    FluentIcons.contact,
    YaruIcons.user,
  ),
  Icons.add: (CupertinoIcons.add, FluentIcons.add, YaruIcons.plus),
  Icons.add_circle_outline: (
    CupertinoIcons.add_circled,
    FluentIcons.circle_addition,
    YaruIcons.plus,
  ),
  Icons.album: (
    CupertinoIcons.music_albums_fill,
    FluentIcons.music_note,
    YaruIcons.media_play,
  ),
  Icons.album_outlined: (
    CupertinoIcons.music_albums,
    FluentIcons.music_note,
    YaruIcons.media_play,
  ),
  Icons.arrow_back: (
    CupertinoIcons.chevron_back,
    FluentIcons.back,
    YaruIcons.go_previous,
  ),
  Icons.arrow_downward: (
    CupertinoIcons.arrow_down,
    FluentIcons.down,
    YaruIcons.go_down,
  ),
  Icons.arrow_upward: (
    CupertinoIcons.arrow_up,
    FluentIcons.up,
    YaruIcons.go_up,
  ),
  Icons.arrow_drop_down: (
    CupertinoIcons.chevron_down,
    FluentIcons.chevron_down,
    YaruIcons.pan_down,
  ),
  Icons.arrow_right: (
    CupertinoIcons.chevron_right,
    FluentIcons.chevron_right,
    YaruIcons.pan_end,
  ),
  Icons.audio_file_outlined: (
    CupertinoIcons.music_note,
    FluentIcons.music_note,
    YaruIcons.music_note,
  ),
  Icons.auto_delete_outlined: (
    CupertinoIcons.trash,
    FluentIcons.delete,
    YaruIcons.trash,
  ),
  Icons.autorenew: (
    CupertinoIcons.arrow_2_circlepath,
    FluentIcons.sync,
    YaruIcons.refresh,
  ),
  Icons.badge_outlined: (
    CupertinoIcons.person_crop_rectangle,
    FluentIcons.contact_card,
    YaruIcons.user,
  ),
  Icons.bar_chart: (
    CupertinoIcons.chart_bar,
    FluentIcons.b_i_dashboard,
    Icons.bar_chart,
  ),
  Icons.block: (CupertinoIcons.nosign, FluentIcons.blocked, YaruIcons.stop),
  Icons.bookmark_border: (
    CupertinoIcons.bookmark,
    FluentIcons.single_bookmark,
    YaruIcons.bookmark,
  ),
  Icons.brush_outlined: (
    CupertinoIcons.paintbrush,
    FluentIcons.brush,
    Icons.brush_outlined,
  ),
  Icons.bug_report_outlined: (
    CupertinoIcons.ant,
    FluentIcons.bug,
    // Yaru draws no bug.
    Icons.bug_report_outlined,
  ),
  Icons.build_outlined: (
    CupertinoIcons.wrench,
    FluentIcons.repair,
    YaruIcons.wrench,
  ),
  Icons.chat_bubble_outline: (
    CupertinoIcons.chat_bubble,
    FluentIcons.chat,
    YaruIcons.chat_bubble,
  ),
  Icons.check: (
    CupertinoIcons.check_mark,
    FluentIcons.check_mark,
    YaruIcons.ok_simple,
  ),
  Icons.check_box: (
    CupertinoIcons.checkmark_square,
    FluentIcons.checkbox_composite,
    YaruIcons.checkbox_checked,
  ),
  Icons.check_box_outline_blank: (
    CupertinoIcons.square,
    FluentIcons.checkbox,
    YaruIcons.checkbox,
  ),
  Icons.check_circle: (
    CupertinoIcons.check_mark_circled_solid,
    FluentIcons.completed_solid,
    YaruIcons.ok_filled,
  ),
  Icons.check_circle_outline: (
    CupertinoIcons.check_mark_circled,
    FluentIcons.completed,
    YaruIcons.ok,
  ),
  Icons.checklist: (
    CupertinoIcons.list_bullet,
    Icons.checklist,
    YaruIcons.unordered_list,
  ),
  Icons.chevron_left: (
    CupertinoIcons.chevron_left,
    FluentIcons.chevron_left,
    YaruIcons.pan_start,
  ),
  Icons.chevron_right: (
    CupertinoIcons.chevron_right,
    FluentIcons.chevron_right,
    YaruIcons.pan_end,
  ),
  Icons.close: (
    CupertinoIcons.xmark,
    FluentIcons.chrome_close,
    YaruIcons.window_close,
  ),
  Icons.cloud: (CupertinoIcons.cloud_fill, FluentIcons.cloud, YaruIcons.cloud),
  Icons.cloud_outlined: (
    CupertinoIcons.cloud,
    FluentIcons.cloud,
    YaruIcons.cloud,
  ),
  Icons.cloud_download_outlined: (
    CupertinoIcons.cloud_download,
    FluentIcons.cloud_download,
    YaruIcons.cloud,
  ),
  Icons.cloud_sync_outlined: (
    CupertinoIcons.cloud,
    FluentIcons.cloud_weather,
    YaruIcons.cloud,
  ),
  Icons.code: (
    CupertinoIcons.chevron_left_slash_chevron_right,
    FluentIcons.code,
    YaruIcons.code,
  ),
  Icons.collections_bookmark_outlined: (
    CupertinoIcons.bookmark,
    FluentIcons.library,
    YaruIcons.bookmark,
  ),
  Icons.copy: (CupertinoIcons.doc_on_doc, FluentIcons.copy, YaruIcons.copy),
  Icons.copy_outlined: (
    CupertinoIcons.doc_on_doc,
    FluentIcons.copy,
    YaruIcons.copy,
  ),
  Icons.delete_outline: (
    CupertinoIcons.trash,
    FluentIcons.delete,
    YaruIcons.trash,
  ),
  Icons.deselect: (CupertinoIcons.square, FluentIcons.checkbox, Icons.deselect),
  Icons.call_to_action_outlined: (
    CupertinoIcons.rectangle_dock,
    FluentIcons.app_icon_default,
    YaruIcons.app_grid,
  ),
  Icons.desktop_windows_outlined: (
    CupertinoIcons.desktopcomputer,
    FluentIcons.t_v_monitor,
    YaruIcons.computer,
  ),
  Icons.devices_outlined: (
    CupertinoIcons.device_laptop,
    FluentIcons.devices3,
    YaruIcons.computer,
  ),
  Icons.dns_outlined: (
    CupertinoIcons.tray_2,
    FluentIcons.server,
    YaruIcons.server,
  ),
  Icons.domain: (
    CupertinoIcons.building_2_fill,
    FluentIcons.city_next,
    YaruIcons.home,
  ),
  Icons.done_all: (
    CupertinoIcons.checkmark_alt_circle,
    FluentIcons.accept,
    YaruIcons.ok,
  ),
  Icons.download: (
    CupertinoIcons.arrow_down_to_line,
    FluentIcons.download,
    YaruIcons.download,
  ),
  Icons.download_for_offline_outlined: (
    CupertinoIcons.arrow_down_circle,
    FluentIcons.download,
    YaruIcons.download,
  ),
  Icons.downloading: (
    CupertinoIcons.arrow_down_circle,
    FluentIcons.download,
    YaruIcons.download,
  ),
  Icons.edit_outlined: (CupertinoIcons.pencil, FluentIcons.edit, YaruIcons.pen),
  Icons.error_outline: (
    CupertinoIcons.exclamationmark_circle,
    FluentIcons.error_badge,
    YaruIcons.error,
  ),
  Icons.expand_less: (
    CupertinoIcons.chevron_up,
    FluentIcons.chevron_up,
    YaruIcons.pan_up,
  ),
  Icons.expand_more: (
    CupertinoIcons.chevron_down,
    FluentIcons.chevron_down,
    YaruIcons.pan_down,
  ),
  Icons.keyboard_arrow_down: (
    CupertinoIcons.chevron_down,
    FluentIcons.chevron_down,
    YaruIcons.pan_down,
  ),
  Icons.favorite: (
    CupertinoIcons.heart_fill,
    FluentIcons.heart_fill,
    YaruIcons.heart_filled,
  ),
  Icons.favorite_border: (
    CupertinoIcons.heart,
    FluentIcons.heart,
    YaruIcons.heart,
  ),
  Icons.file_download_outlined: (
    CupertinoIcons.square_arrow_down,
    FluentIcons.download,
    YaruIcons.download,
  ),
  Icons.file_upload_outlined: (
    CupertinoIcons.square_arrow_up,
    FluentIcons.upload,
    YaruIcons.share,
  ),
  Icons.file_open: (
    CupertinoIcons.doc,
    FluentIcons.open_file,
    YaruIcons.document_open,
  ),
  Icons.filter_list: (
    CupertinoIcons.line_horizontal_3_decrease,
    FluentIcons.filter,
    Icons.filter_list,
  ),
  Icons.folder: (
    CupertinoIcons.folder_fill,
    FluentIcons.fabric_folder_fill,
    YaruIcons.folder_filled,
  ),
  Icons.folder_outlined: (
    CupertinoIcons.folder,
    FluentIcons.folder,
    YaruIcons.folder,
  ),
  Icons.folder_open: (
    CupertinoIcons.folder_open,
    FluentIcons.folder_open,
    YaruIcons.folder,
  ),
  Icons.folder_open_outlined: (
    CupertinoIcons.folder_open,
    FluentIcons.folder_open,
    YaruIcons.folder,
  ),
  Icons.folder_off_outlined: (
    CupertinoIcons.folder_badge_minus,
    FluentIcons.folder,
    YaruIcons.folder,
  ),
  Icons.graphic_eq: (
    CupertinoIcons.waveform,
    FluentIcons.equalizer,
    YaruIcons.music_note,
  ),
  Icons.grid_on: (
    CupertinoIcons.square_grid_3x2,
    FluentIcons.grid_view_small,
    YaruIcons.app_grid,
  ),
  Icons.grid_view: (
    CupertinoIcons.square_grid_2x2,
    FluentIcons.grid_view_medium,
    YaruIcons.app_grid,
  ),
  Icons.group: (CupertinoIcons.person_2, FluentIcons.group, YaruIcons.users),
  Icons.headphones_outlined: (
    CupertinoIcons.headphones,
    FluentIcons.headset,
    YaruIcons.headphones,
  ),
  Icons.help_outline: (
    CupertinoIcons.question_circle,
    FluentIcons.help,
    YaruIcons.question,
  ),
  Icons.history: (CupertinoIcons.clock, FluentIcons.history, YaruIcons.history),
  Icons.hourglass_empty: (
    CupertinoIcons.hourglass,
    FluentIcons.hour_glass,
    YaruIcons.clock,
  ),
  Icons.image_outlined: (
    CupertinoIcons.photo,
    FluentIcons.picture,
    YaruIcons.image,
  ),
  Icons.info_outline: (
    CupertinoIcons.info,
    FluentIcons.info,
    YaruIcons.information,
  ),
  Icons.inventory_2_outlined: (
    CupertinoIcons.archivebox,
    FluentIcons.archive,
    YaruIcons.package_deb,
  ),
  Icons.key_outlined: (
    CupertinoIcons.lock_rotation,
    FluentIcons.permissions,
    YaruIcons.key,
  ),
  Icons.vpn_key_outlined: (
    CupertinoIcons.lock_rotation,
    FluentIcons.permissions,
    YaruIcons.key,
  ),
  Icons.label_outline: (CupertinoIcons.tag, FluentIcons.tag, YaruIcons.tag),
  Icons.library_add_outlined: (
    CupertinoIcons.plus_square_on_square,
    FluentIcons.add_to,
    YaruIcons.plus,
  ),
  Icons.library_music: (
    CupertinoIcons.music_albums_fill,
    FluentIcons.music_in_collection,
    YaruIcons.music_note,
  ),
  Icons.library_music_outlined: (
    CupertinoIcons.music_albums,
    FluentIcons.music_in_collection,
    YaruIcons.music_note,
  ),
  Icons.link: (CupertinoIcons.link, FluentIcons.link, Icons.link),
  Icons.live_tv: (CupertinoIcons.tv, FluentIcons.t_v_monitor, YaruIcons.video),
  Icons.lock_open: (
    CupertinoIcons.lock_open,
    FluentIcons.unlock,
    Icons.lock_open,
  ),
  Icons.lock_outline: (CupertinoIcons.lock, FluentIcons.lock, YaruIcons.lock),
  Icons.login: (
    CupertinoIcons.square_arrow_right,
    FluentIcons.signin,
    YaruIcons.log_in,
  ),
  Icons.menu: (
    CupertinoIcons.line_horizontal_3,
    FluentIcons.global_nav_button,
    YaruIcons.menu,
  ),
  Icons.menu_open: (
    CupertinoIcons.sidebar_left,
    FluentIcons.close_pane,
    YaruIcons.menu,
  ),
  Icons.menu_book: (
    CupertinoIcons.book_fill,
    FluentIcons.reading_mode,
    YaruIcons.book,
  ),
  Icons.menu_book_outlined: (
    CupertinoIcons.book,
    FluentIcons.reading_mode,
    YaruIcons.book,
  ),
  Icons.movie: (CupertinoIcons.film_fill, FluentIcons.video, YaruIcons.video),
  Icons.movie_outlined: (
    CupertinoIcons.film,
    FluentIcons.video,
    YaruIcons.video,
  ),
  Icons.music_note: (
    CupertinoIcons.music_note,
    FluentIcons.music_note,
    YaruIcons.music_note,
  ),
  Icons.music_note_outlined: (
    CupertinoIcons.music_note,
    FluentIcons.music_note,
    YaruIcons.music_note,
  ),
  Icons.no_accounts_outlined: (
    CupertinoIcons.person_crop_circle_badge_xmark,
    FluentIcons.block_contact,
    YaruIcons.user,
  ),
  Icons.notifications_active_outlined: (
    CupertinoIcons.bell_fill,
    FluentIcons.ringer_active,
    YaruIcons.notification,
  ),
  Icons.notifications_none: (
    CupertinoIcons.bell,
    FluentIcons.ringer,
    YaruIcons.notification,
  ),
  Icons.notifications_outlined: (
    CupertinoIcons.bell,
    FluentIcons.ringer,
    YaruIcons.notification,
  ),
  Icons.numbers: (
    CupertinoIcons.number,
    FluentIcons.number_symbol,
    YaruIcons.ordered_list,
  ),
  Icons.open_in_browser: (
    CupertinoIcons.globe,
    FluentIcons.globe,
    YaruIcons.globe,
  ),
  Icons.open_in_new: (
    CupertinoIcons.arrow_up_right_square,
    FluentIcons.open_in_new_window,
    YaruIcons.external_link,
  ),
  Icons.palette_outlined: (
    CupertinoIcons.paintbrush,
    FluentIcons.color,
    YaruIcons.colors,
  ),
  Icons.pause: (CupertinoIcons.pause, FluentIcons.pause, YaruIcons.media_pause),
  Icons.percent: (
    CupertinoIcons.percent,
    FluentIcons.calculator_percentage,
    YaruIcons.calculator,
  ),
  Icons.person: (
    CupertinoIcons.person_fill,
    FluentIcons.contact,
    YaruIcons.user,
  ),
  Icons.person_outline: (
    CupertinoIcons.person,
    FluentIcons.contact,
    YaruIcons.user,
  ),
  Icons.person_off_outlined: (
    CupertinoIcons.person_badge_minus,
    FluentIcons.block_contact,
    YaruIcons.user,
  ),
  Icons.photo_size_select_large: (
    CupertinoIcons.photo,
    FluentIcons.picture,
    YaruIcons.image,
  ),
  Icons.pin_outlined: (CupertinoIcons.pin, FluentIcons.pin, YaruIcons.pin),
  Icons.play_arrow: (
    CupertinoIcons.play_fill,
    FluentIcons.play,
    YaruIcons.media_play,
  ),
  Icons.play_circle_outline: (
    CupertinoIcons.play_circle,
    FluentIcons.play,
    YaruIcons.media_play,
  ),
  Icons.stop_circle_outlined: (
    CupertinoIcons.stop_circle,
    FluentIcons.circle_stop,
    YaruIcons.media_stop,
  ),
  Icons.playlist_add: (
    CupertinoIcons.text_badge_plus,
    FluentIcons.playlist_music,
    YaruIcons.playlist,
  ),
  Icons.queue_music: (
    CupertinoIcons.music_note_list,
    FluentIcons.playlist_music,
    YaruIcons.playlist,
  ),
  Icons.podcasts: (
    CupertinoIcons.antenna_radiowaves_left_right,
    FluentIcons.streaming,
    YaruIcons.rss,
  ),
  Icons.radio: (
    CupertinoIcons.antenna_radiowaves_left_right,
    FluentIcons.streaming,
    YaruIcons.radio,
  ),
  Icons.rss_feed: (
    CupertinoIcons.dot_radiowaves_right,
    FluentIcons.streaming,
    YaruIcons.rss,
  ),
  Icons.power_settings_new: (
    CupertinoIcons.power,
    FluentIcons.power_button,
    YaruIcons.shutdown,
  ),
  Icons.refresh: (
    CupertinoIcons.arrow_clockwise,
    FluentIcons.refresh,
    YaruIcons.refresh,
  ),
  Icons.restart_alt: (
    CupertinoIcons.arrow_counterclockwise,
    FluentIcons.reset,
    YaruIcons.refresh,
  ),
  Icons.restore: (
    CupertinoIcons.arrow_counterclockwise,
    FluentIcons.history,
    YaruIcons.history,
  ),
  Icons.remove_circle_outline: (
    CupertinoIcons.minus_circle,
    FluentIcons.blocked2,
    YaruIcons.minus,
  ),
  Icons.save: (
    CupertinoIcons.tray_arrow_down,
    FluentIcons.save,
    YaruIcons.save,
  ),
  Icons.search: (CupertinoIcons.search, FluentIcons.search, YaruIcons.search),
  Icons.search_off: (
    CupertinoIcons.search,
    FluentIcons.search,
    YaruIcons.search,
  ),
  Icons.select_all: (
    CupertinoIcons.checkmark_square,
    FluentIcons.select_all,
    Icons.select_all,
  ),
  Icons.settings_ethernet: (
    CupertinoIcons.arrow_right_arrow_left,
    FluentIcons.plug_disconnected,
    YaruIcons.network,
  ),
  Icons.smartphone: (
    CupertinoIcons.device_phone_portrait,
    FluentIcons.cell_phone,
    YaruIcons.smartphone,
  ),
  Icons.sort: (
    CupertinoIcons.sort_down,
    FluentIcons.sort,
    YaruIcons.ordered_list,
  ),
  Icons.sort_by_alpha: (
    CupertinoIcons.textformat,
    FluentIcons.sort_lines,
    YaruIcons.ordered_list,
  ),
  Icons.swap_horiz: (
    CupertinoIcons.arrow_right_arrow_left,
    FluentIcons.switch_widget,
    YaruIcons.network,
  ),
  Icons.swap_vert: (
    CupertinoIcons.arrow_up_arrow_down,
    FluentIcons.sort,
    YaruIcons.ordered_list,
  ),
  Icons.sync: (
    CupertinoIcons.arrow_2_circlepath,
    FluentIcons.sync,
    YaruIcons.refresh,
  ),
  Icons.system_update_alt: (
    CupertinoIcons.arrow_down_square,
    FluentIcons.sync,
    YaruIcons.update,
  ),
  Icons.task_alt: (
    CupertinoIcons.check_mark_circled,
    FluentIcons.completed,
    YaruIcons.ok,
  ),
  Icons.text_fields: (
    CupertinoIcons.textformat,
    FluentIcons.font,
    YaruIcons.font,
  ),
  Icons.timelapse: (
    CupertinoIcons.timelapse,
    FluentIcons.clock,
    YaruIcons.clock,
  ),
  Icons.timer_outlined: (
    CupertinoIcons.timer,
    FluentIcons.timer,
    YaruIcons.clock,
  ),
  Icons.trending_up: (
    CupertinoIcons.graph_square,
    FluentIcons.trending12,
    Icons.trending_up,
  ),
  Icons.tune: (
    CupertinoIcons.slider_horizontal_3,
    FluentIcons.settings,
    YaruIcons.settings,
  ),
  Icons.tv: (CupertinoIcons.tv, FluentIcons.t_v_monitor, YaruIcons.video),
  Icons.unfold_less: (
    CupertinoIcons.chevron_up_chevron_down,
    FluentIcons.collapse_content,
    YaruIcons.pan_up,
  ),
  Icons.unfold_more: (
    CupertinoIcons.chevron_up_chevron_down,
    FluentIcons.chevron_unfold10,
    YaruIcons.pan_down,
  ),
  Icons.update: (
    CupertinoIcons.arrow_clockwise,
    FluentIcons.update_restore,
    YaruIcons.update,
  ),
  Icons.video_library_outlined: (
    CupertinoIcons.film,
    FluentIcons.video,
    YaruIcons.video,
  ),
  Icons.view_agenda: (
    CupertinoIcons.rectangle_grid_1x2,
    FluentIcons.group_list,
    YaruIcons.unordered_list,
  ),
  Icons.view_column: (
    CupertinoIcons.rectangle_split_3x1,
    FluentIcons.column_options,
    YaruIcons.app_grid,
  ),
  Icons.view_list: (
    CupertinoIcons.list_bullet,
    FluentIcons.list,
    YaruIcons.unordered_list,
  ),
  Icons.view_sidebar: (
    CupertinoIcons.sidebar_right,
    FluentIcons.open_pane,
    YaruIcons.sidebar,
  ),
  Icons.visibility: (CupertinoIcons.eye, FluentIcons.view, YaruIcons.eye),
  Icons.visibility_off: (
    CupertinoIcons.eye_slash,
    FluentIcons.hide3,
    YaruIcons.hide,
  ),
  Icons.visibility_off_outlined: (
    CupertinoIcons.eye_slash,
    FluentIcons.hide3,
    YaruIcons.hide,
  ),
  Icons.volume_up_outlined: (
    CupertinoIcons.speaker_2,
    FluentIcons.volume3,
    YaruIcons.speaker_high,
  ),
  Icons.warning_amber: (
    CupertinoIcons.exclamationmark_triangle,
    FluentIcons.warning,
    YaruIcons.warning,
  ),
  Icons.warning_amber_outlined: (
    CupertinoIcons.exclamationmark_triangle,
    FluentIcons.warning,
    YaruIcons.warning,
  ),
  Icons.water_drop: (
    CupertinoIcons.drop,
    FluentIcons.precipitation,
    YaruIcons.colors,
  ),
  Icons.web_asset_outlined: (
    CupertinoIcons.macwindow,
    FluentIcons.t_v_monitor,
    YaruIcons.window,
  ),
  Icons.window: (
    CupertinoIcons.macwindow,
    FluentIcons.t_v_monitor,
    YaruIcons.window,
  ),
  Icons.blur_on: (
    CupertinoIcons.circle_grid_3x3,
    FluentIcons.blur,
    YaruIcons.app_grid,
  ),
  Icons.broken_image_outlined: (
    CupertinoIcons.photo,
    FluentIcons.file_image,
    YaruIcons.image,
  ),
  Icons.close_fullscreen: (
    CupertinoIcons.arrow_down_right_arrow_up_left,
    FluentIcons.back_to_window,
    YaruIcons.window_restore,
  ),
  Icons.cast: (CupertinoIcons.tv, FluentIcons.streaming, YaruIcons.screen),
  Icons.cast_connected: (
    CupertinoIcons.tv_fill,
    FluentIcons.streaming,
    YaruIcons.screen,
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
