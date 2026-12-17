/// Visualizations: the classic spectrum analyzer and oscilloscope of the
/// main window, and a worker that runs visualizations (the API of
/// `amped_vis_api`, re-exported here) in an isolate, including users' presets.
library;

export "package:amped_preset/amped_preset.dart"
    show
        Preset,
        PresetControl,
        PresetControlKind,
        PresetError,
        PresetSpan,
        PresetSpanKind,
        PresetVisPlugin,
        StereoSound,
        VisTitleMask,
        VisTitleStyle,
        VisTitledModule,
        bundledPresets,
        demoSignal,
        formatPreset,
        highlightPreset,
        limitVisSize,
        presetCommentStart,
        presetErrorHelp,
        presetSignature,
        visMaxLongSide,
        visMaxShortSide,
        visTitlePlace;
export "package:amped_vis_api/amped_vis_api.dart";

export "src/classic_vis.dart";
export "src/classic_vis_controller.dart";
export "src/preset_worker.dart";
export "src/vis_worker.dart";
