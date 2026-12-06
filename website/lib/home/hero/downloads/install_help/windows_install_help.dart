import 'package:amped_website/home/hero/downloads/install_help/install_help.dart';
import 'package:jaspr/jaspr.dart';

/// Getting past SmartScreen, since the installer isn't code signed.
class WindowsInstallHelp extends InstallHelp {
  const WindowsInstallHelp();

  @override
  String get title => 'Installing Amped on Windows';

  @override
  String get intro =>
      'Amped\'s installer isn\'t code signed, so Microsoft Defender '
      'SmartScreen may warn you about it.';

  @override
  List<List<Component>> get steps => [
    [InstallHelp.text('If your browser warns about the download, choose to keep it.')],
    [InstallHelp.text('Open the setup file you downloaded.')],
    [
      InstallHelp.text('When you see '),
      InstallHelp.name('Windows protected your PC'),
      InstallHelp.text(', click '),
      InstallHelp.name('More info'),
      InstallHelp.text('.'),
    ],
    [
      InstallHelp.text('Click '),
      InstallHelp.name('Run anyway'),
      InstallHelp.text(', then follow the installer.'),
    ],
  ];
}
