import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'file_info_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of FileInfoLocalizations
/// returned by `FileInfoLocalizations.of(context)`.
///
/// Applications need to include `FileInfoLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/file_info_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: FileInfoLocalizations.localizationsDelegates,
///   supportedLocales: FileInfoLocalizations.supportedLocales,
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
/// be consistent with the languages listed in the FileInfoLocalizations.supportedLocales
/// property.
abstract class FileInfoLocalizations {
  FileInfoLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static FileInfoLocalizations of(BuildContext context) {
    return Localizations.of<FileInfoLocalizations>(
      context,
      FileInfoLocalizations,
    )!;
  }

  static const LocalizationsDelegate<FileInfoLocalizations> delegate =
      _FileInfoLocalizationsDelegate();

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

  /// Button in the tag lookup dialog that repeats a failed lookup.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get tagLookupRetry;

  /// Privacy notice in the tag lookup dialog. It lists exactly what is sent to AcoustID and MusicBrainz.
  ///
  /// In en, this message translates to:
  /// **'Looking up a song sends its fingerprint and length to AcoustID and the matching recording\'s ID to MusicBrainz. Nothing else about you or your files is sent.'**
  String get tagLookupPrivacy;

  /// Group heading in the file info dialog for tags.
  ///
  /// In en, this message translates to:
  /// **'Metadata'**
  String get metadataGroup;

  /// Group heading in the file info dialog for technical format details.
  ///
  /// In en, this message translates to:
  /// **'Format Info'**
  String get formatInfoGroup;

  /// Group heading in the file info dialog for ReplayGain loudness values.
  ///
  /// In en, this message translates to:
  /// **'Replay Gain'**
  String get replayGainGroup;

  /// Tooltip of the button that opens the list of standard genres.
  ///
  /// In en, this message translates to:
  /// **'Genres'**
  String get genreListTooltip;

  /// Name of the MP3 container shown in the file info format details.
  ///
  /// In en, this message translates to:
  /// **'MPEG audio'**
  String get formatMp3;

  /// Name of the FLAC format shown in the file info format details.
  ///
  /// In en, this message translates to:
  /// **'FLAC'**
  String get formatFlac;

  /// Name of the Ogg Vorbis format shown in the file info format details.
  ///
  /// In en, this message translates to:
  /// **'Ogg Vorbis'**
  String get formatOggVorbis;

  /// Name of the Ogg Opus format shown in the file info format details.
  ///
  /// In en, this message translates to:
  /// **'Ogg Opus'**
  String get formatOggOpus;

  /// Name of the Ogg Speex format shown in the file info format details.
  ///
  /// In en, this message translates to:
  /// **'Ogg Speex'**
  String get formatOggSpeex;

  /// Name of the Ogg FLAC format shown in the file info format details.
  ///
  /// In en, this message translates to:
  /// **'Ogg FLAC'**
  String get formatOggFlac;

  /// Name shown in the file info format details for Monkey's Audio, Musepack, WavPack, TTA and TAK files, whose tags are APEv2.
  ///
  /// In en, this message translates to:
  /// **'APE-tagged audio'**
  String get formatApeTagged;

  /// Name of the WAV format shown in the file info format details.
  ///
  /// In en, this message translates to:
  /// **'WAV'**
  String get formatWav;

  /// Name of the MPEG-4 format (M4A, M4B, MP4) shown in the file info format details.
  ///
  /// In en, this message translates to:
  /// **'MPEG-4'**
  String get formatMp4;

  /// Shown in the file info format details when the file's format is not recognized.
  ///
  /// In en, this message translates to:
  /// **'Unknown format'**
  String get formatUnknown;

  /// Format details line listing the tag formats in the file. {tags} is a comma-separated list such as ID3v2.
  ///
  /// In en, this message translates to:
  /// **'Tags: {tags}'**
  String formatInfoTags(String tags);

  /// Format details line shown when the file has no tags.
  ///
  /// In en, this message translates to:
  /// **'Tags: none'**
  String get formatInfoNoTags;

  /// Format details line with the file size. {bytes} is the size in bytes.
  ///
  /// In en, this message translates to:
  /// **'Size: {bytes} bytes'**
  String formatInfoSize(int bytes);

  /// Format details line with the track length. {seconds} is the length in seconds.
  ///
  /// In en, this message translates to:
  /// **'Length: {seconds} seconds'**
  String formatInfoLength(int seconds);

  /// Format details line with the bitrate. {kbps} is kilobits per second.
  ///
  /// In en, this message translates to:
  /// **'Bitrate: {kbps} kbps'**
  String formatInfoBitrate(int kbps);

