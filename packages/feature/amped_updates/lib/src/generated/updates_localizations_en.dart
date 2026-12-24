// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'updates_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class UpdatesLocalizationsEn extends UpdatesLocalizations {
  UpdatesLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String updateAvailable(String version) {
    return 'Amped $version is available.';
  }

  @override
  String get updateIgnore => 'Ignore';

  @override
  String get updateDownload => 'Go to downloads';

  @override
  String get updatePreferences => 'Updates';

  @override
  String get updateChecksSection => 'Update checks';

  @override
  String get updateModeAutomatic => 'Update automatically';

  @override
  String get updateModeAutomaticHint =>
      'Download each new version to your Downloads folder and open it.';

  @override
  String get updateModeAutomaticUnavailable =>
      'Amped can\'t update this copy of itself.';

  @override
  String get updateModeNotify => 'Only notify me';

  @override
  String get updateModeNotifyHint => 'Say when a new version is available.';

  @override
  String get updateModeOff => 'Don\'t check for updates';

  @override
  String get updateModeOffHint => 'Amped never looks for new versions.';

  @override
  String get updateManualHint =>
      'You can also download and install any new version yourself.';

  @override
  String get updateWebsite => 'Get it from the website';

  @override
  String get updateInstall => 'Download and install';

  @override
  String updateDownloading(int percent) {
    return 'Downloading... $percent%';
  }

  @override
  String get updateFailed =>
      'The download failed. Try again, or get it from the website.';

  @override
  String get updateRetry => 'Try again';

  @override
  String get updateOpenInstaller => 'Open installer';

  @override
  String get updateShowFile => 'Show in Downloads';

  @override
  String updateReady(String file) {
    return '$file is in your Downloads folder. Open it to install the update.';
  }

  @override
  String get updateReadyAndroid =>
      'The update is downloaded. Open the installer to install it.';

  @override
  String get updateModeAutomaticHintAndroid =>
      'Download each new version and open the installer.';

  @override
  String updateReadyMac(String file) {
    return '$file is in your Downloads folder. Quit Amped, then drag the new version into Applications.';
  }

  @override
  String updateReadyAppImage(String file) {
    return '$file is in your Downloads folder. Quit Amped, then run it in place of your old AppImage.';
  }

  @override
  String get updatePreferencesHint =>
      'When Amped looks for a new version, and what it does when it finds one.';
}
