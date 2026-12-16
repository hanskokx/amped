import "package:amped_preset/amped_preset.dart";

import "vis_worker.dart";

/// Builds the plug-in of the preset [source] in a [VisWorker]'s isolate. A
/// function of its own, so that the closure holds only the two strings and
/// can be sent there.
VisPluginFactory presetPluginFactory(String id, String source) =>
    () => [PresetVisPlugin.parse(id, source)];

/// Running a preset in a [VisWorker].
extension PresetVisPluginWorker on PresetVisPlugin {
  /// To run this plug-in in a [VisWorker].
  VisPluginFactory get factory => presetPluginFactory(id, preset.source);
}
