import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'audio_cd_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AudioCdLocalizations
/// returned by `AudioCdLocalizations.of(context)`.
///
/// Applications need to include `AudioCdLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/audio_cd_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AudioCdLocalizations.localizationsDelegates,
///   supportedLocales: AudioCdLocalizations.supportedLocales,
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
/// be consistent with the languages listed in the AudioCdLocalizations.supportedLocales
/// property.
abstract class AudioCdLocalizations {
  AudioCdLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AudioCdLocalizations of(BuildContext context) {
    return Localizations.of<AudioCdLocalizations>(
      context,
      AudioCdLocalizations,
    )!;
  }

  static const LocalizationsDelegate<AudioCdLocalizations> delegate =
      _AudioCdLocalizationsDelegate();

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

  /// What an audio CD is called when nothing says its title.
  ///
  /// In en, this message translates to:
  /// **'Audio CD'**
  String get discTitle;

  /// The title of a CD track nothing has named.
  ///
  /// In en, this message translates to:
  /// **'Track {number}'**
  String discTrack(int number);

  /// Shown in the library for a disc whose tracks are not there.
  ///
  /// In en, this message translates to:
  /// **'This disc has no audio tracks.'**
  String get discEmpty;

  /// A row under the discs in the library that opens the window to copy a disc to files.
  ///
  /// In en, this message translates to:
  /// **'Rip “{title}”…'**
  String ripRow(String title);

  /// The same row where there is room for little.
  ///
  /// In en, this message translates to:
  /// **'Rip…'**
  String get ripShort;

  /// Title of the window that copies an audio CD to MP3 files.
  ///
  /// In en, this message translates to:
  /// **'Rip audio CD'**
  String get ripTitle;

  /// Said in the rip window before anything is copied.
  ///
  /// In en, this message translates to:
  /// **'Ripping is for discs you own, for your own use. What you may copy is decided by the copyright law where you live.'**
  String get ripNotice;

  /// What the rip window makes of a disc. The quality is described by the quality strings.
  ///
  /// In en, this message translates to:
  /// **'Each track becomes an MP3 file ({quality}), tagged with the album, artist, track names and cover found for the disc. Change this in Preferences > Disc ripping.'**
  String ripFormat(String quality);

  /// Label of the folder the ripped tracks are put in.
  ///
  /// In en, this message translates to:
  /// **'Save to'**
  String get ripDestination;

  /// Shown where the destination folder is, before one is chosen.
  ///
  /// In en, this message translates to:
  /// **'No folder chosen'**
  String get ripNoFolder;

  /// Button that picks the folder to rip to.
  ///
  /// In en, this message translates to:
  /// **'Choose folder…'**
  String get ripChooseFolder;

  /// Button that starts copying the disc.
  ///
  /// In en, this message translates to:
  /// **'Rip'**
  String get ripStart;

  /// Button that stops the copying.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get ripStop;

  /// Button that closes the rip window.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get ripClose;

  /// Which track is being copied.
  ///
  /// In en, this message translates to:
  /// **'Track {number} of {total}'**
  String ripProgress(int number, int total);

  /// Said when the whole disc was copied.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 track} other{{count} tracks}} saved to {folder}.'**
  String ripDone(int count, String folder);

  /// Said when some tracks of the disc could not be read. The failed tracks are listed by number.
  ///
  /// In en, this message translates to:
  /// **'{ok} of {total} tracks saved to {folder}. These could not be read from the disc, which may be scratched or dirty: {failed}.'**
  String ripDoneWithErrors(int ok, int total, String folder, String failed);

  /// Said after the user stopped the copying.
  ///
  /// In en, this message translates to:
  /// **'Stopped. The tracks that were done are kept.'**
  String get ripStopped;

  /// Said when the folder to rip to can't be written to.
  ///
  /// In en, this message translates to:
  /// **'Amped could not write to that folder. Choose another one.'**
  String get ripFolderFailed;

  /// The Preferences page about copying audio CDs to files.
  ///
  /// In en, this message translates to:
  /// **'Disc ripping'**
  String get ripPrefsTitle;

  /// Explains the Disc ripping preferences page.
  ///
  /// In en, this message translates to:
  /// **'How audio CDs are copied to MP3 files.'**
  String get ripPrefsHint;

