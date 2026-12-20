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
  String get ripFormat =>
      'Each track becomes an MP3 file (192 kbps), tagged with the album, artist, track names and cover found for the disc.';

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
}
