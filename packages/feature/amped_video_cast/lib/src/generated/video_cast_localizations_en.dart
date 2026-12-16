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
  String get videoCastNone => 'No Chromecast found';

  @override
  String get videoCastSearchAgain => 'Search again';

  @override
  String get videoCastStop => 'Stop casting';

  @override
  String videoCastingTo(String device) {
    return 'Casting to $device';
  }

  @override
  String get videoCastUnsupported => 'This kind of video can\'t be cast';

  @override
  String get videoCastFailed => 'Couldn\'t cast to the device';
}
