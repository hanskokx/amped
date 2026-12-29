import "package:amped_skin/amped_skin.dart";
import "package:amped_wasabi/amped_wasabi.dart";
import "package:flutter/foundation.dart" show Listenable;

import "../preview/skin_previewer.dart";
import "../services/skin_manager.dart";

/// What the skin pages of Preferences ask of the app: the skin that is on,
/// its windows, and the dialog the pages are in. It notifies when any of
/// that changes.
abstract interface class SkinsPreferencesHost implements Listenable {
  SkinManager get skins;

  /// Draws the previews of the skins in the list.
  SkinPreviewer get previewer;

  /// Where a modern skin keeps what it saves.
  WasabiHost get wasabiStorage;

  /// The scripts of the modern skin that is on; null when none is.
  WasabiScriptRuntime? get scripts;

  /// The skin that is on.
  Skin get skin;

  /// Whether [window] of the skin that is on is open.
  bool isOpen(SkinWindow window);

  void setOpen(SkinWindow window, bool open);

  /// A skin option's label as the app shows it.
  String optionLabel(String label);

  /// Opens a bug report about the skin [name], with its page when known and
  /// the log.
  void reportSkin(String name, {Uri? link});

  /// Closes Preferences.
  void close();
}
