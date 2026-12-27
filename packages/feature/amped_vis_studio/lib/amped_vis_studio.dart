/// The visualizer studio: a preset's code beside the preset running.
/// The website and the app both show this; each gives it a [StudioBackend]
/// for what only the place it runs in can do.
library;

export "package:amped_preset/amped_preset.dart" show ShareLink, SharedPreset;

export "src/audio/audio.dart";
export "src/flow/studio_flow.dart";
export "src/model/backend.dart";
export "src/model/controller.dart";
export "src/model/document.dart";
export "src/preview/renderer.dart";
export "src/studio_app.dart";
