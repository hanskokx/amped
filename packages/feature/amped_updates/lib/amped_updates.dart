/// Updates: finding a release newer than the running app, announcing it with
/// its notes, and downloading and opening its installer.
library;

export "src/api/updates_api.dart" show UpdatesApi;
export "src/bloc/updates_bloc.dart";
export "src/flow/updates_flow.dart";
export "src/generated/updates_localizations.dart";
export "src/install_target.dart";
export "src/screens/update_preferences_page.dart"
    show updatePreferencesPageSpec, updatesPreferences;
export "src/update_checker.dart" show UpdateChecker;
export "src/update_info.dart";
