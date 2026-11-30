import "package:amped_vis/amped_vis.dart";
import "package:tiny_fullscreen_vis/tiny_fullscreen_vis.dart";

/// The visualization plug-ins. The app and the isolate of a [VisWorker] each
/// build their own, so this is a top-level function.
///
/// [WaveformVis] is always there. To build without `tiny_fullscreen_vis`,
/// remove that dependency from `pubspec.yaml`, the import, the
/// [TinyFullscreen] line here and its presets below.
List<VisPlugin> createVisPlugins() => [TinyFullscreen(), WaveformVis()];

/// The presets that come with the plug-in packages, as their text by name.
const Map<String, String> builtInVisPresets = tinyFullscreenPresets;
