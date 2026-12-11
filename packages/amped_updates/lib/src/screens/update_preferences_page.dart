import "package:amped_l10n/amped_l10n.dart";
import "package:amped_shared_ui/amped_shared_ui.dart";
import "package:flutter_bloc/flutter_bloc.dart";
import "package:material_ui/material_ui.dart";

import "../bloc/updates_bloc.dart";

/// The Updates page of the Preferences dialog.
const PreferencesPage updatesPreferences = PreferencesPage("updates");

/// Preferences > Updates: what Amped does about new releases.
class UpdatePreferencesPage extends StatelessWidget {
  const UpdatePreferencesPage({required this.updates, super.key});

  final UpdatesBloc updates;

  /// The page as the Preferences dialog lists it.
  static PreferencesPageSpec spec({required UpdatesBloc updates}) =>
      PreferencesPageSpec(
        page: updatesPreferences,
        title: (localizations) => localizations.updatePreferences,
        icon: Icons.system_update_alt,
        builder: (context, {required active}) =>
            UpdatePreferencesPage(updates: updates),
      );

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return BlocBuilder<UpdatesBloc, UpdatesState>(
      bloc: updates,
      builder: (context, state) {
        final installs = state.target != null;
        // Where Amped can't install, automatic only notifies.
        final shown = !installs && state.mode == UpdateMode.automatic
            ? UpdateMode.notify
            : state.mode;
        return ListView(
          padding: const EdgeInsets.all(12),
          children: [
            PrefsHeading(
              icon: Icons.system_update_alt,
              text: localizations.updatePreferences,
            ),
            const SizedBox(height: 12),
            RadioGroup<UpdateMode>(
              groupValue: shown,
              onChanged: (mode) {
                if (mode != null) updates.add(UpdatesModeChanged(mode));
              },
              child: Column(
                children: [
                  PrefsRadio<UpdateMode>(
                    icon: Icons.autorenew,
                    value: UpdateMode.automatic,
                    selected: shown == UpdateMode.automatic,
                    enabled: installs,
                    title: localizations.updateModeAutomatic,
                    subtitle: installs
                        ? localizations.updateModeAutomaticHint
                        : localizations.updateModeAutomaticUnavailable,
                  ),
                  PrefsRadio<UpdateMode>(
                    icon: Icons.notifications_active_outlined,
                    value: UpdateMode.notify,
                    selected: shown == UpdateMode.notify,
                    title: localizations.updateModeNotify,
                    subtitle: localizations.updateModeNotifyHint,
                  ),
                  PrefsRadio<UpdateMode>(
                    icon: Icons.block,
                    value: UpdateMode.off,
                    selected: shown == UpdateMode.off,
                    title: localizations.updateModeOff,
                    subtitle: localizations.updateModeOffHint,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              localizations.updateManualHint,
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: OutlinedButton.icon(
                onPressed: () => updates.add(const UpdatesWebsiteRequested()),
                icon: const Icon(Icons.open_in_new, size: 18),
                label: Text(localizations.updateWebsite),
              ),
            ),
          ],
        );
      },
    );
  }
}
