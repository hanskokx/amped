import "dart:async";

import "package:amped_l10n/amped_l10n.dart";
import "package:material_ui/material_ui.dart";

import "../../../../app/app_updates.dart";

/// Preferences > Updates: what Amped does about new releases.
class UpdatePreferencesPage extends StatelessWidget {
  const UpdatePreferencesPage({required this.updates, super.key});

  final AppUpdates updates;

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return ListenableBuilder(
      listenable: updates,
      builder: (context, _) {
        final installs = updates.target != null;
        return ListView(
          padding: const EdgeInsets.all(12),
          children: [
            RadioGroup<UpdateMode>(
              // Where Amped can't install, automatic only notifies.
              groupValue: !installs && updates.mode == UpdateMode.automatic
                  ? UpdateMode.notify
                  : updates.mode,
              onChanged: (mode) {
                if (mode != null) unawaited(updates.setMode(mode));
              },
              child: Column(
                children: [
                  RadioListTile<UpdateMode>(
                    value: UpdateMode.automatic,
                    enabled: installs,
                    title: Text(localizations.updateModeAutomatic),
                    subtitle: Text(
                      installs
                          ? localizations.updateModeAutomaticHint
                          : localizations.updateModeAutomaticUnavailable,
                    ),
                  ),
                  RadioListTile<UpdateMode>(
                    value: UpdateMode.notify,
                    title: Text(localizations.updateModeNotify),
                    subtitle: Text(localizations.updateModeNotifyHint),
                  ),
                  RadioListTile<UpdateMode>(
                    value: UpdateMode.off,
                    title: Text(localizations.updateModeOff),
                    subtitle: Text(localizations.updateModeOffHint),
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
              child: OutlinedButton(
                onPressed: updates.openWebsite,
                child: Text(localizations.updateWebsite),
              ),
            ),
          ],
        );
      },
    );
  }
}
