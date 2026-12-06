import 'package:amped_website/home/hero/downloads/install_help/install_help.dart';
import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';

/// Opening Amped the first time, since it isn't signed by Apple.
class MacosInstallHelp extends InstallHelp {
  const MacosInstallHelp();

  @override
  String get title => 'Opening Amped on macOS';

  @override
  String get intro =>
      'Amped isn\'t signed with an Apple developer certificate, so macOS '
      'stops it the first time you open it.';

  @override
  List<List<Component>> get steps => [
    [InstallHelp.text('Open the downloaded disk image and drag Amped to Applications.')],
    [
      InstallHelp.text('Open Amped. When macOS says it can\'t verify it, click '),
      InstallHelp.name('Done'),
      InstallHelp.text('.'),
    ],
    [
      InstallHelp.text('Open '),
      InstallHelp.name('System Settings'),
      InstallHelp.text(', click '),
      InstallHelp.name('Privacy & Security'),
      InstallHelp.text(' and scroll down to '),
      InstallHelp.name('Security'),
      InstallHelp.text('.'),
    ],
    [
      InstallHelp.text('Click '),
      InstallHelp.name('Open Anyway'),
      InstallHelp.text('. The button is there for about an hour after you try to open Amped.'),
    ],
    [
      InstallHelp.text('Click '),
      InstallHelp.name('Open'),
      InstallHelp.text(', and enter your password if you\'re asked for it.'),
    ],
  ];

  @override
  String get after => 'After that, Amped opens like any other app.';

  @override
  Component get more => p([
    InstallHelp.link('Apple\'s instructions', 'https://support.apple.com/en-us/102445'),
  ]);
}
