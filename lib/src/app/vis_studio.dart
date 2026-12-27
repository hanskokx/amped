import "dart:async";
import "dart:io";

import "package:amped_l10n/amped_l10n.dart";
import "package:amped_vis/amped_vis.dart";
import "package:amped_vis_studio/amped_vis_studio.dart" show StudioController;
import "package:amped_visualization/amped_visualization.dart";
import "package:flutter/foundation.dart" show VoidCallback;
import "package:flutter/widgets.dart" show WidgetsBinding;

import "../common/amped_dialog.dart";
import "../player/player_state.dart";
import "../vis/studio/app_studio.dart";
import "dialog_manager.dart";
import "dialog_requests.dart";
import "file_actions.dart";

/// The visualization studio and the presets it edits: opening its window,
/// the tab for each preset being edited, and adding, importing, exporting and
/// removing presets.
class VisStudio {
  VisStudio({
    required this.vis,
    required this.player,
    required this.files,
    required this.requests,
    required this.dialogs,
    required this._localizations,
    required this._changed,
  });

  final VisHost vis;
  final PlayerState player;
  final FileActions files;
  final DialogRequests requests;
  final DialogManager dialogs;
  final AppLocalizations Function() _localizations;

  final VoidCallback _changed;

  /// The studio, while its window is open: a tab for each preset being
  /// edited.
  StudioController? controller;

  /// Opens the studio window, or brings it forward. With [preset], that
  /// preset is edited in a tab of its own (the one it has already); without,
  /// the studio opens on the visualization that is selected.
  void open([PresetVisPlugin? preset, bool blank = false]) {
    var current = controller;
    final fresh = current == null;
    if (current == null) {
      final backend = AppStudioBackend(
        vis: vis,
        player: player,
        pickPresetPath: _pickPresetPath,
        openUri: requests.openLink,
      );
      current = controller = StudioController(
        backend: backend,
        onEmpty: () => dialogs.close(AmpedDialog.visStudio),
      );
    }
    final target = preset ?? (fresh && !blank ? vis.plugin : null);
    if (target != null) {
      unawaited(current.openPreset(AppStudioBackend.itemOf(target)));
    }
    dialogs.open(AmpedDialog.visStudio);
    _changed();
  }

  /// An `amped://` link: `studio` opens the studio, with the preset in its
  /// `z` (gzipped) or `source` (plain), URL-safe base64, called `name`, in a
  /// tab when it has one, with the settings in its `c`.
  Future<void> openLink(Uri link) async {
    if (link.host != "studio") return;
    final source = AppStudioBackend.sourceOfLink(link);
    open(null, source != null);
    final backend = controller?.backend;
    if (source != null && backend is AppStudioBackend) {
      backend.openSource(
        link.queryParameters["name"] ?? "preset",
        source,
        values: AppStudioBackend.settingsOfLink(link),
      );
    }
  }

  Future<String?> _pickPresetPath() async =>
      (await _pickPresetPaths()).firstOrNull;

  Future<List<String>> _pickPresetPaths() {
    final text = _localizations();
    return files.openPanel(
      text.importVisPresetTitle,
      types: [
        (text.visPresetFiles, const [Preset.extension]),
      ],
    );
  }

  /// A preset file was dropped on the studio's window: it opens in a tab.
  void dropped(String path) {
    final backend = controller?.backend;
    if (backend is AppStudioBackend) backend.dropped(path);
  }

  /// The studio's window is gone: its tabs go with it.
  void end() {
    final current = controller;
    if (current == null) return;
    controller = null;
    // Its page is on screen until the next frame.
    WidgetsBinding.instance
      ..addPostFrameCallback((_) => current.dispose())
      ..scheduleFrame();
  }

  /// Whether the studio's window may close now: it stays while it asks about
  /// unsaved changes, and closes once they are answered.
  bool mayClose() {
    final current = controller;
    if (current == null || !current.hasUnsaved) return true;
    unawaited(() async {
      if (await current.confirmLeaving()) dialogs.close(AmpedDialog.visStudio);
    }());
    return false;
  }

  /// Deletes a preset the user added, and with it any editing of it.
  Future<void> removePreset(PresetVisPlugin preset) async {
    final current = controller;
    final tab = current?.sessionWhere((d) => d.link == preset.id);
    if (current != null && tab != null) current.discard(tab);
    await vis.removePreset(preset);
  }

  /// A preset file opened in the app: it is added to the presets, and the
  /// studio shows it. One with mistakes opens there as it is, to be put right.
  Future<void> addPreset(String path) async {
    if (await vis.addPreset(path)) {
      open(vis.plugin);
    } else {
      open(null, true);
      dropped(path);
    }
  }

  /// Lets the user pick preset files to add.
  Future<void> importPresets() async {
    for (final path in await _pickPresetPaths()) {
      await vis.addPreset(path);
    }
  }

  /// Saves a copy of [plugin]'s preset file where the user says.
  Future<void> exportPreset(PresetVisPlugin plugin) async {
    final text = _localizations();
    final name = plugin.preset.name.replaceAll(RegExp(r'[<>:"/\\|?*]'), "_");
    final result = await files.dialogs.save(
      title: text.exportVisPresetTitle,
      formatLabel: text.visPresetFiles,
      name: "$name.${Preset.extension}",
      types: [
        // A name without it is given it.
        (text.visPresetFiles, const [Preset.extension]),
      ],
      owner: files.owner(),
    );
    if (result == null) return;
    try {
      await File(result.$1).writeAsString(plugin.preset.source);
    } on Object catch (error) {
      vis.reportPresetProblem(result.$1, error);
    }
  }
}
