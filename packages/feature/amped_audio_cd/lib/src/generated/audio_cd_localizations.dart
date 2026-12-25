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

  /// What the rip window makes of a disc. The format is one of the summary strings.
  ///
  /// In en, this message translates to:
  /// **'Each track becomes {format}, tagged with the album, artist, track names and cover found for the disc. Change this in Preferences > Disc ripping.'**
  String ripFormat(String format);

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
  /// **'How audio CDs are copied to files.'**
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

  /// Choice for a constant bitrate.
  ///
  /// In en, this message translates to:
  /// **'Constant'**
  String get ripModeConstant;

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

  /// Explains the variable bitrate mode.
  ///
  /// In en, this message translates to:
  /// **'Follows the music: smaller files at the same quality. Recommended.'**
  String get ripModeVariableHint;

  /// Explains the constant bitrate mode.
  ///
  /// In en, this message translates to:
  /// **'Every second takes the same space, which the oldest players need.'**
  String get ripModeConstantHint;

  /// Label of the slider that picks the variable-bitrate quality.
  ///
  /// In en, this message translates to:
  /// **'Quality'**
  String get ripQualityLabel;

  /// Label of the slider that picks a constant bitrate.
  ///
  /// In en, this message translates to:
  /// **'Constant bitrate'**
  String get ripConstantLabel;

  /// The value of the constant bitrate slider.
  ///
  /// In en, this message translates to:
  /// **'{kbps} kbps'**
  String ripBitrate(int kbps);

  /// Unit shown under a constant bitrate stop.
  ///
  /// In en, this message translates to:
  /// **'kbps'**
  String get ripKbps;

  /// A variable-bitrate quality stop.
  ///
  /// In en, this message translates to:
  /// **'Small'**
  String get ripVbrSmall;

  /// A variable-bitrate quality stop.
  ///
  /// In en, this message translates to:
  /// **'Standard'**
  String get ripVbrStandard;

  /// A variable-bitrate quality stop.
  ///
  /// In en, this message translates to:
  /// **'High'**
  String get ripVbrHigh;

  /// A variable-bitrate quality stop.
  ///
  /// In en, this message translates to:
  /// **'Best'**
  String get ripVbrBest;

  /// The typical bitrate of a variable-bitrate quality stop.
  ///
  /// In en, this message translates to:
  /// **'about 115 kbps'**
  String get ripVbrSmallDetail;

  /// The typical bitrate of a variable-bitrate quality stop.
  ///
  /// In en, this message translates to:
  /// **'about 165 kbps'**
  String get ripVbrStandardDetail;

  /// The typical bitrate of a variable-bitrate quality stop.
  ///
  /// In en, this message translates to:
  /// **'about 190 kbps'**
  String get ripVbrHighDetail;

  /// The typical bitrate of a variable-bitrate quality stop.
  ///
  /// In en, this message translates to:
  /// **'up to 320 kbps'**
  String get ripVbrBestDetail;

  /// Explains a variable-bitrate quality stop.
  ///
  /// In en, this message translates to:
  /// **'Smallest files; fine for casual listening.'**
  String get ripVbrSmallHint;

  /// Explains a variable-bitrate quality stop.
  ///
  /// In en, this message translates to:
  /// **'A good balance of size and sound.'**
  String get ripVbrStandardHint;

  /// Explains a variable-bitrate quality stop.
  ///
  /// In en, this message translates to:
  /// **'Hard to tell from the CD on most equipment.'**
  String get ripVbrHighHint;

  /// Explains a variable-bitrate quality stop.
  ///
  /// In en, this message translates to:
  /// **'The largest variable-bitrate files.'**
  String get ripVbrBestHint;

  /// Explains a constant bitrate stop.
  ///
  /// In en, this message translates to:
  /// **'Smallest files.'**
  String get ripBitrate128Hint;

  /// Explains a constant bitrate stop.
  ///
  /// In en, this message translates to:
  /// **'Small files, fine for casual listening.'**
  String get ripBitrate160Hint;

  /// Explains a constant bitrate stop.
  ///
  /// In en, this message translates to:
  /// **'A good balance for most music.'**
  String get ripBitrate192Hint;

  /// Explains a constant bitrate stop.
  ///
  /// In en, this message translates to:
  /// **'Close to transparent on most music.'**
  String get ripBitrate256Hint;

  /// Explains a constant bitrate stop.
  ///
  /// In en, this message translates to:
  /// **'The highest quality MP3 makes, with the biggest files.'**
  String get ripBitrate320Hint;

  /// Whether a finished rip is added to the Media Library.
  ///
  /// In en, this message translates to:
  /// **'Add the ripped files to the Media Library'**
  String get ripAddToLibrary;

  /// Explains the add to library option.
  ///
  /// In en, this message translates to:
  /// **'Adds them when the rip is done.'**
  String get ripAddToLibraryHint;

  /// Context menu of a disc: copy it to MP3 files.
  ///
  /// In en, this message translates to:
  /// **'Rip…'**
  String get discMenuRip;

  /// Context menu of a disc: look the disc up again online.
  ///
  /// In en, this message translates to:
  /// **'Fetch metadata'**
  String get discMenuFetch;

  /// Context menu of a disc: change its album, artist and track names.
  ///
  /// In en, this message translates to:
  /// **'Edit metadata…'**
  String get discMenuEdit;

  /// Context menu of a disc: forget what was typed and use what was found.
  ///
  /// In en, this message translates to:
  /// **'Discard my edits'**
  String get discMenuReset;

  /// Context menu of tracks of a disc: copy them to MP3 files.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Rip track…} other{Rip {count} tracks…}}'**
  String trackMenuRip(int count);

  /// Context menu of tracks of a disc: change their names.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Edit track…} other{Edit {count} tracks…}}'**
  String trackMenuEdit(int count);

  /// Title of the window that edits a disc's album, artist and tracks.
  ///
  /// In en, this message translates to:
  /// **'Edit metadata'**
  String get editDiscTitle;

  /// Explains the edit window.
  ///
  /// In en, this message translates to:
  /// **'What you type here is kept for this disc, and wins over what is found online.'**
  String get editHint;

  /// Label of the album field.
  ///
  /// In en, this message translates to:
  /// **'Album'**
  String get editAlbum;

  /// Label of the artist field.
  ///
  /// In en, this message translates to:
  /// **'Artist'**
  String get editArtist;

  /// Label of the year field.
  ///
  /// In en, this message translates to:
  /// **'Year'**
  String get editYear;

  /// Label of a track's title field.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get editTrackTitle;

  /// Label of a track's artist field.
  ///
  /// In en, this message translates to:
  /// **'Artist'**
  String get editTrackArtist;

  /// Heading of the list of tracks in the edit window.
  ///
  /// In en, this message translates to:
  /// **'Tracks'**
  String get editTracksHeading;

  /// Button that keeps the edits.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get editSave;

  /// Button that closes the edit window without keeping anything.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get editCancel;

  /// The button next to the search field that rips the disc.
  ///
  /// In en, this message translates to:
  /// **'Rip Disc'**
  String get ripButton;

  /// Tooltip of the arrow of the Rip Disc button, which opens the options of one rip.
  ///
  /// In en, this message translates to:
  /// **'Options for this rip'**
  String get ripButtonOptions;

  /// Explains the options of the Rip Disc button.
  ///
  /// In en, this message translates to:
  /// **'Only for this rip; Preferences > Disc ripping keeps your usual settings.'**
  String get ripOptionsNote;

  /// Heading of the file format choice on the Disc ripping page.
  ///
  /// In en, this message translates to:
  /// **'File format'**
  String get ripFormatGroup;

  /// Label of the choice between MP3, FLAC and WAV.
  ///
  /// In en, this message translates to:
  /// **'Format'**
  String get ripFormatLabel;

  /// Name of the MP3 format.
  ///
  /// In en, this message translates to:
  /// **'MP3'**
  String get ripFormatMp3;

  /// Name of the FLAC format.
  ///
  /// In en, this message translates to:
  /// **'FLAC'**
  String get ripFormatFlac;

  /// Name of the WAV format.
  ///
  /// In en, this message translates to:
  /// **'WAV'**
  String get ripFormatWav;

  /// Explains the MP3 format.
  ///
  /// In en, this message translates to:
  /// **'Small files that play everywhere. Choose the quality below.'**
  String get ripFormatMp3Hint;

  /// Explains the FLAC format.
  ///
  /// In en, this message translates to:
  /// **'Lossless: exactly what is on the disc, in about half the space of WAV.'**
  String get ripFormatFlacHint;

  /// Explains the WAV format.
  ///
  /// In en, this message translates to:
  /// **'Lossless and uncompressed: exactly what is on the disc, in the largest files.'**
  String get ripFormatWavHint;

  /// Part of the rip window's sentence: MP3 with its quality.
  ///
  /// In en, this message translates to:
  /// **'an MP3 file ({quality})'**
  String ripSummaryMp3(String quality);

  /// Part of the rip window's sentence.
  ///
  /// In en, this message translates to:
  /// **'a FLAC file (lossless)'**
  String get ripSummaryFlac;

  /// Part of the rip window's sentence.
  ///
  /// In en, this message translates to:
  /// **'a WAV file (uncompressed)'**
  String get ripSummaryWav;

  /// Shown on a track of a disc that is being ripped before its turn.
  ///
  /// In en, this message translates to:
  /// **'Waiting'**
  String get ripWaiting;

  /// Shown on the track being ripped.
  ///
  /// In en, this message translates to:
  /// **'Ripping and encoding {percent}%'**
  String ripWorkRipping(int percent);

  /// Shown on a track whose file is getting its tags.
  ///
  /// In en, this message translates to:
  /// **'Tagging'**
  String get ripWorkTagging;

  /// Shown on a track that was ripped.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get ripWorkDone;

  /// Shown on a track the disc could not give.
  ///
  /// In en, this message translates to:
  /// **'Could not read'**
  String get ripWorkFailed;

  /// Shown on a track that was not ripped because the rip was stopped.
  ///
  /// In en, this message translates to:
  /// **'Stopped'**
  String get ripWorkStopped;

  /// Shown beside the disc in the library while it is ripped.
  ///
  /// In en, this message translates to:
  /// **'Ripping {track}/{total}'**
  String ripWorkDisc(int track, int total);

  /// Shown beside a disc that was ripped.
  ///
  /// In en, this message translates to:
  /// **'Ripped'**
  String get ripWorkDiscDone;

  /// Shown beside a disc whose rip was stopped.
  ///
  /// In en, this message translates to:
  /// **'Stopped'**
  String get ripWorkDiscStopped;

  /// Title of the notification when a rip is done.
  ///
  /// In en, this message translates to:
  /// **'Finished ripping {album}'**
  String ripNoticeDoneTitle(String album);

  /// Body of the notification when a rip is done.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{1 track saved to {folder}.} other{{count} tracks saved to {folder}.}}'**
  String ripNoticeDoneBody(int count, String folder);

  /// Added to the notification when tracks were scratched.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{1 track could not be read.} other{{count} tracks could not be read.}}'**
  String ripNoticeFailedTracks(int count);

  /// Title of the notification when a rip is stopped.
  ///
  /// In en, this message translates to:
  /// **'Stopped ripping {album}'**
  String ripNoticeStoppedTitle(String album);

  /// Body of the notification when a rip is stopped.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Nothing was saved.} one{1 track was saved before it stopped.} other{{count} tracks were saved before it stopped.}}'**
  String ripNoticeStoppedBody(int count);

  /// Title of the notification when the folder can't be written.
  ///
  /// In en, this message translates to:
  /// **'Could not rip {album}'**
  String ripNoticeFolderTitle(String album);

  /// Body of the notification when the folder can't be written.
  ///
  /// In en, this message translates to:
  /// **'The folder could not be written to. Pick another one and try again.'**
  String get ripNoticeFolderBody;

  /// Disc ripping preference: the folder discs are ripped to.
  ///
  /// In en, this message translates to:
  /// **'Default folder'**
  String get ripDefaultFolder;

  /// Shown under Default folder when none is chosen.
  ///
  /// In en, this message translates to:
  /// **'Ask for each rip'**
  String get ripDefaultFolderAsk;

  /// Disc ripping preference: forgets the default folder.
  ///
  /// In en, this message translates to:
  /// **'Clear the default folder'**
  String get ripDefaultFolderClear;

  /// Disc ripping preference: the template naming ripped files.
  ///
  /// In en, this message translates to:
  /// **'Folder and file names'**
  String get ripTemplate;

  /// Explains the file name template.
  ///
  /// In en, this message translates to:
  /// **'Example: {example}\nUse {separator} for folders.'**
  String ripTemplateHint(String example, String separator);

  /// Under the file name field of the rip window.
  ///
  /// In en, this message translates to:
  /// **'Use {separator} for folders.'**
  String ripTemplateFolders(String separator);

  /// Meaning of a file name template token.
  ///
  /// In en, this message translates to:
  /// **'Album artist'**
  String get ripTokenArtist;

  /// Meaning of a file name template token.
  ///
  /// In en, this message translates to:
  /// **'Album title'**
  String get ripTokenAlbum;

  /// Meaning of a file name template token.
  ///
  /// In en, this message translates to:
  /// **'Release year'**
  String get ripTokenYear;

  /// Meaning of a file name template token.
  ///
  /// In en, this message translates to:
  /// **'Track number, two digits'**
  String get ripTokenTrack;

  /// Meaning of a file name template token.
  ///
  /// In en, this message translates to:
  /// **'Track title'**
  String get ripTokenTitle;

  /// Meaning of a file name template token.
  ///
  /// In en, this message translates to:
  /// **'The track\'s own artist, for compilations'**
  String get ripTokenTrackArtist;

  /// Meaning of a file name template token.
  ///
  /// In en, this message translates to:
  /// **'File extension: mp3, flac or wav'**
  String get ripTokenType;

  /// Meaning of a file name template token.
  ///
  /// In en, this message translates to:
  /// **'MP3 quality, such as V2 or 320 kbps'**
  String get ripTokenQuality;

  /// Button that fills in a file name pattern: the standard one, an artist folder holding album folders.
  ///
  /// In en, this message translates to:
  /// **'Default · Artist / Album (Year)'**
  String get ripPatternStandard;

  /// Button that fills in a file name pattern: one folder for each album.
  ///
  /// In en, this message translates to:
  /// **'Artist - Album'**
  String get ripPatternOneFolder;

  /// Button that fills in a file name pattern: for a disc by many artists.
  ///
  /// In en, this message translates to:
  /// **'Compilation'**
  String get ripPatternCompilation;

  /// Button that fills in a file name pattern: the files alone.
  ///
  /// In en, this message translates to:
  /// **'No folders'**
  String get ripPatternNoFolders;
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
