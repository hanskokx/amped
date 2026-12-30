import "dart:async";

import "package:amped_core/amped_core.dart" show AppDestination;
import "package:amped_skin/amped_skin.dart";
import "package:amped_skins/amped_skins.dart";
import "package:amped_wasabi/amped_wasabi.dart";
import "package:flutter/foundation.dart";

import "amped_menus.dart";
import "amped_shell.dart";

/// What the skin pages of Preferences ask of the shell.
class ShellSkinsHost implements SkinsPreferencesHost {
  ShellSkinsHost(this._shell);

  final AmpedShell _shell;

  @override
  void addListener(VoidCallback listener) => _shell.addListener(listener);

  @override
  void removeListener(VoidCallback listener) => _shell.removeListener(listener);

  @override
  SkinManager get skins => _shell.skins;

  @override
  SkinPreviewer get previewer => _shell.skinPreviewer;

  @override
  WasabiHost get wasabiStorage => _shell.wasabiHost;

  @override
  WasabiScriptRuntime? get scripts => _shell.wasabiScripts;

  @override
  Skin get skin => _shell.skin;

  @override
  bool isOpen(SkinWindow window) => _shell.windowOpenness.isOpen(window);

  @override
  void setOpen(SkinWindow window, bool open) =>
      _shell.windowOpenness.setOpen(window, open);

  @override
  String optionLabel(String label) => AmpedMenus.skinOptionLabel(label);

  @override
  void reportSkin(String name, {Uri? link}) => unawaited(
    _shell.requests.reportBug(
      locale: _shell.localizations.localeName,
      skin: (name: name, link: link),
    ),
  );

  @override
  void close() => _shell.navigator.close(AppDestination.preferences);
}
