import 'package:amped_website/home/hero/downloads/install_help/install_help.dart';
import 'package:jaspr/jaspr.dart';

/// Installing the APK from GitHub instead of Google Play.
class AndroidInstallHelp extends InstallHelp {
  const AndroidInstallHelp();

  @override
  String get title => 'Installing the Amped APK on Android';

  @override
  String get intro =>
      'Google Play is the simplest way to get Amped. If you install the APK '
      'file from GitHub instead, Android asks you to allow that first.';

  @override
  List<List<Component>> get steps => [
    [InstallHelp.text('Download the APK on your phone or tablet and open it.')],
    [
      InstallHelp.text('If Android says it can\'t install unknown apps, tap '),
      InstallHelp.name('Settings'),
      InstallHelp.text(' and allow your browser or file app to install them.'),
    ],
    [
      InstallHelp.text('Tap '),
      InstallHelp.name('Install'),
      InstallHelp.text(
        '. If Google Play Protect asks about the app, you can choose to '
        'install it anyway.',
      ),
    ],
    [
      InstallHelp.text('You may first need to '),
      InstallHelp.link(
        'allow app installs from unverified developers',
        'https://support.google.com/android/answer/17588095',
      ),
      InstallHelp.text(' on your device.'),
    ],
  ];

  @override
  String get after => 'To update, install the newer APK over the old one. Your settings stay.';
}
