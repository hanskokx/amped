/// Whether a setting goes into a backup, and where it may be restored.
enum SettingScope {
  /// Restored on any system.
  portable,

  /// Paths, window positions and sizes: restored only on the kind of system
  /// that made the backup.
  samePlatform,

  /// Running state and secrets: never backed up, never replaced.
  never,
}

/// The scope of [key]; null for a key that is not listed, which is neither
/// backed up nor restored. Every new setting is listed here.
SettingScope? settingScope(String key) {
  final exact = _keys[key];
  if (exact != null) return exact;
  for (final MapEntry(key: prefix, value: scope) in _prefixes.entries) {
    if (key.startsWith(prefix)) return scope;
  }
  return null;
}

const Map<String, SettingScope> _prefixes = {
  "amped.remote.": SettingScope.never,
  "amped.window_": SettingScope.samePlatform,
  "amped.dialog_": SettingScope.samePlatform,
  "amped.modern_layout.": SettingScope.samePlatform,
  "amped.tray_": SettingScope.samePlatform,
  "amped.settings_version.": SettingScope.portable,
  "amped.vis_config.": SettingScope.portable,
  "amped.custom_color_themes.": SettingScope.portable,
  "amped.extra_open.": SettingScope.portable,
  // The page each downloaded skin came from.
  "amped.skin_source.": SettingScope.portable,
  "amped.studio.": SettingScope.portable,
  "amped.skin_studio.": SettingScope.portable,
  "amped.skinStudio.": SettingScope.portable,
  // What modern skins remember of their own options.
  "wasabi.private.": SettingScope.portable,
};

const Map<String, SettingScope> _keys = {
  "amped.file_types": SettingScope.never,
  "amped.starting": SettingScope.never,
  "amped.update_opened": SettingScope.never,
  "amped.postponed_sign_in": SettingScope.never,
  "amped.library_refreshed": SettingScope.never,
  "amped.pl_recovery_position": SettingScope.never,
  "amped.invalid": SettingScope.never,
  "downloads.queue": SettingScope.never,
  "downloads.pending": SettingScope.never,

  "downloads.settings": SettingScope.portable,

  "amped.window_shade": SettingScope.portable,
  "amped.watch_folders": SettingScope.samePlatform,
  "amped.watch_folder_kinds": SettingScope.samePlatform,
  "amped.video_folders": SettingScope.samePlatform,
  "amped.rip_folder": SettingScope.samePlatform,
  "amped.ui_scale": SettingScope.samePlatform,
  "amped.main_scale": SettingScope.samePlatform,
  "amped.mobile_window_stack": SettingScope.samePlatform,
  "amped.native_notifications": SettingScope.samePlatform,
  "amped.notification_position": SettingScope.samePlatform,
  "amped.skin_icons": SettingScope.samePlatform,
  "amped.always_on_top": SettingScope.samePlatform,
  "amped.video_always_on_top": SettingScope.samePlatform,

  "amped.active_skin": SettingScope.portable,
  "amped.actual_time": SettingScope.portable,
  "amped.albumart": SettingScope.portable,
  "amped.albumart_lock_aspect": SettingScope.portable,
  "amped.albumart_open": SettingScope.portable,
  "amped.auto_resume": SettingScope.portable,
  "amped.backup_all_skins": SettingScope.portable,
  "amped.backup_current_skin": SettingScope.portable,
  "amped.classic_vis": SettingScope.portable,
  "amped.crossfade": SettingScope.portable,
  "amped.episode_click_action": SettingScope.portable,
  "amped.eq_auto": SettingScope.portable,
  "amped.eq_autoload_presets": SettingScope.portable,
  "amped.eq_bands": SettingScope.portable,
  "amped.eq_enabled": SettingScope.portable,
  "amped.eq_last_preset": SettingScope.portable,
  "amped.eq_open": SettingScope.portable,
  "amped.eq_preamp": SettingScope.portable,
  "amped.eq_presets": SettingScope.portable,
  "amped.eq_presets_seed_version": SettingScope.portable,
  "amped.eq_shade": SettingScope.portable,
  "amped.frames": SettingScope.portable,
  "amped.homeWidgetStyle": SettingScope.portable,
  "amped.keep_pitch": SettingScope.portable,
  "amped.library_open": SettingScope.portable,
  "amped.library_sources": SettingScope.portable,
  "amped.library_view": SettingScope.portable,
  "amped.main_open": SettingScope.portable,
  "amped.mobile_library_open": SettingScope.portable,
  "amped.mobile_menu_guide_seen": SettingScope.portable,
  "amped.mobile_menu_guide_seen_steps": SettingScope.portable,
  "amped.mobile_menu_guide_step": SettingScope.portable,
  "amped.mobile_vis_folded": SettingScope.portable,
  "amped.mobile_vis_open": SettingScope.portable,
  "amped.new_episode_notifications_enabled": SettingScope.portable,
  "amped.notifications_enabled": SettingScope.portable,
  "amped.pl_open": SettingScope.portable,
  "amped.pl_position": SettingScope.portable,
  "amped.pl_save_format": SettingScope.portable,
  "amped.pl_shade": SettingScope.portable,
  "amped.radio_favorites": SettingScope.portable,
  "amped.random_skin": SettingScope.portable,
  "amped.rip_add_to_library": SettingScope.portable,
  "amped.rip_bitrate": SettingScope.portable,
  "amped.rip_embed_cover": SettingScope.portable,
  "amped.rip_format": SettingScope.portable,
  "amped.rip_template": SettingScope.portable,
  "amped.rip_vbr": SettingScope.portable,
  "amped.rip_vbr_quality": SettingScope.portable,
  "amped.themeMode": SettingScope.portable,
  "amped.themeTint": SettingScope.portable,
  "amped.themeTintBeforeSkin": SettingScope.portable,
  "amped.themeTintColor": SettingScope.portable,
  "amped.thinger_open": SettingScope.portable,
  "amped.time_remaining": SettingScope.portable,
  "amped.update_mode": SettingScope.portable,
  "amped.video_auto_resume": SettingScope.portable,
  "amped.video_autoclose": SettingScope.portable,
  "amped.video_autoopen": SettingScope.portable,
  "amped.video_open": SettingScope.portable,
  "amped.video_stopclose": SettingScope.portable,
  "amped.vis_plugin": SettingScope.portable,
};
