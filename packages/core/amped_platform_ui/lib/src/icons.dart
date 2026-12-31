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
  Icons.access_time: (CupertinoIcons.clock, FluentIcons.clock, YaruIcons.clock),
  Icons.border_color: (
    CupertinoIcons.pencil_outline,
    FluentIcons.edit,
    YaruIcons.pen,
  ),
  Icons.draw_outlined: (
    CupertinoIcons.signature,
    FluentIcons.pen_workspace,
    YaruIcons.pen,
  ),
  Icons.filter_b_and_w: (
    CupertinoIcons.circle_lefthalf_fill,
    FluentIcons.contrast,
    Icons.filter_b_and_w,
  ),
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
  Icons.subdirectory_arrow_right: (
    CupertinoIcons.arrow_turn_down_right,
    FluentIcons.return_key,
    Icons.subdirectory_arrow_right,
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
  Icons.video_library: (
    CupertinoIcons.film_fill,
    FluentIcons.video,
    YaruIcons.video,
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
  Icons.add_photo_alternate_outlined: (
    CupertinoIcons.photo_on_rectangle,
    FluentIcons.photo2_add,
    YaruIcons.insert_image,
  ),
  Icons.add_to_photos_outlined: (
    CupertinoIcons.plus_rectangle_on_rectangle,
    FluentIcons.photo_collection,
    YaruIcons.insert_image,
  ),
  Icons.ads_click: (
    CupertinoIcons.hand_point_right,
    FluentIcons.touch_pointer,
    YaruIcons.cursor,
  ),
  Icons.airplay: (
    CupertinoIcons.tv,
    FluentIcons.t_v_monitor,
    YaruIcons.television,
  ),
  Icons.aspect_ratio: (
    Icons.aspect_ratio,
    FluentIcons.size_legacy,
    YaruIcons.zoom_fit_best,
  ),
  Icons.audiotrack: (
    CupertinoIcons.music_note,
    FluentIcons.music_note,
    YaruIcons.music_note,
  ),
  Icons.auto_awesome: (
    CupertinoIcons.sparkles,
    FluentIcons.auto_enhance_on,
    Icons.auto_awesome,
  ),
  Icons.auto_awesome_motion_outlined: (
    CupertinoIcons.square_stack_3d_up,
    FluentIcons.play_resume,
    Icons.auto_awesome_motion_outlined,
  ),
  Icons.auto_awesome_outlined: (
    CupertinoIcons.sparkles,
    FluentIcons.auto_enhance_on,
    Icons.auto_awesome_outlined,
  ),
  Icons.auto_fix_high: (
    CupertinoIcons.wand_stars,
    FluentIcons.auto_enhance_on,
    Icons.auto_fix_high,
  ),
  Icons.auto_fix_normal: (
    CupertinoIcons.wand_stars_inverse,
    FluentIcons.auto_enhance_off,
    Icons.auto_fix_normal,
  ),
  Icons.blur_circular: (
    CupertinoIcons.circle_grid_hex,
    FluentIcons.blob_storage,
    Icons.blur_circular,
  ),
  Icons.bolt_outlined: (
    CupertinoIcons.bolt,
    FluentIcons.lightning_bolt,
    YaruIcons.thunderbolt,
  ),
  Icons.bookmark: (
    CupertinoIcons.bookmark_fill,
    FluentIcons.single_bookmark_solid,
    YaruIcons.bookmark_filled,
  ),
  Icons.bookmark_add_outlined: (
    CupertinoIcons.bookmark,
    FluentIcons.add_bookmark,
    YaruIcons.bookmark,
  ),
  Icons.bookmarks: (
    CupertinoIcons.bookmark_fill,
    FluentIcons.bookmarks,
    YaruIcons.bookmark_filled,
  ),
  Icons.bookmarks_outlined: (
    CupertinoIcons.bookmark,
    FluentIcons.bookmarks,
    YaruIcons.bookmark,
  ),
  Icons.border_clear: (
    CupertinoIcons.square_split_2x2,
    FluentIcons.quad_column,
    Icons.border_clear,
  ),
  Icons.category_outlined: (
    CupertinoIcons.square_on_circle,
    FluentIcons.product_variant,
    Icons.category_outlined,
  ),
  Icons.change_history: (
    CupertinoIcons.triangle,
    FluentIcons.triangle_shape,
    Icons.change_history,
  ),
  Icons.circle: (
    CupertinoIcons.circle_fill,
    FluentIcons.circle_fill,
    YaruIcons.radiobox_filled,
  ),
  Icons.circle_outlined: (
    CupertinoIcons.circle,
    FluentIcons.circle_ring,
    YaruIcons.radiobox,
  ),
  Icons.cloud_queue: (CupertinoIcons.cloud, FluentIcons.cloud, YaruIcons.cloud),
  Icons.colorize: (
    CupertinoIcons.eyedropper,
    FluentIcons.eyedropper,
    YaruIcons.color_select,
  ),
  Icons.content_paste: (
    CupertinoIcons.doc_on_clipboard,
    FluentIcons.paste,
    YaruIcons.paste,
  ),
  Icons.control_point_duplicate: (
    CupertinoIcons.plus_square_on_square,
    FluentIcons.duplicate_row,
    Icons.control_point_duplicate,
  ),
  Icons.create_new_folder_outlined: (
    CupertinoIcons.folder_badge_plus,
    FluentIcons.new_folder,
    YaruIcons.folder_new,
  ),
  Icons.crop_square: (
    CupertinoIcons.square,
    FluentIcons.square_shape,
    YaruIcons.checkbox,
  ),
  Icons.data_object: (
    CupertinoIcons.chevron_left_slash_chevron_right,
    FluentIcons.code,
    YaruIcons.script,
  ),
  Icons.delete_sweep_outlined: (
    CupertinoIcons.trash,
    FluentIcons.delete,
    YaruIcons.trash,
  ),
  Icons.description: (
    CupertinoIcons.doc_text_fill,
    FluentIcons.page_solid,
    YaruIcons.document_filled,
  ),
  Icons.description_outlined: (
    CupertinoIcons.doc_text,
    FluentIcons.page,
    YaruIcons.document,
  ),
  Icons.download_outlined: (
    CupertinoIcons.arrow_down_to_line,
    FluentIcons.download,
    YaruIcons.download,
  ),
  Icons.drag_indicator: (
    CupertinoIcons.line_horizontal_3,
    FluentIcons.gripper_dots_vertical,
    YaruIcons.drag_handle,
  ),
  Icons.drive_file_move_outline: (
    CupertinoIcons.folder_badge_plus,
    FluentIcons.move_to_folder,
    YaruIcons.folder,
  ),
  Icons.drive_file_rename_outline: (
    CupertinoIcons.pencil_ellipsis_rectangle,
    FluentIcons.rename,
    YaruIcons.pen,
  ),
  Icons.edit: (CupertinoIcons.pencil, FluentIcons.edit, YaruIcons.pen),
  Icons.emergency: (
    CupertinoIcons.staroflife_fill,
    FluentIcons.asterisk,
    Icons.emergency,
  ),
  Icons.equalizer: (
    CupertinoIcons.chart_bar,
    FluentIcons.equalizer,
    Icons.equalizer,
  ),
  Icons.error: (
    CupertinoIcons.exclamationmark_circle_fill,
    FluentIcons.error_badge,
    YaruIcons.error_filled,
  ),
  Icons.file_open_outlined: (
    CupertinoIcons.doc_text_viewfinder,
    FluentIcons.open_file,
    YaruIcons.document_open,
  ),
  Icons.filter_b_and_w_outlined: (
    CupertinoIcons.circle_lefthalf_fill,
    FluentIcons.contrast,
    Icons.filter_b_and_w_outlined,
  ),
  Icons.filter_none: (
    CupertinoIcons.square_on_square,
    FluentIcons.chrome_restore,
    YaruIcons.window_restore,
  ),
  Icons.find_replace: (
    CupertinoIcons.arrow_2_squarepath,
    FluentIcons.switch_widget,
    YaruIcons.find_replace,
  ),
  Icons.fit_screen: (
    CupertinoIcons.arrow_up_left_arrow_down_right,
    FluentIcons.fit_page,
    YaruIcons.zoom_fit_best,
  ),
  Icons.flip: (
    CupertinoIcons.arrow_left_right,
    FluentIcons.switch_widget,
    YaruIcons.flip_horizontal,
  ),
  Icons.folder_shared_outlined: (
    CupertinoIcons.folder_badge_person_crop,
    FluentIcons.fabric_network_folder,
    YaruIcons.folder_remote,
  ),
  Icons.format_color_fill: (
    CupertinoIcons.drop,
    FluentIcons.bucket_color,
    Icons.format_color_fill,
  ),
  Icons.format_list_numbered: (
    CupertinoIcons.list_number,
    FluentIcons.numbered_list,
    YaruIcons.ordered_list,
  ),
  Icons.forward_10: (
    CupertinoIcons.goforward_10,
    FluentIcons.skip_forward30,
    Icons.forward_10,
  ),
  Icons.fullscreen: (
    CupertinoIcons.fullscreen,
    FluentIcons.full_screen,
    YaruIcons.fullscreen,
  ),
  Icons.fullscreen_exit: (
    CupertinoIcons.fullscreen_exit,
    FluentIcons.back_to_window,
    YaruIcons.fullscreen_exit,
  ),
  Icons.functions: (
    CupertinoIcons.function,
    FluentIcons.calculator_addition,
    YaruIcons.calculator,
  ),
  Icons.gesture: (
    CupertinoIcons.scribble,
    FluentIcons.pen_workspace,
    YaruIcons.pen,
  ),
  Icons.gradient: (
    CupertinoIcons.circle_lefthalf_fill,
    FluentIcons.color_solid,
    Icons.gradient,
  ),
  Icons.hexagon_outlined: (
    CupertinoIcons.hexagon,
    FluentIcons.hexagon,
    Icons.hexagon_outlined,
  ),
  Icons.highlight_alt: (
    CupertinoIcons.selection_pin_in_out,
    FluentIcons.select_all,
    YaruIcons.selection,
  ),
  Icons.home_outlined: (CupertinoIcons.house, FluentIcons.home, YaruIcons.home),
  Icons.horizontal_rule: (
    CupertinoIcons.minus,
    FluentIcons.calculator_subtract,
    YaruIcons.minus,
  ),
  Icons.hub_outlined: (
    CupertinoIcons.dot_radiowaves_left_right,
    FluentIcons.org,
    YaruIcons.network,
  ),
  Icons.input: (
    CupertinoIcons.square_arrow_right,
    FluentIcons.sign_out,
    YaruIcons.log_in,
  ),
  Icons.insert_drive_file_outlined: (
    CupertinoIcons.doc,
    FluentIcons.page,
    YaruIcons.document,
  ),
  Icons.join_inner: (
    CupertinoIcons.circle_grid_hex,
    FluentIcons.group_object,
    Icons.join_inner,
  ),
  Icons.keyboard_command_key: (
    CupertinoIcons.command,
    FluentIcons.keyboard_classic,
    YaruIcons.keyboard,
  ),
  Icons.layers_clear: (
    CupertinoIcons.square_stack_3d_up_slash,
    FluentIcons.delete,
    Icons.layers_clear,
  ),
  Icons.layers_clear_outlined: (
    CupertinoIcons.square_stack_3d_up_slash,
    FluentIcons.delete,
    Icons.layers_clear_outlined,
  ),
  Icons.layers_outlined: (
    CupertinoIcons.square_stack_3d_up,
    FluentIcons.map_layers,
    Icons.layers_outlined,
  ),
  Icons.lens_outlined: (
    CupertinoIcons.circle,
    FluentIcons.circle_ring,
    YaruIcons.radiobox,
  ),
  Icons.link_off: (
    CupertinoIcons.link,
    FluentIcons.remove_link,
    Icons.link_off,
  ),
  Icons.lock: (
    CupertinoIcons.lock_fill,
    FluentIcons.lock_solid,
    YaruIcons.lock_filled,
  ),
  Icons.lock_open_outlined: (
    CupertinoIcons.lock_open,
    FluentIcons.unlock,
    Icons.lock_open_outlined,
  ),
  Icons.memory: (
    CupertinoIcons.memories,
    FluentIcons.processing,
    YaruIcons.chip,
  ),
  Icons.more_horiz: (
    CupertinoIcons.ellipsis,
    FluentIcons.more,
    YaruIcons.view_more_horizontal,
  ),
  Icons.more_time: (
    CupertinoIcons.clock,
    FluentIcons.date_time,
    YaruIcons.clock,
  ),
  Icons.more_vert: (
    CupertinoIcons.ellipsis_vertical,
    FluentIcons.more_vertical,
    YaruIcons.view_more,
  ),
  Icons.mouse_outlined: (
    CupertinoIcons.cursor_rays,
    FluentIcons.touch_pointer,
    YaruIcons.mouse,
  ),
  Icons.movie_creation_outlined: (
    CupertinoIcons.film,
    FluentIcons.my_movies_t_v,
    YaruIcons.video,
  ),
  Icons.my_location: (
    CupertinoIcons.location_fill,
    FluentIcons.bullseye,
    YaruIcons.location,
  ),
  Icons.navigate_before: (
    CupertinoIcons.chevron_left,
    FluentIcons.chevron_left,
    YaruIcons.pan_start,
  ),
  Icons.navigate_next: (
    CupertinoIcons.chevron_right,
    FluentIcons.chevron_right,
    YaruIcons.pan_end,
  ),
  Icons.near_me: (
    CupertinoIcons.location_north_fill,
    FluentIcons.location_fill,
    YaruIcons.location,
  ),
  Icons.near_me_outlined: (
    CupertinoIcons.location_north,
    FluentIcons.location,
    YaruIcons.location,
  ),
  Icons.north_east: (
    CupertinoIcons.arrow_up_right,
    FluentIcons.arrow_up_right,
    Icons.north_east,
  ),
  Icons.note_add_outlined: (
    CupertinoIcons.doc_append,
    FluentIcons.page_add,
    YaruIcons.document_new,
  ),
  Icons.notes: (
    CupertinoIcons.text_alignleft,
    FluentIcons.align_left,
    YaruIcons.justify_left,
  ),
  Icons.palette: (
    CupertinoIcons.paintbrush,
    FluentIcons.color,
    YaruIcons.colors,
  ),
  Icons.pause_circle_filled: (
    CupertinoIcons.pause_circle_fill,
    FluentIcons.circle_pause_solid,
    YaruIcons.media_pause,
  ),
  Icons.play_circle_filled: (
    CupertinoIcons.play_circle_fill,
    FluentIcons.box_play_solid,
    YaruIcons.media_play,
  ),
  Icons.playlist_play: (
    CupertinoIcons.music_note_list,
    FluentIcons.playlist_music,
    YaruIcons.playlist_play,
  ),
  Icons.preview_outlined: (
    CupertinoIcons.eye,
    FluentIcons.red_eye,
    YaruIcons.eye,
  ),
  Icons.radio_button_unchecked: (
    CupertinoIcons.circle,
    FluentIcons.circle_ring,
    YaruIcons.radiobox,
  ),
  Icons.recent_actors: (
    CupertinoIcons.person_2,
    FluentIcons.people,
    YaruIcons.users,
  ),
  Icons.redo: (
    CupertinoIcons.arrow_uturn_right,
    FluentIcons.redo,
    YaruIcons.redo,
  ),
  Icons.remove: (CupertinoIcons.minus, FluentIcons.remove, YaruIcons.minus),
  Icons.repeat: (
    CupertinoIcons.repeat,
    FluentIcons.repeat_all,
    YaruIcons.repeat,
  ),
  Icons.repeat_one: (
    CupertinoIcons.repeat_1,
    FluentIcons.repeat_one,
    YaruIcons.repeat_single,
  ),
  Icons.replay: (
    CupertinoIcons.arrow_counterclockwise,
    FluentIcons.refresh,
    YaruIcons.refresh,
  ),
  Icons.replay_10: (
    CupertinoIcons.gobackward_10,
    FluentIcons.skip_back10,
    Icons.replay_10,
  ),
  Icons.rounded_corner: (
    CupertinoIcons.app,
    FluentIcons.rectangle_shape,
    Icons.rounded_corner,
  ),
  Icons.save_alt: (
    CupertinoIcons.square_arrow_down,
    FluentIcons.download,
    YaruIcons.save,
  ),
  Icons.schedule: (CupertinoIcons.clock, FluentIcons.clock, YaruIcons.clock),
  Icons.segment: (
    CupertinoIcons.line_horizontal_3_decrease,
    FluentIcons.align_left,
    Icons.segment,
  ),
  Icons.settings_outlined: (
    CupertinoIcons.gear,
    FluentIcons.settings,
    YaruIcons.settings,
  ),
  Icons.settings_backup_restore: (
    CupertinoIcons.arrow_counterclockwise_circle,
    FluentIcons.history,
    YaruIcons.history,
  ),
  Icons.share: (CupertinoIcons.share, FluentIcons.share, YaruIcons.share),
  Icons.shuffle: (
    CupertinoIcons.shuffle,
    FluentIcons.repeat_all,
    YaruIcons.shuffle,
  ),
  Icons.shuffle_on: (
    CupertinoIcons.shuffle,
    FluentIcons.repeat_all,
    YaruIcons.shuffle,
  ),
  Icons.skip_next: (
    CupertinoIcons.forward_end_fill,
    FluentIcons.next,
    YaruIcons.skip_forward,
  ),
  Icons.skip_previous: (
    CupertinoIcons.backward_end_fill,
    FluentIcons.previous,
    YaruIcons.skip_backward,
  ),
  Icons.south_east: (
    CupertinoIcons.arrow_down_right,
    FluentIcons.arrow_down_right8,
    Icons.south_east,
  ),
  Icons.square: (
    CupertinoIcons.square_fill,
    FluentIcons.stop_solid,
    YaruIcons.checkbox_filled,
  ),
  Icons.star_outline: (
    CupertinoIcons.star,
    FluentIcons.favorite_star,
    YaruIcons.star,
  ),
  Icons.stop: (
    CupertinoIcons.stop_fill,
    FluentIcons.stop_solid,
    YaruIcons.media_stop,
  ),
  Icons.storage: (
    CupertinoIcons.archivebox,
    FluentIcons.save,
    YaruIcons.drive_harddisk,
  ),
  Icons.straighten: (
    CupertinoIcons.resize_h,
    FluentIcons.line,
    Icons.straighten,
  ),
  Icons.subtitles: (
    CupertinoIcons.captions_bubble_fill,
    FluentIcons.cc,
    YaruIcons.subtitles,
  ),
  Icons.subtitles_off_outlined: (
    CupertinoIcons.captions_bubble,
    FluentIcons.cc,
    YaruIcons.subtitles,
  ),
  Icons.swap_calls: (
    CupertinoIcons.arrow_up_arrow_down,
    FluentIcons.switch_widget,
    YaruIcons.send_receive,
  ),
  Icons.tag: (CupertinoIcons.number, FluentIcons.number_symbol, YaruIcons.tag),
  Icons.title: (CupertinoIcons.textformat, FluentIcons.title, YaruIcons.font),
  Icons.tour_outlined: (CupertinoIcons.flag, FluentIcons.flag, YaruIcons.flag),
  Icons.travel_explore: (
    CupertinoIcons.globe,
    FluentIcons.globe,
    YaruIcons.globe,
  ),
  Icons.undo: (
    CupertinoIcons.arrow_uturn_left,
    FluentIcons.undo,
    YaruIcons.undo,
  ),
  Icons.upload: (
    CupertinoIcons.square_arrow_up,
    FluentIcons.upload,
    Icons.upload,
  ),
  Icons.upload_file_outlined: (
    CupertinoIcons.doc_append,
    FluentIcons.bulk_upload,
    YaruIcons.document_open,
  ),
  Icons.view_column_outlined: (
    CupertinoIcons.rectangle_split_3x1,
    FluentIcons.triple_column,
    Icons.view_column_outlined,
  ),
  Icons.visibility_outlined: (
    CupertinoIcons.eye,
    FluentIcons.red_eye,
    YaruIcons.eye,
  ),
  Icons.volume_off: (
    CupertinoIcons.volume_off,
    FluentIcons.volume_disabled,
    YaruIcons.speaker_muted,
  ),
  Icons.volume_up: (
    CupertinoIcons.volume_up,
    FluentIcons.volume3,
    YaruIcons.speaker_high,
  ),
  Icons.web_asset: (
    CupertinoIcons.macwindow,
    FluentIcons.document_management,
    YaruIcons.window,
  ),
  Icons.wifi: (
    CupertinoIcons.wifi,
    FluentIcons.wifi,
    YaruIcons.network_wireless,
  ),
  Icons.zoom_in: (CupertinoIcons.zoom_in, FluentIcons.add, YaruIcons.zoom_in),
  Icons.zoom_out: (
    CupertinoIcons.zoom_out,
    FluentIcons.remove,
    YaruIcons.zoom_out,
  ),
  Icons.widgets_outlined: (
    CupertinoIcons.square_grid_2x2,
    FluentIcons.grid_view_medium,
    YaruIcons.app_grid,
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
