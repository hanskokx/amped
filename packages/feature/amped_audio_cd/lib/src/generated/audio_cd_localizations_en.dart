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
  String ripFormat(String quality) {
    return 'Each track becomes an MP3 file ($quality), tagged with the album, artist, track names and cover found for the disc. Change this in Preferences > Disc ripping.';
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
  String get ripPrefsHint => 'How audio CDs are copied to MP3 files.';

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
  String get ripModeVariableHint =>
      'Follows the music: smaller files at the same quality. Recommended.';

  @override
  String get ripModeConstant => 'Constant';

  @override
  String get ripModeConstantHint =>
      'Every second takes the same space, which the oldest players need.';

  @override
  String get ripBitrateLabel => 'Constant bitrate';

  @override
  String ripBitrate(int kbps) {
    return '$kbps kbps';
  }

  @override
  String get ripBitrate128Hint => 'Smallest files.';

  @override
  String get ripBitrate192Hint => 'A good balance for most music.';

  @override
  String get ripBitrate320Hint =>
      'The highest quality MP3 makes, with the biggest files.';

  @override
  String get ripVbrQualityLabel => 'Variable quality';

  @override
  String get ripVbr0 => 'Best (about 245 kbps)';

  @override
  String get ripVbr2 => 'High (about 190 kbps)';

  @override
  String get ripVbr4 => 'Standard (about 165 kbps)';

  @override
  String get ripVbr6 => 'Small (about 115 kbps)';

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
}
