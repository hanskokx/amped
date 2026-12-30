import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'skins_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of SkinsLocalizations
/// returned by `SkinsLocalizations.of(context)`.
///
/// Applications need to include `SkinsLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/skins_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: SkinsLocalizations.localizationsDelegates,
///   supportedLocales: SkinsLocalizations.supportedLocales,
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
/// be consistent with the languages listed in the SkinsLocalizations.supportedLocales
/// property.
abstract class SkinsLocalizations {
  SkinsLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static SkinsLocalizations of(BuildContext context) {
    return Localizations.of<SkinsLocalizations>(context, SkinsLocalizations)!;
  }

  static const LocalizationsDelegate<SkinsLocalizations> delegate =
      _SkinsLocalizationsDelegate();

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

  /// Placeholder in the search field of the online skin browser.
  ///
  /// In en, this message translates to:
  /// **'Search the skin collection'**
  String get skinBrowserSearchHint;

  /// Button that downloads the previewed skin and installs it.
  ///
  /// In en, this message translates to:
  /// **'Download and install'**
  String get skinBrowserInstall;

  /// Tooltip of the button that shows the previous skin in the online skin browser.
  ///
  /// In en, this message translates to:
  /// **'Previous skin'**
  String get skinBrowserPrevious;

  /// Tooltip of the button that shows the next skin in the online skin browser.
  ///
  /// In en, this message translates to:
  /// **'Next skin'**
  String get skinBrowserNext;

  /// Label shown on a skin in the online browser that is already installed.
  ///
  /// In en, this message translates to:
  /// **'Installed'**
  String get skinBrowserInstalled;

  /// Message shown when a search in the online skin browser finds nothing.
  ///
  /// In en, this message translates to:
  /// **'No skins found.'**
  String get skinBrowserNoResults;

  /// Tooltip of the button that picks the order of the skins in the online skin browser.
  ///
  /// In en, this message translates to:
  /// **'Sort'**
  String get skinBrowserSort;

  /// Button in the large preview of the online skin browser that downloads the skin and makes it the active skin.
  ///
  /// In en, this message translates to:
  /// **'Download and use'**
  String get skinBrowserUse;

  /// Label of the preview's button while a skin downloads.
  ///
  /// In en, this message translates to:
  /// **'Downloading...'**
  String get skinBrowserDownloading;

  /// Tooltip of the button that empties the search field of the online skin browser.
  ///
  /// In en, this message translates to:
  /// **'Clear search'**
  String get skinBrowserClear;

  /// Sort order of the online skin browser: the most downloaded skins first.
  ///
  /// In en, this message translates to:
  /// **'Most downloaded'**
  String get skinSortPopular;

  /// Sort order of the online skin browser: the most recently added skins first.
  ///
  /// In en, this message translates to:
  /// **'Newest'**
  String get skinSortNewest;

  /// Tooltip of the button that picks which kind of skin the online skin browser lists.
  ///
  /// In en, this message translates to:
  /// **'Filter'**
  String get skinBrowserFilter;

  /// Filter of the online skin browser: classic and modern skins.
  ///
  /// In en, this message translates to:
  /// **'All skins'**
  String get skinKindAll;

  /// Filter of the online skin browser: only classic skins.
  ///
  /// In en, this message translates to:
  /// **'Classic skins'**
  String get skinKindClassic;

  /// Filter of the online skin browser: only modern skins.
  ///
  /// In en, this message translates to:
  /// **'Modern skins'**
  String get skinKindModern;

  /// Filter of the online skin browser: only skins for the Audacious player.
  ///
  /// In en, this message translates to:
  /// **'Audacious skins'**
  String get skinKindAudacious;

  /// Credit and disclaimer of the online skin browser on a computer, which has two sources. It contains the texts of skinBrowserCreditLink and skinBrowserCreditGnomeLink, which are shown as links.
  ///
  /// In en, this message translates to:
  /// **'Skins are third-party content from archive.org and gnome-look.org, provided as is. We don\'t review or endorse them and aren\'t responsible for them. Use at your own risk.'**
  String get skinBrowserCreditDesktop;

  /// The part of the desktop credit line that is a link to the page of Audacious skins. It must appear in skinBrowserCreditDesktop exactly.
  ///
  /// In en, this message translates to:
  /// **'gnome-look.org'**
  String get skinBrowserCreditGnomeLink;

  /// The online skin browser cannot list skins because there is no internet connection.
  ///
  /// In en, this message translates to:
  /// **'Can\'t connect to the internet. Check your connection and try again.'**
  String get skinBrowserOffline;

  /// The online skin browser cannot list skins although there is an internet connection: the sites they come from do not answer.
  ///
  /// In en, this message translates to:
  /// **'The skin sources can\'t be reached right now. Try again later.'**
  String get skinBrowserUnreachable;

