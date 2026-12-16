/// The visualizer studio: a preset's code beside the preset running. The
/// website and the app both show this; each gives it a [StudioBackend] for
/// what only the place it runs in can do.
library;

export "package:amped_theme/amped_theme.dart" show AmpedColors, AmpedText;

export "src/audio/audio.dart";
export "src/editor/code_controller.dart" show PresetCodeController;
export "src/flow/studio_flow.dart";
export "src/model/backend.dart";
export "src/model/controller.dart";
export "src/model/document.dart";
export "src/model/session.dart" show StudioSession;
export "src/model/toast.dart";
export "src/preview/renderer.dart";
export "src/preview/title_painter.dart";
export "src/studio_app.dart";
export "src/studio_view.dart";
