// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'system_tray_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class SystemTrayLocalizationsEn extends SystemTrayLocalizations {
  SystemTrayLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get nothingPlaying => 'Nothing playing';

  @override
  String get trayMiniPlayerShow =>
      'Show a mini-player at the top of the tray menu';

  @override
  String get trayMiniPlayerArtwork => 'Show album art';

  @override
  String get trayMiniPlayerProgress => 'Show playback progress';

  @override
  String get systemTrayPreferences => 'System Tray';

  @override
  String get systemTrayHint =>
      'Choose what happens when you close the main window. Amped can stay in the tray, playing, and come back from its menu.';

  @override
  String get trayModeKeepDock => 'Use system tray (keep Dock icon)';

  @override
  String get trayModeKeepTaskbar => 'Use system tray (keep taskbar entry)';

  @override
  String get trayModeHideTaskbar => 'Use system tray (hide taskbar entry)';

  @override
  String get trayModeKeepDockHint =>
      'Closing the main window hides Amped to the menu bar and keeps playing. The Dock icon stays.';

  @override
  String get trayModeKeepTaskbarHint =>
      'Closing the main window hides Amped to the tray and keeps playing. It has a taskbar entry while its windows are showing.';

  @override
  String get trayModeOffHint =>
      'No tray icon. Closing the main window quits Amped.';

  @override
  String get trayModeHideDockHint =>
      'Amped lives in the menu bar only, with no Dock icon. Closing the main window hides it there.';

  @override
  String get trayModeHideTaskbarHint =>
      'Amped lives in the tray only, and its windows stay off the taskbar. Closing the main window hides it there.';

  @override
  String get trayMenuSection => 'Tray menu';

  @override
  String get trayBehaviorSection => 'Behavior';

  @override
  String get trayMissing =>
      'No system tray was found on this desktop, so Amped is not using one. Closing the main window quits.';

  @override
  String get trayModeOff => 'Do not use system tray';

  @override
  String get trayModeHideDock => 'Use system tray (hide Dock icon)';

  @override
  String get systemTrayPreferencesHint =>
      'How Amped sits in the menu bar or tray, and what its mini player shows.';
}