  /// Credit and disclaimer of the online skin browser when gnome-look.org is its only source. It contains the text of skinBrowserCreditGnomeLink, which is shown as a link.
  ///
  /// In en, this message translates to:
  /// **'Skins are third-party content from gnome-look.org, provided as is. We don\'t review or endorse them and aren\'t responsible for them. Use at your own risk.'**
  String get skinBrowserCreditGnome;

  /// Button that opens a bug report about a skin that does not work right.
  ///
  /// In en, this message translates to:
  /// **'Report broken skin'**
  String get skinReportBroken;

  /// Sort order of the online skin browser: skins in a shuffled order.
  ///
  /// In en, this message translates to:
  /// **'Random'**
  String get skinSortRandom;

  /// Tooltip of the button that retries a skin whose download failed. {error} is the technical reason.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t reach the skin library: {error}'**
  String skinBrowserError(String error);

  /// Button that retries loading the online skin library after a failure.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get skinBrowserRetry;

  /// Credit and disclaimer naming the source of the online skins and stating they are third-party content, provided as is, without responsibility. It contains the text of skinBrowserCreditLink, which is shown as a link.
  ///
  /// In en, this message translates to:
  /// **'Skins are third-party content from archive.org, provided as is. We don\'t review or endorse them and aren\'t responsible for them. Use at your own risk.'**
  String get skinBrowserCredit;

  /// The part of the credit line that is a link to the skin collection's page. It must appear in skinBrowserCredit exactly.
  ///
  /// In en, this message translates to:
  /// **'archive.org'**
  String get skinBrowserCreditLink;

  /// Explains the list of the skin's own windows in Skin Settings.
  ///
  /// In en, this message translates to:
  /// **'Panels this skin brings of its own, such as its color and opacity settings.'**
  String get skinWindowsHint;

  /// Shown instead of the skin's windows while another skin is on.
  ///
  /// In en, this message translates to:
  /// **'Put this skin on to open the panels it brings of its own.'**
  String get skinWindowsHintInactive;

  /// Tab of Skin Settings that lists the skin's own windows.
  ///
  /// In en, this message translates to:
  /// **'Windows'**
  String get modernSettingsWindows;

  /// Heading of the switches a skin's own windows carry, listed in Skin Settings.
  ///
  /// In en, this message translates to:
  /// **'Skin options'**
  String get modernSettingsSkinOptions;

  /// Tab of the skins preferences for the active modern skin's options and color themes.
  ///
  /// In en, this message translates to:
  /// **'Skin Settings'**
  String get modernSettings;

  /// Label that marks a skin as a modern (Wasabi 3 and 5, Wasabi) skin.
  ///
  /// In en, this message translates to:
  /// **'Modern skin'**
  String get modernSkin;

  /// Label that marks a skin as an original bitmap skin.
  ///
  /// In en, this message translates to:
  /// **'Classic skin'**
  String get classicSkin;

  /// Label that marks a skin as one made for Bamp and converted to classic bitmaps.
  ///
  /// In en, this message translates to:
  /// **'Bamp skin'**
  String get bampSkin;

  /// Label that marks a skin as one made for Audacious and converted to classic bitmaps.
  ///
  /// In en, this message translates to:
  /// **'Audacious skin'**
  String get audaciousSkin;

  /// Instructions for installing a skin archive.
  ///
  /// In en, this message translates to:
  /// **'You can also drag a skin file onto any Amped window, or open a .wsz or .wal file with Amped.'**
  String get skinInstallHint;

  /// Button that applies the chosen setting, such as a skin.
  ///
  /// In en, this message translates to:
  /// **'Apply'**
  String get applyAction;

  /// Line on the skins preferences page naming who made the active skin. {author} is the author's name.
  ///
  /// In en, this message translates to:
  /// **'By {author}'**
  String skinAuthor(String author);

  /// Line on the skins preferences page with the active skin's version. {version} is the version text the skin gives.
  ///
  /// In en, this message translates to:
  /// **'Version {version}'**
  String skinVersion(String version);

  /// Hint under the active skin on the skins preferences page, pointing to where skins are picked and found.
  ///
  /// In en, this message translates to:
  /// **'Pick another skin under Installed, or find new ones under Browser.'**
  String get skinsSummaryHint;

  /// Heading above the active skin summary on the skins preferences page.
  ///
  /// In en, this message translates to:
  /// **'Active skin'**
  String get skinsActiveSection;

  /// Message shown when no preview image exists for a skin.
  ///
  /// In en, this message translates to:
  /// **'No preview is available for this skin.'**
  String get skinNoPreview;

  /// Heading of the panel with the comments a skin's author wrote, below the skin preview.
  ///
  /// In en, this message translates to:
  /// **'Comments'**
  String get skinComments;