  /// Format details line with the sample rate. {hz} is hertz.
  ///
  /// In en, this message translates to:
  /// **'Sample rate: {hz} Hz'**
  String formatInfoSampleRate(int hz);

  /// Format details value for a one-channel file.
  ///
  /// In en, this message translates to:
  /// **'Mono'**
  String get channelsMono;

  /// Format details value for a two-channel file.
  ///
  /// In en, this message translates to:
  /// **'Stereo'**
  String get channelsStereo;

  /// Format details value for a file with another number of channels. {count} is the channel count.
  ///
  /// In en, this message translates to:
  /// **'{count} channels'**
  String channelsCount(int count);

  /// Format details line with the track's ReplayGain value. {gain} is the formatted gain, such as -6.2 dB.
  ///
  /// In en, this message translates to:
  /// **'Track gain: {gain}'**
  String replayGainTrack(String gain);

  /// Format details line with the album's ReplayGain value. {gain} is the formatted gain, such as -6.2 dB.
  ///
  /// In en, this message translates to:
  /// **'Album gain: {gain}'**
  String replayGainAlbum(String gain);

  /// Error shown when a file's tags can't be read. {error} is the technical reason.
  ///
  /// In en, this message translates to:
  /// **'Can\'t read this file\'s tags: {error}'**
  String fileInfoReadError(String error);

  /// Error shown when tags can't be saved to a file. {error} is the technical reason.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t save the tags: {error}'**
  String fileInfoWriteError(String error);

  /// Message shown in the advanced tab when the file has no tags to list.
  ///
  /// In en, this message translates to:
  /// **'This file has no tags.'**
  String get fileInfoNoRawTags;

  /// Checkbox that writes an ID3v1 tag into the file when saving.
  ///
  /// In en, this message translates to:
  /// **'Include ID3v1 tag in file'**
  String get includeId3v1;

  /// Checkbox that writes an ID3v2 tag into the file when saving.
  ///
  /// In en, this message translates to:
  /// **'Include ID3v2 tag in file'**
  String get includeId3v2;

  /// Button that copies the current fields into the ID3v1 tag.
  ///
  /// In en, this message translates to:
  /// **'Copy to ID3v1'**
  String get copyToId3v1;

  /// Button that copies the current fields into the ID3v2 tag.
  ///
  /// In en, this message translates to:
  /// **'Copy to ID3v2'**
  String get copyToId3v2;

  /// Group heading of the artwork editor in the file info dialog.
  ///
  /// In en, this message translates to:
  /// **'Artwork editor'**
  String get artworkEditorGroup;

  /// Label of the selector that chooses what kind of picture an artwork is.
  ///
  /// In en, this message translates to:
  /// **'Artwork type:'**
  String get artworkTypeLabel;

  /// Button that downloads artwork for the file.
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get downloadArtwork;

  /// Notice shown when the file format can't hold artwork, so the cover is stored in Amped's own database instead.
  ///
  /// In en, this message translates to:
  /// **'This file can\'t hold artwork, so the cover was kept in Amped\'s database.'**
  String get artworkStoredInDatabase;

  /// Message shown when an artwork search finds nothing.
  ///
  /// In en, this message translates to:
  /// **'No artwork found. Check the Artist and Album fields.'**
  String get artworkNotFound;

  /// Button that replaces the current artwork. The trailing ellipsis marks that a dialog opens.
  ///
  /// In en, this message translates to:
  /// **'Change...'**
  String get changeArtwork;

  /// Button that removes the artwork.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get deleteArtwork;

  /// Placeholder shown where artwork would be when there is none.
  ///
  /// In en, this message translates to:
  /// **'(no image)'**
  String get noImage;

  /// Details line under an artwork. {type} is the artwork type, {width} and {height} are pixel sizes, {origin} says where it is stored and {format} is the image format.
  ///
  /// In en, this message translates to:
  /// **'{type}: {width}x{height}, origin: {origin}, type: {format}'**
  String artworkDetails(
    String type,
    String width,
    String height,
    String origin,
    String format,
  );

  /// Artwork origin value meaning the picture is embedded in the file.
  ///
  /// In en, this message translates to:
  /// **'embedded'**
  String get artworkOriginEmbedded;

  /// Shown in artwork details when the image format is unknown.
  ///
  /// In en, this message translates to:
  /// **'unknown'**
  String get unknownMime;

  /// Error shown when the chosen file isn't an image Amped can embed.
  ///
  /// In en, this message translates to:
  /// **'That file isn\'t an image amped can embed.'**
  String get artworkNotAnImage;

