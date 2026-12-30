import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'general_preferences_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of GeneralPreferencesLocalizations
/// returned by `GeneralPreferencesLocalizations.of(context)`.
///
/// Applications need to include `GeneralPreferencesLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/general_preferences_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: GeneralPreferencesLocalizations.localizationsDelegates,
///   supportedLocales: GeneralPreferencesLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the GeneralPreferencesLocalizations.supportedLocales
/// property.
abstract class GeneralPreferencesLocalizations {
  GeneralPreferencesLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static GeneralPreferencesLocalizations of(BuildContext context) {
    return Localizations.of<GeneralPreferencesLocalizations>(
      context,
      GeneralPreferencesLocalizations,
    )!;
  }

  static const LocalizationsDelegate<GeneralPreferencesLocalizations> delegate =
      _GeneralPreferencesLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[Locale('en')];

  /// No description provided for @generalPreferencesTitle.
  ///
  /// In en, this message translates to:
  /// **'General'**
  String get generalPreferencesTitle;

  /// No description provided for @generalPreferencesHint.
  ///
  /// In en, this message translates to:
  /// **'How Amped looks and behaves. Skinned windows follow their skin.'**
  String get generalPreferencesHint;

  /// No description provided for @appearanceGroup.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get appearanceGroup;

  /// No description provided for @themeLabel.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get themeLabel;

  /// No description provided for @themeSystem.
  ///
  /// In en, this message translates to:
  /// **'Auto'**
  String get themeSystem;

  /// No description provided for @themeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get themeDark;

  /// No description provided for @tintLabel.
  ///
  /// In en, this message translates to:
  /// **'Tint'**
  String get tintLabel;

  /// No description provided for @tintViolet.
  ///
  /// In en, this message translates to:
  /// **'Amped violet'**
  String get tintViolet;

  /// No description provided for @tintBlue.
  ///
  /// In en, this message translates to:
  /// **'Blue'**
  String get tintBlue;

  /// No description provided for @tintTeal.
  ///
  /// In en, this message translates to:
  /// **'Teal'**
  String get tintTeal;

  /// No description provided for @tintGreen.
  ///
  /// In en, this message translates to:
  /// **'Green'**
  String get tintGreen;

  /// No description provided for @tintAmber.
  ///
  /// In en, this message translates to:
  /// **'Amber'**
  String get tintAmber;

  /// No description provided for @tintOrange.
  ///
  /// In en, this message translates to:
  /// **'Orange'**
  String get tintOrange;

  /// No description provided for @tintRed.
  ///
  /// In en, this message translates to:
  /// **'Red'**
  String get tintRed;

  /// No description provided for @tintPink.
  ///
  /// In en, this message translates to:
  /// **'Pink'**
  String get tintPink;

  /// No description provided for @tintGraphite.
  ///
  /// In en, this message translates to:
  /// **'Graphite'**
  String get tintGraphite;

  /// No description provided for @tintColors.
  ///
  /// In en, this message translates to:
  /// **'Color'**
  String get tintColors;

  /// No description provided for @tintSkin.
  ///
  /// In en, this message translates to:
  /// **'Match the skin'**
  String get tintSkin;

  /// No description provided for @tintSkinHint.
  ///
  /// In en, this message translates to:
  /// **'Takes the tint from the skin that is on.'**
  String get tintSkinHint;

  /// No description provided for @tintSystem.
  ///
  /// In en, this message translates to:
  /// **'Match the system'**
  String get tintSystem;

  /// No description provided for @tintSystemHint.
  ///
  /// In en, this message translates to:
  /// **'Takes the accent color from your system\'s settings.'**
  String get tintSystemHint;

  /// No description provided for @tintOwn.
  ///
  /// In en, this message translates to:
  /// **'Choose my own'**
  String get tintOwn;

  /// No description provided for @tintOwnHint.
  ///
  /// In en, this message translates to:
  /// **'Pick one of Amped\'s colors, or any other.'**
  String get tintOwnHint;

  /// No description provided for @tintCustom.
  ///
  /// In en, this message translates to:
  /// **'Custom color'**
  String get tintCustom;

