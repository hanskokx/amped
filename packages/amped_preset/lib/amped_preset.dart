/// Amped's visualizer presets: the language, its compiler and drawing, and
/// the visualization plug-in a preset runs as. Pure Dart, so that the app and
/// the website's studio run the same engine.
library;

export "package:amped_vis_api/amped_vis_api.dart";

export "src/bundled_presets.dart";
export "src/preset.dart" show Preset, PresetControl, PresetControlKind;
export "src/preset_error.dart";
export "src/preset_vis.dart";
export "src/vis_size.dart";
export "src/vis_title.dart";
