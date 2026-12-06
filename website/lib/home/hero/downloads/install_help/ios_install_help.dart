import 'package:amped_website/home/hero/downloads/install_help/install_help.dart';
import 'package:jaspr/jaspr.dart';

/// Sideloading the unsigned IPA with a tool that signs it.
class IosInstallHelp extends InstallHelp {
  const IosInstallHelp();

  @override
  String get title => 'Sideloading Amped on iPhone and iPad';

  @override
  String get intro =>
      'Amped isn\'t in the App Store. The download is an unsigned IPA file, '
      'which a sideloading tool signs with your own Apple account. You need '
      'a computer to set it up.';

  @override
  List<List<Component>> get steps => [
    [
      InstallHelp.text('On your computer, set up a sideloading tool such as '),
      InstallHelp.link('AltStore', 'https://altstore.io/'),
      InstallHelp.text(' or '),
      InstallHelp.link('Sideloadly', 'https://sideloadly.io/'),
      InstallHelp.text('.'),
    ],
    [InstallHelp.text('Download the IPA file, and use the tool to install it on your iPhone or iPad.')],
    [
      InstallHelp.text('If your device asks for it, turn on '),
      InstallHelp.name('Developer Mode'),
      InstallHelp.text(' in '),
      InstallHelp.name('Settings'),
      InstallHelp.text(' under '),
      InstallHelp.name('Privacy & Security'),
      InstallHelp.text('.'),
    ],
    [
      InstallHelp.text('If iOS says the developer isn\'t trusted, trust your Apple account in '),
      InstallHelp.name('Settings'),
      InstallHelp.text(' under '),
      InstallHelp.name('General'),
      InstallHelp.text(' and '),
      InstallHelp.name('VPN & Device Management'),
      InstallHelp.text('.'),
    ],
  ];

  @override
  String get after =>
      'With a free Apple account, the app stops opening after 7 days until '
      'the tool signs it again. These tools aren\'t ours, and their own '
      'instructions are the ones to follow.';
}