  /// No description provided for @tintWheel.
  ///
  /// In en, this message translates to:
  /// **'Color wheel'**
  String get tintWheel;

  /// No description provided for @tintBrightness.
  ///
  /// In en, this message translates to:
  /// **'Brightness'**
  String get tintBrightness;

  /// No description provided for @tintHex.
  ///
  /// In en, this message translates to:
  /// **'HEX'**
  String get tintHex;

  /// No description provided for @tintRgb.
  ///
  /// In en, this message translates to:
  /// **'RGB'**
  String get tintRgb;

  /// No description provided for @tintHsl.
  ///
  /// In en, this message translates to:
  /// **'HSL'**
  String get tintHsl;

  /// The Preferences page of the skin and visualizer studios.
  ///
  /// In en, this message translates to:
  /// **'Studio'**
  String get studioPreferencesTitle;

  /// Under the page's title.
  ///
  /// In en, this message translates to:
  /// **'How the skin and visualizer studios look.'**
  String get studioPreferencesHint;

  /// Label: light or dark studios.
  ///
  /// In en, this message translates to:
  /// **'Brightness'**
  String get studioBrightness;

  /// The studios are light or dark as the app is.
  ///
  /// In en, this message translates to:
  /// **'Match Amped'**
  String get studioMatchAmped;

  /// The group of the editor's theme choices.
  ///
  /// In en, this message translates to:
  /// **'Code editor'**
  String get studioEditorThemes;

  /// Label: the editor's theme when light.
  ///
  /// In en, this message translates to:
  /// **'Light theme'**
  String get studioLightTheme;

  /// Label: the editor's theme when dark.
  ///
  /// In en, this message translates to:
  /// **'Dark theme'**
  String get studioDarkTheme;

  /// Amped's own editor theme.
  ///
  /// In en, this message translates to:
  /// **'Amped'**
  String get studioAmpedTheme;

  /// Credit for a theme; tapping opens its page.
  ///
  /// In en, this message translates to:
  /// **'{theme} is after {author}\'s theme'**
  String studioThemeCredit(String theme, String author);

  /// Picks a VS Code theme file.
  ///
  /// In en, this message translates to:
  /// **'Import theme…'**
  String get studioImportTheme;

  /// Under the import button.
  ///
  /// In en, this message translates to:
  /// **'A VS Code color theme, as a .json file'**
  String get studioImportHint;

  /// An import failed.
  ///
  /// In en, this message translates to:
  /// **'That file couldn\'t be read as a theme.'**
  String get studioImportUnreadable;

  /// An import failed.
  ///
  /// In en, this message translates to:
  /// **'That file holds no colors.'**
  String get studioImportNoColors;

  /// An import failed.
  ///
  /// In en, this message translates to:
  /// **'That theme builds on another file, which can\'t be imported.'**
  String get studioImportInclude;

  /// Removes an imported theme.
  ///
  /// In en, this message translates to:
  /// **'Remove {theme}'**
  String studioRemoveTheme(String theme);

  /// A sample of code in the chosen theme's colors.
  ///
  /// In en, this message translates to:
  /// **'Theme preview'**
  String get studioThemePreview;

  /// The group of the editor's font settings.
  ///
  /// In en, this message translates to:
  /// **'Font'**
  String get studioFontGroup;

  /// Label: the editor's font family.
  ///
  /// In en, this message translates to:
  /// **'Font'**
  String get studioFont;

  /// The editor's own font.
  ///
  /// In en, this message translates to:
  /// **'Default (JetBrains Mono)'**
  String get studioFontOwn;

  /// Hint of the font list's search box.
  ///
  /// In en, this message translates to:
  /// **'Search fonts'**
  String get studioFontSearch;

  /// Picks a font file to add.
  ///
  /// In en, this message translates to:
  /// **'Load a font file…'**
  String get studioFontLoad;

  /// Removes a loaded font file.
  ///
  /// In en, this message translates to:
  /// **'Remove {font}'**
  String studioFontRemove(String font);

  /// A group of fonts.
  ///
  /// In en, this message translates to:
  /// **'Monospaced'**
  String get studioFontMonospaced;