  /// Error shown when the file's format can't store pictures.
  ///
  /// In en, this message translates to:
  /// **'Pictures can\'t be stored in this file.'**
  String get artworkNotEditable;

  /// Error shown when a file's pictures can't be read. {error} is the technical reason.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t read the pictures: {error}'**
  String fileInfoPicturesReadError(String error);

  /// Artwork type choice: other. Matches the ID3v2 picture types.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get artworkTypeOther;

  /// Artwork type choice: file icon, a 32x32 PNG. Matches the ID3v2 picture types.
  ///
  /// In en, this message translates to:
  /// **'File icon (32x32 PNG)'**
  String get artworkTypeFileIcon;

  /// Artwork type choice: other file icon. Matches the ID3v2 picture types.
  ///
  /// In en, this message translates to:
  /// **'Other file icon'**
  String get artworkTypeOtherFileIcon;

  /// Artwork type choice: front cover. Matches the ID3v2 picture types.
  ///
  /// In en, this message translates to:
  /// **'Front cover'**
  String get artworkTypeFrontCover;

  /// Artwork type choice: back cover. Matches the ID3v2 picture types.
  ///
  /// In en, this message translates to:
  /// **'Back cover'**
  String get artworkTypeBackCover;

  /// Artwork type choice: leaflet page. Matches the ID3v2 picture types.
  ///
  /// In en, this message translates to:
  /// **'Leaflet page'**
  String get artworkTypeLeaflet;

  /// Artwork type choice: media label side. Matches the ID3v2 picture types.
  ///
  /// In en, this message translates to:
  /// **'Media (label side)'**
  String get artworkTypeMedia;

  /// Artwork type choice: lead artist. Matches the ID3v2 picture types.
  ///
  /// In en, this message translates to:
  /// **'Lead artist'**
  String get artworkTypeLeadArtist;

  /// Artwork type choice: artist. Matches the ID3v2 picture types.
  ///
  /// In en, this message translates to:
  /// **'Artist'**
  String get artworkTypeArtist;

  /// Artwork type choice: conductor. Matches the ID3v2 picture types.
  ///
  /// In en, this message translates to:
  /// **'Conductor'**
  String get artworkTypeConductor;

  /// Artwork type choice: band. Matches the ID3v2 picture types.
  ///
  /// In en, this message translates to:
  /// **'Band'**
  String get artworkTypeBand;

  /// Artwork type choice: composer. Matches the ID3v2 picture types.
  ///
  /// In en, this message translates to:
  /// **'Composer'**
  String get artworkTypeComposer;

  /// Artwork type choice: lyricist. Matches the ID3v2 picture types.
  ///
  /// In en, this message translates to:
  /// **'Lyricist'**
  String get artworkTypeLyricist;

  /// Artwork type choice: recording location. Matches the ID3v2 picture types.
  ///
  /// In en, this message translates to:
  /// **'Recording location'**
  String get artworkTypeRecordingLocation;

  /// Artwork type choice: taken during recording. Matches the ID3v2 picture types.
  ///
  /// In en, this message translates to:
  /// **'During recording'**
  String get artworkTypeDuringRecording;

  /// Artwork type choice: taken during performance. Matches the ID3v2 picture types.
  ///
  /// In en, this message translates to:
  /// **'During performance'**
  String get artworkTypeDuringPerformance;

  /// Artwork type choice: video screen capture. Matches the ID3v2 picture types.
  ///
  /// In en, this message translates to:
  /// **'Video screen capture'**
  String get artworkTypeVideoCapture;

  /// Artwork type choice: a bright colored fish (an ID3 standard picture type). Matches the ID3v2 picture types.
  ///
  /// In en, this message translates to:
  /// **'A bright colored fish'**
  String get artworkTypeBrightFish;

  /// Artwork type choice: illustration. Matches the ID3v2 picture types.
  ///
  /// In en, this message translates to:
  /// **'Illustration'**
  String get artworkTypeIllustration;

  /// Artwork type choice: band logo. Matches the ID3v2 picture types.
  ///
  /// In en, this message translates to:
  /// **'Band logo'**
  String get artworkTypeBandLogo;

  /// Artwork type choice: publisher logo. Matches the ID3v2 picture types.
  ///
  /// In en, this message translates to:
  /// **'Publisher logo'**
  String get artworkTypePublisherLogo;

  /// Tooltip on a field that the file's format can't store.
  ///
  /// In en, this message translates to:
  /// **'This field can\'t be stored in this file type.'**
  String get fileInfoNotEditable;

  /// Column heading for the tag name in the advanced tag list.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get tagNameColumn;

