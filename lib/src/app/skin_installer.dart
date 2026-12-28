import "dart:async";
import "dart:io";

import "package:amped_l10n/amped_l10n.dart";
import "package:amped_logging/amped_logging.dart";
import "package:amped_skins/amped_skins.dart";
import "package:flutter/foundation.dart";

import "file_actions.dart";

/// Putting skins in: from the Add skins dialog, or a dropped or opened
/// archive.
class SkinInstaller {
  SkinInstaller({
    required this._skins,
    required this._localizations,
    required this._files,
    required this._songTitle,
  });

  final SkinManager _skins;
  final AppLocalizations _localizations;
  final FileActions Function() _files;

  /// The main window's song title, where notices are shown.
  final ValueNotifier<String?> _songTitle;

  /// Copies the `.wsz` or `.wal` skin archive at [path] into the skins
  /// cache and switches to it. Re-installing a skin replaces the cached copy.
  Future<void> install(String path) async {
    try {
      final bytes = await File(path).readAsBytes();
      await _skins.importArchive(bytes, fileName: path.split("/").last);
    } on SkinLoadException catch (error) {
      _showNotice(_localizations.skinLoadFailed(error.name));
    } on FormatException {
      _showNotice(_localizations.skinNotValid(path.split("/").last));
    } on Object catch (error) {
      Arcane.log(
        "Could not install the skin",
        metadata: {"path": path, "error": "$error"},
        level: Level.warning,
        module: "SkinInstaller",
      );
    }
  }

  /// Shows [text] in the song title for a few seconds, unless a control is
  /// showing text of its own there.
  void _showNotice(String text) {
    if (_songTitle.value != null) return;
    _songTitle.value = text;
    Timer(const Duration(seconds: 4), () {
      if (_songTitle.value == text) _songTitle.value = null;
    });
  }

  /// Lets the user pick `.wsz`/`.wal`/`.zip` (Bamp) files and installs them; the last one picked
  /// becomes active.
  Future<void> addSkins() async {
    final paths = await _files().openPanel(
      _localizations.addSkinsTitle,
      types: [_files().skinFiles],
    );
    for (final path in paths) {
      await install(path);
    }
  }
}
