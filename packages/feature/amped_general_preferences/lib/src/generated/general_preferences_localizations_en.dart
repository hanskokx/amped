// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'general_preferences_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class GeneralPreferencesLocalizationsEn
    extends GeneralPreferencesLocalizations {
  GeneralPreferencesLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get generalPreferencesTitle => 'General';

  @override
  String get generalPreferencesHint =>
      'How Amped looks and behaves. Skinned windows follow their skin.';

  @override
  String get appearanceGroup => 'Appearance';

  @override
  String get themeLabel => 'Theme';

  @override
  String get themeSystem => 'Auto';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get tintLabel => 'Tint';

  @override
  String get tintViolet => 'Amped violet';

  @override
  String get tintBlue => 'Blue';

  @override
  String get tintTeal => 'Teal';

  @override
  String get tintGreen => 'Green';

  @override
  String get tintAmber => 'Amber';

  @override
  String get tintOrange => 'Orange';

  @override
  String get tintRed => 'Red';

  @override
  String get tintPink => 'Pink';

  @override
  String get tintGraphite => 'Graphite';

  @override
  String get tintColors => 'Color';

  @override
  String get tintSkin => 'Match the skin';

  @override
  String get tintSkinHint => 'Takes the tint from the skin that is on.';

  @override
  String get tintSystem => 'Match the system';

  @override
  String get tintSystemHint =>
      'Takes the accent color from your system\'s settings.';

  @override
  String get tintOwn => 'Choose my own';

  @override
  String get tintOwnHint => 'Pick one of Amped\'s colors, or any other.';

  @override
  String get tintCustom => 'Custom color';

  @override
  String get tintWheel => 'Color wheel';

  @override
  String get tintBrightness => 'Brightness';

  @override
  String get tintHex => 'HEX';

  @override
  String get tintRgb => 'RGB';

  @override
  String get tintHsl => 'HSL';

  @override
  String get studioPreferencesTitle => 'Studio';

  @override
  String get studioPreferencesHint =>
      'How the skin and visualizer studios look.';

  @override
  String get studioBrightness => 'Brightness';

  @override
  String get studioMatchAmped => 'Match Amped';

  @override
  String get studioEditorThemes => 'Code editor';

  @override
  String get studioLightTheme => 'Light theme';

  @override
  String get studioDarkTheme => 'Dark theme';

  @override
  String get studioAmpedTheme => 'Amped';

  @override
  String studioThemeCredit(String theme, String author) {
    return '$theme is after $author\'s theme';
  }

  @override
  String get studioImportTheme => 'Import theme…';

  @override
  String get studioImportHint => 'A VS Code color theme, as a .json file';

  @override
  String get studioImportUnreadable =>
      'That file couldn\'t be read as a theme.';

  @override
  String get studioImportNoColors => 'That file holds no colors.';

  @override
  String get studioImportInclude =>
      'That theme builds on another file, which can\'t be imported.';

  @override
  String studioRemoveTheme(String theme) {
    return 'Remove $theme';
  }

  @override
  String get studioThemePreview => 'Theme preview';

  @override
  String get studioFontGroup => 'Font';

  @override
  String get studioFont => 'Font';

  @override
  String get studioFontOwn => 'Default (JetBrains Mono)';

  @override
  String get studioFontSearch => 'Search fonts';

  @override
  String get studioFontLoad => 'Load a font file…';

  @override
  String studioFontRemove(String font) {
    return 'Remove $font';
  }

  @override
  String get studioFontMonospaced => 'Monospaced';

  @override
  String get studioFontSansSerif => 'Sans serif';

  @override
  String get studioFontSerif => 'Serif';

  @override
  String get studioFontScript => 'Script';

  @override
  String get studioFontDecorative => 'Decorative';

  @override
  String get studioFontOther => 'Other';

  @override
  String get studioFontSize => 'Size';

  @override
  String get studioLineHeight => 'Line height';

  @override
  String get studioDefault => 'Default';

  @override
  String get studioFontAdvanced => 'Advanced';

  @override
  String get studioLigatures => 'Ligatures';

  @override
  String get studioLetterSpacing => 'Letter spacing';

  @override
  String get studioFeatures => 'OpenType features';

  @override
  String get studioFeaturesHint =>
      'Tags the font understands, such as ss01 or zero; -tag turns one off.';

  @override
  String get backupPageTitle => 'Backup and restore';

  @override
  String get backupPageHint =>
      'Save your setup to a file, or bring one back. Passwords are not included.';

  @override
  String get backupPageSummary => 'Save or restore your setup';

  @override
  String get backupSkinsGroup => 'Skins to back up';

  @override
  String get backupAllSkins => 'Include all installed skins';

  @override
  String get backupCurrentSkin => 'Include current skin';

  @override
  String get backupAction => 'Back up…';

  @override
  String get backupActionHint =>
      'Settings, playlists, library records, skins and presets.';

  @override
  String get restoreBackupAction => 'Restore…';

  @override
  String get restoreBackupActionHint => 'Overwrites your current settings.';
}