  /// Column heading for the tag value in the advanced tag list.
  ///
  /// In en, this message translates to:
  /// **'Value'**
  String get tagValueColumn;

  /// Button that starts a tag lookup. The trailing ellipsis marks that a dialog opens.
  ///
  /// In en, this message translates to:
  /// **'Look up tags...'**
  String get lookUpTagsEllipsis;

  /// Tooltip of the tag lookup button, explaining what it does.
  ///
  /// In en, this message translates to:
  /// **'Identify this song by its sound (AcoustID) and fetch its tags from MusicBrainz.'**
  String get lookUpTagsTooltip;

  /// Title of the tag lookup dialog.
  ///
  /// In en, this message translates to:
  /// **'Look Up Tags'**
  String get tagLookupTitle;

  /// Progress message while the song is fingerprinted and searched.
  ///
  /// In en, this message translates to:
  /// **'Fingerprinting the song and searching MusicBrainz...'**
  String get tagLookupSearching;

  /// Message shown when AcoustID doesn't recognize the recording.
  ///
  /// In en, this message translates to:
  /// **'AcoustID doesn\'t know this recording, so there are no tags to suggest.'**
  String get tagLookupNoMatch;

  /// Message shown when this build has no AcoustID API key, so lookup can't work.
  ///
  /// In en, this message translates to:
  /// **'Tag lookup isn\'t available in this build of Amped: it has no AcoustID API key.'**
  String get tagLookupMissingKey;

  /// Message shown when AcoustID rejects this build's API key.
  ///
  /// In en, this message translates to:
  /// **'AcoustID didn\'t accept this build\'s API key, so tags can\'t be looked up.'**
  String get tagLookupInvalidKey;

  /// Message shown when the file couldn't be fingerprinted. {error} is the technical reason.
  ///
  /// In en, this message translates to:
  /// **'This file couldn\'t be fingerprinted: {error}'**
  String tagLookupFingerprintFailed(String error);

  /// Message shown when the lookup service is rate-limited or overloaded.
  ///
  /// In en, this message translates to:
  /// **'The lookup service is busy right now. Wait a moment, then try again.'**
  String get tagLookupBusy;

  /// Message shown when the lookup service can't be reached over the network.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t reach the lookup service. Check your internet connection, then try again.'**
  String get tagLookupUnreachable;

  /// Instruction above the list of candidate releases in the tag lookup dialog.
  ///
  /// In en, this message translates to:
  /// **'Pick the release this file is from. Its tags go into the fields; nothing is saved until you press OK.'**
  String get tagLookupPickHint;

  /// Button that fills the editor fields with the chosen candidate's tags.
  ///
  /// In en, this message translates to:
  /// **'Use these tags'**
  String get tagLookupUse;

  /// Small label under the match percentage of a candidate, as in '87% match'. The number is shown separately.
  ///
  /// In en, this message translates to:
  /// **'match'**
  String get tagLookupMatchLabel;

  /// Candidate detail line with the album name. {album} is the album title.
  ///
  /// In en, this message translates to:
  /// **'Album: {album}'**
  String tagLookupAlbum(String album);

  /// Candidate detail line with a full release date. {date} is a date.
  ///
  /// In en, this message translates to:
  /// **'Released {date}'**
  String tagLookupReleasedOn(DateTime date);

  /// Candidate detail line with a release month. {date} is a month and year.
  ///
  /// In en, this message translates to:
  /// **'Released {date}'**
  String tagLookupReleasedMonth(DateTime date);

  /// Candidate detail line with only a release year. {year} is the year.
  ///
  /// In en, this message translates to:
  /// **'Released {year}'**
  String tagLookupReleasedYear(String year);

  /// Candidate detail line with track position and count. {track} is the track number, {total} the number of tracks.
  ///
  /// In en, this message translates to:
  /// **'Track {track} of {total}'**
  String tagLookupTrackOf(String track, String total);

  /// Candidate detail line with only the track number. {track} is the track number.
  ///
  /// In en, this message translates to:
  /// **'Track {track}'**
  String tagLookupTrack(String track);

  /// Candidate detail line with the disc number. {disc} is the disc number.
  ///
  /// In en, this message translates to:
  /// **'Disc {disc}'**
  String tagLookupDisc(String disc);

  /// Message shown after a candidate's tags were filled into the editor.
  ///
  /// In en, this message translates to:
  /// **'Filled in from MusicBrainz. Press OK to save them.'**
  String get tagLookupApplied;

  /// Tab of the file info dialog with raw tag details.
  ///
  /// In en, this message translates to:
  /// **'Advanced'**
  String get advancedTab;