  /// Heading of the quality options on the Disc ripping page.
  ///
  /// In en, this message translates to:
  /// **'MP3 quality'**
  String get ripQualityGroup;

  /// Explains the quality options.
  ///
  /// In en, this message translates to:
  /// **'Better quality makes bigger files. All of these sound good on most music.'**
  String get ripQualityGroupHint;

  /// Label of the choice between a variable and a constant bitrate.
  ///
  /// In en, this message translates to:
  /// **'Bitrate'**
  String get ripModeLabel;

  /// Choice for a variable bitrate.
  ///
  /// In en, this message translates to:
  /// **'Variable'**
  String get ripModeVariable;

  /// Explains the variable bitrate choice.
  ///
  /// In en, this message translates to:
  /// **'Follows the music: smaller files at the same quality. Recommended.'**
  String get ripModeVariableHint;

  /// Choice for a constant bitrate.
  ///
  /// In en, this message translates to:
  /// **'Constant'**
  String get ripModeConstant;

  /// Explains the constant bitrate choice.
  ///
  /// In en, this message translates to:
  /// **'Every second takes the same space, which the oldest players need.'**
  String get ripModeConstantHint;

  /// Label of the choice of a constant bitrate.
  ///
  /// In en, this message translates to:
  /// **'Constant bitrate'**
  String get ripBitrateLabel;

  /// A constant bitrate.
  ///
  /// In en, this message translates to:
  /// **'{kbps} kbps'**
  String ripBitrate(int kbps);

  /// Explains the 128 kbps choice.
  ///
  /// In en, this message translates to:
  /// **'Smallest files.'**
  String get ripBitrate128Hint;

  /// Explains the 192 kbps choice.
  ///
  /// In en, this message translates to:
  /// **'A good balance for most music.'**
  String get ripBitrate192Hint;

  /// Explains the 320 kbps choice.
  ///
  /// In en, this message translates to:
  /// **'The highest quality MP3 makes, with the biggest files.'**
  String get ripBitrate320Hint;

  /// Label of the choice of a variable-bitrate quality.
  ///
  /// In en, this message translates to:
  /// **'Variable quality'**
  String get ripVbrQualityLabel;

  /// The best variable-bitrate quality.
  ///
  /// In en, this message translates to:
  /// **'Best (about 245 kbps)'**
  String get ripVbr0;

  /// A high variable-bitrate quality.
  ///
  /// In en, this message translates to:
  /// **'High (about 190 kbps)'**
  String get ripVbr2;

  /// A standard variable-bitrate quality.
  ///
  /// In en, this message translates to:
  /// **'Standard (about 165 kbps)'**
  String get ripVbr4;

  /// A variable-bitrate quality for small files.
  ///
  /// In en, this message translates to:
  /// **'Small (about 115 kbps)'**
  String get ripVbr6;

  /// Heading of the file options on the Disc ripping page.
  ///
  /// In en, this message translates to:
  /// **'Files'**
  String get ripFilesGroup;

  /// Whether ripped files carry the album cover.
  ///
  /// In en, this message translates to:
  /// **'Put the cover in each file'**
  String get ripEmbedCover;

  /// Explains the cover option.
  ///
  /// In en, this message translates to:
  /// **'When the cover is found online.'**
  String get ripEmbedCoverHint;

  /// Describes a constant bitrate in the rip window.
  ///
  /// In en, this message translates to:
  /// **'constant {kbps} kbps'**
  String ripQualityConstant(int kbps);

  /// Describes a variable bitrate in the rip window.
  ///
  /// In en, this message translates to:
  /// **'variable bitrate, {quality}'**
  String ripQualityVariable(String quality);
}

class _AudioCdLocalizationsDelegate
    extends LocalizationsDelegate<AudioCdLocalizations> {
  const _AudioCdLocalizationsDelegate();

  @override
  Future<AudioCdLocalizations> load(Locale locale) {
    return SynchronousFuture<AudioCdLocalizations>(
      lookupAudioCdLocalizations(locale),
    );
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AudioCdLocalizationsDelegate old) => false;
}

AudioCdLocalizations lookupAudioCdLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AudioCdLocalizationsEn();
  }

  throw FlutterError(
    'AudioCdLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
