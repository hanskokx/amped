// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'skins_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class SkinsLocalizationsEn extends SkinsLocalizations {
  SkinsLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get skinBrowserSearchHint => 'Search the skin collection';

  @override
  String get skinBrowserInstall => 'Download and install';

  @override
  String get skinBrowserPrevious => 'Previous skin';

  @override
  String get skinBrowserNext => 'Next skin';

  @override
  String get skinBrowserInstalled => 'Installed';

  @override
  String get skinBrowserNoResults => 'No skins found.';

  @override
  String get skinBrowserSort => 'Sort';

  @override
  String get skinBrowserUse => 'Download and use';

  @override
  String get skinBrowserDownloading => 'Downloading...';

  @override
  String get skinBrowserClear => 'Clear search';

  @override
  String get skinSortPopular => 'Most downloaded';

  @override
  String get skinSortNewest => 'Newest';

  @override
  String get skinBrowserFilter => 'Filter';

  @override
  String get skinKindAll => 'All skins';

  @override
  String get skinKindClassic => 'Classic skins';

  @override
  String get skinKindModern => 'Modern skins';

  @override
  String get skinKindAudacious => 'Audacious skins';

  @override
  String get skinBrowserCreditDesktop =>
      'Skins are third-party content from archive.org and gnome-look.org, provided as is. We don\'t review or endorse them and aren\'t responsible for them. Use at your own risk.';

  @override
  String get skinBrowserCreditGnomeLink => 'gnome-look.org';

  @override
  String get skinBrowserOffline =>
      'Can\'t connect to the internet. Check your connection and try again.';

  @override
  String get skinBrowserUnreachable =>
      'The skin sources can\'t be reached right now. Try again later.';

  @override
  String get skinBrowserCreditGnome =>
      'Skins are third-party content from gnome-look.org, provided as is. We don\'t review or endorse them and aren\'t responsible for them. Use at your own risk.';

  @override
  String get skinReportBroken => 'Report broken skin';

  @override
  String get skinSortRandom => 'Random';

  @override
  String skinBrowserError(String error) {
    return 'Couldn\'t reach the skin library: $error';
  }

  @override
  String get skinBrowserRetry => 'Retry';

  @override
  String get skinBrowserCredit =>
      'Skins are third-party content from archive.org, provided as is. We don\'t review or endorse them and aren\'t responsible for them. Use at your own risk.';

  @override
  String get skinBrowserCreditLink => 'archive.org';

  @override
  String get skinWindowsHint =>
      'Panels this skin brings of its own, such as its color and opacity settings.';

  @override
  String get skinWindowsHintInactive =>
      'Put this skin on to open the panels it brings of its own.';

  @override
  String get modernSettingsWindows => 'Windows';

  @override
  String get modernSettingsSkinOptions => 'Skin options';

  @override
  String get modernSettings => 'Skin Settings';

  @override
  String get modernSkin => 'Modern skin';

  @override
  String get classicSkin => 'Classic skin';

  @override
  String get bampSkin => 'Bamp skin';

  @override
  String get audaciousSkin => 'Audacious skin';

  @override
  String get skinInstallHint =>
      'You can also drag a skin file onto any Amped window, or open a .wsz or .wal file with Amped.';

  @override
  String get applyAction => 'Apply';

  @override
  String skinAuthor(String author) {
    return 'By $author';
  }

  @override
  String skinVersion(String version) {
    return 'Version $version';
  }

  @override
  String get skinsSummaryHint =>
      'Pick another skin under Installed, or find new ones under Browser.';

  @override
  String get skinsActiveSection => 'Active skin';

  @override
  String get skinNoPreview => 'No preview is available for this skin.';

  @override
  String get skinComments => 'Comments';

  @override
  String get skinImport => 'Import skin…';

  @override
  String get skinPreviewEnlarge => 'Show larger';

  @override
  String get skinBrowserPreview => 'Preview';

  @override
  String get skinRandomOnTrack => 'Put on a random skin for each new track';

  @override
  String get modernSettingsOptions => 'Options';

  @override
  String get modernSettingsColorThemes => 'Color Themes';

  @override
  String get modernSettingsNoOptions => 'This skin has no options.';

  @override
  String get colorThemeCustom => 'Custom';

  @override
  String get colorThemeClone => 'Clone...';

  @override
  String get colorThemeNewName => 'Theme name';

  @override
  String get colorThemeNoThemes => 'This skin has no color themes.';

  @override
  String get colorThemeRed => 'Red';

  @override
  String get colorThemeGreen => 'Green';

  @override
  String get colorThemeBlue => 'Blue';

  @override
  String get colorThemeGray => 'Grayscale';

  @override
  String get colorThemeGrayNone => 'Off';

  @override
  String get colorThemeGrayBrightest => 'Brightest channel';

  @override
  String get colorThemeGrayAverage => 'Average of channels';

  @override
  String get colorThemeBoost => 'Boost';

  @override
  String get skinsInstalledHint =>
      'Pick the skin that is on, change its settings, or remove skins you no longer use.';

  @override
  String get skinsOnlineHint =>
      'Search the skin archive and install what you find.';

  @override
  String get skinBundleHeading => 'Skin pack';

  @override
  String skinBundleCount(int count) {
    return '$count skins';
  }

  @override
  String get skinBundleHintClick => 'Click a skin to use it.';

  @override
  String get skinBundleHintTap => 'Tap a skin to use it.';

  @override
  String get skinBundleDone => 'Done';
}