  /// Button under the installed skins that picks skin files to add.
  ///
  /// In en, this message translates to:
  /// **'Import skin…'**
  String get skinImport;

  /// Tooltip on a skin's preview picture; clicking it opens a larger one.
  ///
  /// In en, this message translates to:
  /// **'Show larger'**
  String get skinPreviewEnlarge;

  /// Tooltip of the button on an online skin that opens its large preview.
  ///
  /// In en, this message translates to:
  /// **'Preview'**
  String get skinBrowserPreview;

  /// Checkbox above the installed skins: every time another track starts to play, a different installed skin is put on.
  ///
  /// In en, this message translates to:
  /// **'Put on a random skin for each new track'**
  String get skinRandomOnTrack;

  /// Heading of the skin options group in the modern skin settings.
  ///
  /// In en, this message translates to:
  /// **'Options'**
  String get modernSettingsOptions;

  /// Heading of the color themes group in the modern skin settings.
  ///
  /// In en, this message translates to:
  /// **'Color Themes'**
  String get modernSettingsColorThemes;

  /// Message shown when a modern skin has no options.
  ///
  /// In en, this message translates to:
  /// **'This skin has no options.'**
  String get modernSettingsNoOptions;

  /// Name of the user-defined color theme.
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get colorThemeCustom;

  /// Button that copies the selected color theme under a new name. The trailing ellipsis marks that a name is asked.
  ///
  /// In en, this message translates to:
  /// **'Clone...'**
  String get colorThemeClone;

  /// Label of the field for naming a color theme.
  ///
  /// In en, this message translates to:
  /// **'Theme name'**
  String get colorThemeNewName;

  /// Message shown when a modern skin has no color themes.
  ///
  /// In en, this message translates to:
  /// **'This skin has no color themes.'**
  String get colorThemeNoThemes;

  /// Label of the red slider of a color theme.
  ///
  /// In en, this message translates to:
  /// **'Red'**
  String get colorThemeRed;

  /// Label of the green slider of a color theme.
  ///
  /// In en, this message translates to:
  /// **'Green'**
  String get colorThemeGreen;

  /// Label of the blue slider of a color theme.
  ///
  /// In en, this message translates to:
  /// **'Blue'**
  String get colorThemeBlue;

  /// Label of the grayscale setting of a color theme.
  ///
  /// In en, this message translates to:
  /// **'Grayscale'**
  String get colorThemeGray;

  /// Grayscale setting value: no grayscale conversion.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get colorThemeGrayNone;

  /// Grayscale setting value: gray is taken from the brightest color channel.
  ///
  /// In en, this message translates to:
  /// **'Brightest channel'**
  String get colorThemeGrayBrightest;

  /// Grayscale setting value: gray is the average of the color channels.
  ///
  /// In en, this message translates to:
  /// **'Average of channels'**
  String get colorThemeGrayAverage;

  /// Label of the setting that boosts the theme's color intensity.
  ///
  /// In en, this message translates to:
  /// **'Boost'**
  String get colorThemeBoost;

  /// Line under the Installed skins page title.
  ///
  /// In en, this message translates to:
  /// **'Pick the skin that is on, change its settings, or remove skins you no longer use.'**
  String get skinsInstalledHint;

  /// Line under the Browser skins page title.
  ///
  /// In en, this message translates to:
  /// **'Search the skin archive and install what you find.'**
  String get skinsOnlineHint;

  /// Heading of the picker of newly added skins, where no window title bar names it.
  ///
  /// In en, this message translates to:
  /// **'Skin pack'**
  String get skinBundleHeading;

  /// Badge with how many skins the added pack holds.
  ///
  /// In en, this message translates to:
  /// **'{count} skins'**
  String skinBundleCount(int count);

  /// Line over the newly added skins, on a computer.
  ///
  /// In en, this message translates to:
  /// **'Click a skin to use it.'**
  String get skinBundleHintClick;

  /// Line over the newly added skins, on a phone or tablet.
  ///
  /// In en, this message translates to:
  /// **'Tap a skin to use it.'**
  String get skinBundleHintTap;

  /// Button that closes the picker of newly added skins.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get skinBundleDone;
}

class _SkinsLocalizationsDelegate
    extends LocalizationsDelegate<SkinsLocalizations> {
  const _SkinsLocalizationsDelegate();

  @override
  Future<SkinsLocalizations> load(Locale locale) {
    return SynchronousFuture<SkinsLocalizations>(
      lookupSkinsLocalizations(locale),
    );
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en'].contains(locale.languageCode);

  @override
  bool shouldReload(_SkinsLocalizationsDelegate old) => false;
}

SkinsLocalizations lookupSkinsLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return SkinsLocalizationsEn();
  }

  throw FlutterError(
    'SkinsLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
