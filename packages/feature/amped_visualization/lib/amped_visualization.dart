/// The visualization: its presets, the host that runs them and the widgets
/// that show it.
library;

export "src/classes/classic_vis_clicks.dart";
export "src/contracts/vis_source.dart";
export "src/flow/vis_flow.dart";
export "src/generated/visualization_localizations.dart";
export "src/menus/visualization_menu.dart";
export "src/screens/vis_page.dart" show visPageSpec, visualizationPreferences;
export "src/services/preset_store.dart";
export "src/services/vis_host.dart" show VisHost, VisStatus;
export "src/widgets/vis_about.dart";
export "src/widgets/vis_settings.dart";
