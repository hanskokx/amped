import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'visualization_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of VisualizationLocalizations
/// returned by `VisualizationLocalizations.of(context)`.
///
/// Applications need to include `VisualizationLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/visualization_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: VisualizationLocalizations.localizationsDelegates,
///   supportedLocales: VisualizationLocalizations.supportedLocales,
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
/// be consistent with the languages listed in the VisualizationLocalizations.supportedLocales
/// property.
abstract class VisualizationLocalizations {
  VisualizationLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static VisualizationLocalizations of(BuildContext context) {
    return Localizations.of<VisualizationLocalizations>(
      context,
      VisualizationLocalizations,
    )!;
  }

  static const LocalizationsDelegate<VisualizationLocalizations> delegate =
      _VisualizationLocalizationsDelegate();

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

  /// Menu entry that starts or stops the selected visualization plug-in.
  ///
  /// In en, this message translates to:
  /// **'Start/Stop plug-in'**
  String get startStopPlugin;

  /// Menu entry that chooses the visualization plug-in. The trailing ellipsis marks that a window opens.
  ///
  /// In en, this message translates to:
  /// **'Visualizers...'**
  String get selectPlugin;

  /// What a screen reader says for the check mark by the visualizer in use.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get visActive;

  /// Who made a visualizer.
  ///
  /// In en, this message translates to:
  /// **'By {author}'**
  String visPresetAuthor(String author);

  /// Button that makes an editable copy of a built-in visualizer.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get copyVisPreset;

  /// The name a copy of a visualizer is given.
  ///
  /// In en, this message translates to:
  /// **'{name} copy'**
  String visPresetCopyName(String name);

  /// Tooltip of the button, by a visualizer in the list, that opens it in the studio window.
  ///
  /// In en, this message translates to:
  /// **'Edit in the studio'**
  String get editVisPreset;

  /// Button that chooses visualizer preset files to add. The trailing ellipsis marks that a dialog opens.
  ///
  /// In en, this message translates to:
  /// **'Import preset...'**
  String get importVisPreset;

  /// Message shown when a plug-in has no configuration dialog.
  ///
  /// In en, this message translates to:
  /// **'This plug-in has no configuration.'**
  String get pluginNoConfiguration;

  /// Button that applies the chosen setting, such as a skin.
  ///
  /// In en, this message translates to:
  /// **'Apply'**
  String get applyAction;

  /// Line under the Visualizers page title.
  ///
  /// In en, this message translates to:
  /// **'Pick the visualizer that plays, tune its settings, or make your own in the studio.'**
  String get visualizersHint;

  /// Heading and Preferences page of the visualizer presets.
  ///
  /// In en, this message translates to:
  /// **'Visualizers'**
  String get visualizers;

  /// Button that opens the visualizer studio window.
  ///
  /// In en, this message translates to:
  /// **'Launch Visualization Studio'**
  String get launchVisStudio;

  /// Check box in a visualization's options, and item in the phone visualizer's menu, that shows the playing song's title over the picture.
  ///
  /// In en, this message translates to:
  /// **'Show song title'**
  String get visShowSongTitle;

  /// Button that gives one of the user's own visualizer presets another name, and the title of the box asking for it.
  ///
  /// In en, this message translates to:
  /// **'Rename…'**
  String get renameVisPreset;
}

class _VisualizationLocalizationsDelegate
    extends LocalizationsDelegate<VisualizationLocalizations> {
  const _VisualizationLocalizationsDelegate();

  @override
  Future<VisualizationLocalizations> load(Locale locale) {
    return SynchronousFuture<VisualizationLocalizations>(
      lookupVisualizationLocalizations(locale),
    );
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en'].contains(locale.languageCode);

  @override
  bool shouldReload(_VisualizationLocalizationsDelegate old) => false;
}

VisualizationLocalizations lookupVisualizationLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return VisualizationLocalizationsEn();
  }

  throw FlutterError(
    'VisualizationLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
