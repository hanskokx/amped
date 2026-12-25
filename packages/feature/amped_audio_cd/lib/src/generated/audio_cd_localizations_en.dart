// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'audio_cd_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AudioCdLocalizationsEn extends AudioCdLocalizations {
  AudioCdLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get discTitle => 'Audio CD';

  @override
  String discTrack(int number) {
    return 'Track $number';
  }

  @override
  String get discEmpty => 'This disc has no audio tracks.';

  @override
  String ripRow(String title) {
    return 'Rip “$title”…';
  }

  @override
  String get ripShort => 'Rip…';

  @override
  String get ripTitle => 'Rip audio CD';

  @override
  String get ripNotice =>
      'Ripping is for discs you own, for your own use. What you may copy is decided by the copyright law where you live.';

  @override
  String ripFormat(String format) {
    return 'Each track becomes $format, tagged with the album, artist, track names and cover found for the disc. Change this in Preferences > Disc ripping.';
  }

  @override
  String get ripDestination => 'Save to';

  @override
  String get ripNoFolder => 'No folder chosen';

  @override
  String get ripChooseFolder => 'Choose folder…';

  @override
  String get ripStart => 'Rip';

  @override
  String get ripStop => 'Stop';

  @override
  String get ripClose => 'Close';

  @override
  String ripProgress(int number, int total) {
    return 'Track $number of $total';
  }

  @override
  String ripDone(int count, String folder) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tracks',
      one: '1 track',
    );
    return '$_temp0 saved to $folder.';
  }

  @override
  String ripDoneWithErrors(int ok, int total, String folder, String failed) {
    return '$ok of $total tracks saved to $folder. These could not be read from the disc, which may be scratched or dirty: $failed.';
  }

  @override
  String get ripStopped => 'Stopped. The tracks that were done are kept.';

  @override
  String get ripFolderFailed =>
      'Amped could not write to that folder. Choose another one.';

  @override
  String get ripPrefsTitle => 'Disc ripping';

  @override
  String get ripPrefsHint => 'How audio CDs are copied to files.';

  @override
  String get ripQualityGroup => 'MP3 quality';

  @override
  String get ripQualityGroupHint =>
      'Better quality makes bigger files. All of these sound good on most music.';

  @override
  String get ripModeLabel => 'Bitrate';

  @override
  String get ripModeVariable => 'Variable';

  @override
  String get ripModeConstant => 'Constant';

  @override
  String get ripFilesGroup => 'Files';

  @override
  String get ripEmbedCover => 'Put the cover in each file';

  @override
  String get ripEmbedCoverHint => 'When the cover is found online.';

  @override
  String ripQualityConstant(int kbps) {
    return 'constant $kbps kbps';
  }

  @override
  String ripQualityVariable(String quality) {
    return 'variable bitrate, $quality';
  }

  @override
  String get ripModeVariableHint =>
      'Follows the music: smaller files at the same quality. Recommended.';

  @override
  String get ripModeConstantHint =>
      'Every second takes the same space, which the oldest players need.';

  @override
  String get ripQualityLabel => 'Quality';

  @override
  String get ripConstantLabel => 'Constant bitrate';

  @override
  String ripBitrate(int kbps) {
    return '$kbps kbps';
  }

  @override
  String get ripKbps => 'kbps';

  @override
  String get ripVbrSmall => 'Small';

  @override
  String get ripVbrStandard => 'Standard';

  @override
  String get ripVbrHigh => 'High';

  @override
  String get ripVbrBest => 'Best';

  @override
  String get ripVbrSmallDetail => 'about 115 kbps';

  @override
  String get ripVbrStandardDetail => 'about 165 kbps';

  @override
  String get ripVbrHighDetail => 'about 190 kbps';

  @override
  String get ripVbrBestDetail => 'up to 320 kbps';

  @override
  String get ripVbrSmallHint => 'Smallest files; fine for casual listening.';

  @override
  String get ripVbrStandardHint => 'A good balance of size and sound.';

  @override
  String get ripVbrHighHint => 'Hard to tell from the CD on most equipment.';

  @override
  String get ripVbrBestHint => 'The largest variable-bitrate files.';

  @override
  String get ripBitrate128Hint => 'Smallest files.';

  @override
  String get ripBitrate160Hint => 'Small files, fine for casual listening.';

  @override
  String get ripBitrate192Hint => 'A good balance for most music.';

  @override
  String get ripBitrate256Hint => 'Close to transparent on most music.';

  @override
  String get ripBitrate320Hint =>
      'The highest quality MP3 makes, with the biggest files.';

  @override
  String get ripAddToLibrary => 'Add the ripped files to the Media Library';

  @override
  String get ripAddToLibraryHint => 'Adds them when the rip is done.';

  @override
  String get discMenuRip => 'Rip…';

  @override
  String get discMenuFetch => 'Fetch metadata';

  @override
  String get discMenuEdit => 'Edit metadata…';

  @override
  String get discMenuReset => 'Discard my edits';

  @override
  String trackMenuRip(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Rip $count tracks…',
      one: 'Rip track…',
    );
    return '$_temp0';
  }

  @override
  String trackMenuEdit(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Edit $count tracks…',
      one: 'Edit track…',
    );
    return '$_temp0';
  }

  @override
  String get editDiscTitle => 'Edit metadata';

  @override
  String get editHint =>
      'What you type here is kept for this disc, and wins over what is found online.';

  @override
  String get editAlbum => 'Album';

  @override
  String get editArtist => 'Artist';

  @override
  String get editYear => 'Year';

  @override
  String get editTrackTitle => 'Title';

  @override
  String get editTrackArtist => 'Artist';

  @override
  String get editTracksHeading => 'Tracks';

  @override
  String get editSave => 'Save';

  @override
  String get editCancel => 'Cancel';

  @override
  String get ripButton => 'Rip Disc';

  @override
  String get ripButtonOptions => 'Options for this rip';

  @override
  String get ripOptionsNote =>
      'Only for this rip; Preferences > Disc ripping keeps your usual settings.';

  @override
  String get ripFormatGroup => 'File format';

  @override
  String get ripFormatLabel => 'Format';

  @override
  String get ripFormatMp3 => 'MP3';

  @override
  String get ripFormatFlac => 'FLAC';

  @override
  String get ripFormatWav => 'WAV';

  @override
  String get ripFormatMp3Hint =>
      'Small files that play everywhere. Choose the quality below.';

  @override
  String get ripFormatFlacHint =>
      'Lossless: exactly what is on the disc, in about half the space of WAV.';

  @override
  String get ripFormatWavHint =>
      'Lossless and uncompressed: exactly what is on the disc, in the largest files.';

  @override
  String ripSummaryMp3(String quality) {
    return 'an MP3 file ($quality)';
  }

  @override
  String get ripSummaryFlac => 'a FLAC file (lossless)';

  @override
  String get ripSummaryWav => 'a WAV file (uncompressed)';

  @override
  String get ripWaiting => 'Waiting';

  @override
  String ripWorkRipping(int percent) {
    return 'Ripping and encoding $percent%';
  }

  @override
  String get ripWorkTagging => 'Tagging';

  @override
  String get ripWorkDone => 'Done';

  @override
  String get ripWorkFailed => 'Could not read';

  @override
  String get ripWorkStopped => 'Stopped';

  @override
  String ripWorkDisc(int track, int total) {
    return 'Ripping $track/$total';
  }

  @override
  String get ripWorkDiscDone => 'Ripped';

  @override
  String get ripWorkDiscStopped => 'Stopped';

  @override
  String ripNoticeDoneTitle(String album) {
    return 'Finished ripping $album';
  }

  @override
  String ripNoticeDoneBody(int count, String folder) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tracks saved to $folder.',
      one: '1 track saved to $folder.',
    );
    return '$_temp0';
  }

  @override
  String ripNoticeFailedTracks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tracks could not be read.',
      one: '1 track could not be read.',
    );
    return '$_temp0';
  }

  @override
  String ripNoticeStoppedTitle(String album) {
    return 'Stopped ripping $album';
  }

  @override
  String ripNoticeStoppedBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tracks were saved before it stopped.',
      one: '1 track was saved before it stopped.',
      zero: 'Nothing was saved.',
    );
    return '$_temp0';
  }

  @override
  String ripNoticeFolderTitle(String album) {
    return 'Could not rip $album';
  }

  @override
  String get ripNoticeFolderBody =>
      'The folder could not be written to. Pick another one and try again.';

  @override
  String get ripDefaultFolder => 'Default folder';

  @override
  String get ripDefaultFolderAsk => 'Ask for each rip';

  @override
  String get ripDefaultFolderClear => 'Clear the default folder';

  @override
  String get ripTemplate => 'Folder and file names';

  @override
  String ripTemplateHint(String example, String separator) {
    return 'Example: $example\nUse $separator for folders.';
  }

  @override
  String ripTemplateFolders(String separator) {
    return 'Use $separator for folders.';
  }

  @override
  String get ripTokenArtist => 'Album artist';

  @override
  String get ripTokenAlbum => 'Album title';

  @override
  String get ripTokenYear => 'Release year';

  @override
  String get ripTokenTrack => 'Track number, two digits';

  @override
  String get ripTokenTitle => 'Track title';

  @override
  String get ripTokenTrackArtist => 'The track\'s own artist, for compilations';

  @override
  String get ripTokenType => 'File extension: mp3, flac or wav';

  @override
  String get ripTokenQuality => 'MP3 quality, such as V2 or 320 kbps';

  @override
  String get ripPatternStandard => 'Default · Artist / Album (Year)';

  @override
  String get ripPatternOneFolder => 'Artist - Album';

  @override
  String get ripPatternCompilation => 'Compilation';

  @override
  String get ripPatternNoFolders => 'No folders';
}