  /// Tab of the file info dialog for cover art.
  ///
  /// In en, this message translates to:
  /// **'Artwork'**
  String get artworkTab;

  /// Tab of the file info dialog with the common tags.
  ///
  /// In en, this message translates to:
  /// **'Basic Info'**
  String get basicInfo;

  /// Tab of the file info dialog for the ID3v1 tag. ID3v1 is a format name.
  ///
  /// In en, this message translates to:
  /// **'ID3v1'**
  String get id3v1Tab;

  /// Tab of the file info dialog for the ID3v2 tag. ID3v2 is a format name.
  ///
  /// In en, this message translates to:
  /// **'ID3v2'**
  String get id3v2Tab;

  /// Button that opens a chooser to pick an image. The trailing ellipsis marks that a dialog opens.
  ///
  /// In en, this message translates to:
  /// **'Choose...'**
  String get uploadArtwork;

  /// Audiobook field: who wrote the book.
  ///
  /// In en, this message translates to:
  /// **'Author'**
  String get authorLabel;

  /// Audiobook field: who reads the book.
  ///
  /// In en, this message translates to:
  /// **'Narrator'**
  String get narratorLabel;

  /// Audiobook field and tab: the book's name.
  ///
  /// In en, this message translates to:
  /// **'Book'**
  String get bookLabel;

  /// Audiobook field: the series the book is in.
  ///
  /// In en, this message translates to:
  /// **'Series'**
  String get seriesLabel;

  /// Audiobook field: the file's number in a book of several files.
  ///
  /// In en, this message translates to:
  /// **'Part'**
  String get partLabel;

  /// Audiobook group heading: what the book is about.
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get descriptionLabel;

  /// Tab of the file info dialog listing an audiobook's chapters.
  ///
  /// In en, this message translates to:
  /// **'Chapters ({count})'**
  String chaptersTab(int count);

  /// Tab of the file info dialog with a video's details.
  ///
  /// In en, this message translates to:
  /// **'Video'**
  String get videoTab;

  /// Video field: the series an episode is in.
  ///
  /// In en, this message translates to:
  /// **'Show'**
  String get showLabel;

  /// Video field: the season number.
  ///
  /// In en, this message translates to:
  /// **'Season'**
  String get seasonLabel;

  /// Video field: the episode number.
  ///
  /// In en, this message translates to:
  /// **'Episode'**
  String get episodeLabel;

  /// Video field: when an episode was first shown.
  ///
  /// In en, this message translates to:
  /// **'Air date'**
  String get airDateLabel;

  /// Video field: the movie's slogan.
  ///
  /// In en, this message translates to:
  /// **'Tagline'**
  String get taglineLabel;

  /// Video field: who directed it.
  ///
  /// In en, this message translates to:
  /// **'Director'**
  String get directorLabel;

  /// Video field: who wrote it.
  ///
  /// In en, this message translates to:
  /// **'Writers'**
  String get writersLabel;

  /// Video field: the actors.
  ///
  /// In en, this message translates to:
  /// **'Cast'**
  String get castLabel;

  /// Video field: the studio.
  ///
  /// In en, this message translates to:
  /// **'Studio'**
  String get studioLabel;

  /// Video field: the score out of ten.
  ///
  /// In en, this message translates to:
  /// **'Rating'**
  String get ratingLabel;

  /// Video field: the age rating, such as PG-13.
  ///
  /// In en, this message translates to:
  /// **'Rated'**
  String get certificateLabel;

  /// Video field: the picture's size in pixels, such as 1920x1080.
  ///
  /// In en, this message translates to:
  /// **'Resolution'**
  String get resolutionLabel;

  /// Video group heading: what happens.
  ///
  /// In en, this message translates to:
  /// **'Plot'**
  String get plotLabel;

  /// A chapter that has no name of its own.
  ///
  /// In en, this message translates to:
  /// **'Chapter {number}'**
  String chapterNumber(int number);
}

class _FileInfoLocalizationsDelegate
    extends LocalizationsDelegate<FileInfoLocalizations> {
  const _FileInfoLocalizationsDelegate();

  @override
  Future<FileInfoLocalizations> load(Locale locale) {
    return SynchronousFuture<FileInfoLocalizations>(
      lookupFileInfoLocalizations(locale),
    );
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en'].contains(locale.languageCode);

  @override
  bool shouldReload(_FileInfoLocalizationsDelegate old) => false;
}

FileInfoLocalizations lookupFileInfoLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return FileInfoLocalizationsEn();
  }

  throw FlutterError(
    'FileInfoLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
