import "package:amped_l10n/amped_l10n.dart";
import "package:amped_preferences/amped_preferences.dart";
import "package:material_ui/material_ui.dart";

import "../bloc/updates_bloc.dart";
import "../generated/updates_localizations.dart";
import "../install_target.dart";

/// What Amped does about new releases, as a group for the Preferences'
/// General page: whether it checks, and the way to get a release by hand.
List<PreferenceGroup> updatePreferences({
  required UpdatesBloc updates,
  required AppLocalizations localizations,
}) {
  final text = lookupUpdatesLocalizations(
    Locale(localizations.localeName.split("_").first),
  );
  final target = updates.state.target;
  final installs = target != null;
  final mode = updates.state.mode;
  return [
    PreferenceGroup(
      id: "updateChecks",
      title: text.updateChecksSection,
      icon: Icons.system_update_alt,
      items: [
        PreferenceChoice<UpdateMode>(
          id: "updateMode",
          label: text.updatePreferences,
          // Where the app can't install, automatic only notifies.
          value: !installs && mode == UpdateMode.automatic
              ? UpdateMode.notify
              : mode,
          values: [
            if (installs) UpdateMode.automatic,
            UpdateMode.notify,
            UpdateMode.off,
          ],
          labelOf: (mode) => switch (mode) {
            UpdateMode.automatic => text.updateModeAutomatic,
            UpdateMode.notify => text.updateModeNotify,
            UpdateMode.off => text.updateModeOff,
          },
          subtitleOf: (mode) => switch (mode) {
            UpdateMode.automatic =>
              target?.kind == InstallKind.androidApk
                  ? text.updateModeAutomaticHintAndroid
                  : text.updateModeAutomaticHint,
            UpdateMode.notify => text.updateModeNotifyHint,
            UpdateMode.off => text.updateModeOffHint,
          },
          onChanged: (mode) => updates.add(UpdatesModeChanged(mode)),
        ),
        PreferenceAction(
          id: "updateWebsite",
          label: text.updateWebsite,
          subtitle: text.updateManualHint,
          icon: Icons.open_in_new,
          onPressed: () => updates.add(const UpdatesWebsiteRequested()),
        ),
      ],
    ),
  ];
}
