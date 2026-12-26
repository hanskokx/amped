// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'video_cast_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class VideoCastLocalizationsEn extends VideoCastLocalizations {
  VideoCastLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get videoCast => 'Cast to a device';

  @override
  String get videoCastSearching => 'Looking for devices…';

  @override
  String get videoCastNone => 'No devices found';

  @override
  String get videoCastSearchAgain => 'Search again';

  @override
  String get videoCastStop => 'Stop casting';

  @override
  String videoCastingTo(String device) {
    return 'Casting to $device';
  }

  @override
  String get videoCastUnsupported => 'This kind of file can\'t be cast';

  @override
  String get videoCastFailed => 'Couldn\'t cast to the device';

  @override
  String get videoCastSheetCasting => 'Casting';

  @override
  String get videoCastPlaying => 'Playing now';

  @override
  String get videoCastPaused => 'Paused';

  @override
  String get videoCastConnecting => 'Connecting…';

  @override
  String get videoCastKeepsGoing => 'Closing this keeps casting.';

  @override
  String get videoCastThisPhone => 'This device';

  @override
  String get videoCastThisComputer => 'This computer';

  @override
  String get videoCastChromecast => 'Chromecast';

  @override
  String get videoCastFcast => 'FCast';

  @override
  String videoCastVolume(String device) {
    return '$device volume';
  }
}