  /// A group of fonts.
  ///
  /// In en, this message translates to:
  /// **'Sans serif'**
  String get studioFontSansSerif;

  /// A group of fonts.
  ///
  /// In en, this message translates to:
  /// **'Serif'**
  String get studioFontSerif;

  /// A group of fonts.
  ///
  /// In en, this message translates to:
  /// **'Script'**
  String get studioFontScript;

  /// A group of fonts.
  ///
  /// In en, this message translates to:
  /// **'Decorative'**
  String get studioFontDecorative;

  /// A group of fonts.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get studioFontOther;

  /// Label: the size of code.
  ///
  /// In en, this message translates to:
  /// **'Size'**
  String get studioFontSize;

  /// Label: the height of a line of code.
  ///
  /// In en, this message translates to:
  /// **'Line height'**
  String get studioLineHeight;

  /// The editor's own size or line height.
  ///
  /// In en, this message translates to:
  /// **'Default'**
  String get studioDefault;

  /// The group of lesser font settings.
  ///
  /// In en, this message translates to:
  /// **'Advanced'**
  String get studioFontAdvanced;

  /// A switch: joined characters like => drawn as one.
  ///
  /// In en, this message translates to:
  /// **'Ligatures'**
  String get studioLigatures;

  /// Label: space between characters.
  ///
  /// In en, this message translates to:
  /// **'Letter spacing'**
  String get studioLetterSpacing;

  /// Label: font features typed as tags.
  ///
  /// In en, this message translates to:
  /// **'OpenType features'**
  String get studioFeatures;

  /// Under the OpenType features field.
  ///
  /// In en, this message translates to:
  /// **'Tags the font understands, such as ss01 or zero; -tag turns one off.'**
  String get studioFeaturesHint;

  /// No description provided for @backupPageTitle.
  ///
  /// In en, this message translates to:
  /// **'Backup and restore'**
  String get backupPageTitle;

  /// No description provided for @backupPageHint.
  ///
  /// In en, this message translates to:
  /// **'Save your setup to a file, or bring one back. Passwords are not included.'**
  String get backupPageHint;

  /// No description provided for @backupPageSummary.
  ///
  /// In en, this message translates to:
  /// **'Save or restore your setup'**
  String get backupPageSummary;

  /// No description provided for @backupSkinsGroup.
  ///
  /// In en, this message translates to:
  /// **'Skins to back up'**
  String get backupSkinsGroup;

  /// No description provided for @backupAllSkins.
  ///
  /// In en, this message translates to:
  /// **'Include all installed skins'**
  String get backupAllSkins;

  /// No description provided for @backupCurrentSkin.
  ///
  /// In en, this message translates to:
  /// **'Include current skin'**
  String get backupCurrentSkin;

  /// No description provided for @backupAction.
  ///
  /// In en, this message translates to:
  /// **'Back up…'**
  String get backupAction;

  /// No description provided for @backupActionHint.
  ///
  /// In en, this message translates to:
  /// **'Settings, playlists, library records, skins and presets.'**
  String get backupActionHint;

  /// No description provided for @restoreBackupAction.
  ///
  /// In en, this message translates to:
  /// **'Restore…'**
  String get restoreBackupAction;

  /// No description provided for @restoreBackupActionHint.
  ///
  /// In en, this message translates to:
  /// **'Overwrites your current settings.'**
  String get restoreBackupActionHint;
}

class _GeneralPreferencesLocalizationsDelegate
    extends LocalizationsDelegate<GeneralPreferencesLocalizations> {
  const _GeneralPreferencesLocalizationsDelegate();

  @override
  Future<GeneralPreferencesLocalizations> load(Locale locale) {
    return SynchronousFuture<GeneralPreferencesLocalizations>(
      lookupGeneralPreferencesLocalizations(locale),
    );
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en'].contains(locale.languageCode);

  @override
  bool shouldReload(_GeneralPreferencesLocalizationsDelegate old) => false;
}

GeneralPreferencesLocalizations lookupGeneralPreferencesLocalizations(
  Locale locale,
) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return GeneralPreferencesLocalizationsEn();
  }

  throw FlutterError(
    'GeneralPreferencesLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
