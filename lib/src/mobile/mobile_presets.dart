import "dart:convert";
import "dart:io";

import "package:amped_logging/amped_logging.dart";
import "package:amped_vis/amped_vis.dart";
import "package:file_selector/file_selector.dart";
import "package:path_provider/path_provider.dart";

import "../vis/preset_store.dart";
import "mobile_shell.dart";

/// What the preset importer lets be picked: any file, as presets have no type
/// every system knows to filter by.
const _anyFile = XTypeGroup(
  label: "preset",
  mimeTypes: ["*/*"],
  uniformTypeIdentifiers: ["public.item"],
);

/// Visualizer presets on a phone or tablet: adding them from files, picked
/// here or opened with Amped from elsewhere, and saving and sharing them.
class MobilePresets {
  MobilePresets(this.shell, {Future<Directory> Function()? temporary})
    : _temporary = temporary ?? getTemporaryDirectory;

  final MobileShell shell;
  final Future<Directory> Function() _temporary;

  /// The name to add a picked preset under, which the picker handed over as
  /// [name], or null when it is no preset's. Android's picker names its copy
  /// for the file's MIME type, so a preset can arrive as `.bin`; which of
  /// the extensions it had makes no difference to what it holds.
  static String? pickedName(String name) {
    if (Preset.extensionOf(name) != null) return name;
    const renamed = ".bin";
    if (!name.toLowerCase().endsWith(renamed)) return null;
    final stem = name.substring(0, name.length - renamed.length);
    return "$stem.${Preset.extension}";
  }

  /// Lets the user pick a preset file and adds it.
  Future<void> import() => _guard("import", () async {
    final file = await openFile(acceptedTypeGroups: const [_anyFile]);
    if (file == null) return;
    final name = pickedName(file.name);
    if (name == null) {
      shell.showMessage(shell.localizations.mobileNotAPreset(file.name));
      return;
    }
    // Checked before reading, so that a huge file isn't read at all.
    if (await file.length() > Preset.maxBytes) {
      shell.showMessage(shell.localizations.mobileNotAPreset(file.name));
      return;
    }
    final copy = await _write("amped_import", name, await file.readAsBytes());
    try {
      await add([copy.path]);
    } finally {
      await copy.delete();
    }
  });

  /// Saves a copy of [plugin]'s file where the user says.
  Future<void> export(PresetVisPlugin plugin) => _guard("export", () async {
    final copy = await _copyOf(plugin);
    if (await shell.bridge.exportFile(copy.path)) {
      shell.showMessage(
        shell.localizations.mobilePresetExported(plugin.preset.name),
      );
    }
  });

  /// Offers [plugin]'s file to other apps. The copy stays, as they may read
  /// it after this is done.
  Future<void> share(PresetVisPlugin plugin) => _guard("share", () async {
    await shell.bridge.shareFile((await _copyOf(plugin)).path);
  });

  /// Adds the presets at [paths], then shows the visualizer with the last
  /// one that loaded.
  Future<void> add(List<String> paths) async {
    final text = shell.localizations;
    String? added;
    String? problem;
    for (final path in paths) {
      final name = path.split("/").last;
      if (Preset.extensionOf(name) == null) {
        problem = text.mobileNotAPreset(name);
      } else if (await shell.vis.addPreset(path)) {
        added = shell.vis.plugin?.preset.name;
      } else {
        problem = shell.vis.presetProblem;
      }
    }
    if (added != null) shell.showVisualizer();
    if (problem != null) {
      shell.showMessage(problem);
    } else if (added != null) {
      shell.showMessage(text.mobilePresetAdded(added));
    }
  }

  Future<File> _copyOf(PresetVisPlugin plugin) {
    final name = plugin.preset.name.replaceAll(RegExp(r'[<>:"/\\|?*]'), "_");
    return _write(
      "amped_share",
      "$name.${PresetStore.extensionFor(plugin)}",
      utf8.encode(plugin.preset.source),
    );
  }

  Future<File> _write(String folder, String name, List<int> bytes) async {
    final directory = await Directory(
      "${(await _temporary()).path}/$folder",
    ).create(recursive: true);
    return File(
      "${directory.path}/${name.split("/").last}",
    ).writeAsBytes(bytes);
  }

  Future<void> _guard(String what, Future<void> Function() action) async {
    try {
      await action();
    } on Object catch (error) {
      Arcane.log(
        "Could not handle a preset file",
        metadata: {"action": what, "error": "$error"},
        level: Level.warning,
        module: "MobilePresets",
      );
      shell.showMessage(shell.localizations.mobilePresetFailed);
    }
  }
}
