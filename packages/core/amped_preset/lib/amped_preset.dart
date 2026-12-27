/// Amped's visualizer presets: the language, its compiler and drawing, and
/// the visualization plug-in a preset runs as. Pure Dart, so that the app and
/// the website's studio run the same engine.
library;

export "package:amped_vis_api/amped_vis_api.dart";

export "src/bundled_presets.dart";
export "src/preset.dart" show Preset, PresetControl, PresetControlKind;
export "src/preset_demo_signal.dart";
export "src/preset_error.dart";
export "src/preset_error_help.dart";
export "src/preset_format.dart";
export "src/preset_highlight.dart";
export "src/preset_language_service.dart";
export "src/preset_source.dart" show presetCommentStart;
export "src/preset_vis.dart";
export "src/share_link.dart";
export "src/vis_size.dart";
export "src/vis_title.dart";
