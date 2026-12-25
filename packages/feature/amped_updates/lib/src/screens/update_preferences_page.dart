import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_preferences/amped_preferences.dart";
import "package:flutter_bloc/flutter_bloc.dart";
import "package:material_ui/material_ui.dart";

import "../bloc/updates_bloc.dart";
import "../generated/updates_localizations.dart";
import "../install_target.dart";

/// The Updates page of the Preferences dialog.
const PreferencesPage updatesPreferences = PreferencesPage("updates");

/// The Updates page as the Preferences dialog lists it.
PreferencesPageSpec updatePreferencesPageSpec({
  required UpdatesBloc updates,
}) => PreferencesPageSpec(
  page: updatesPreferences,
  title: (localizations) => lookupUpdatesLocalizations(
    Locale(localizations.localeName.split("_").first),
  ).updatePreferences,
  icon: Icons.system_update_alt,
  builder: (context, {required active}) =>
      UpdatePreferencesPage(updates: updates),
);

/// Preferences > Updates: what Amped does about new releases.
class UpdatePreferencesPage extends StatelessWidget {
  const UpdatePreferencesPage({required this.updates, super.key});

  final UpdatesBloc updates;

  @override
  Widget build(BuildContext context) {
    return Localizations.override(
      context: context,
      delegates: const [UpdatesLocalizations.delegate],
      child: Builder(
        builder: (context) {
          final localizations = UpdatesLocalizations.of(context);
          final theme = Theme.of(context);
          return BlocBuilder<UpdatesBloc, UpdatesState>(
            bloc: updates,
            builder: (context, state) {
              final installs = state.target != null;
              // Where Amped can't install, automatic only notifies.
              final shown = !installs && state.mode == UpdateMode.automatic
                  ? UpdateMode.notify
                  : state.mode;
              return PreferencesList(
                children: [
                  PreferencesPageHeader(
                    icon: Icons.system_update_alt,
                    text: localizations.updatePreferences,
                    hint: localizations.updatePreferencesHint,
                  ),
                  const SizedBox(height: 12),
                  PreferencesGroup(
                    icon: Icons.system_update_alt,
                    title: localizations.updateChecksSection,
                    child: Column(
                      children: [
                        RadioGroup<UpdateMode>(
                          groupValue: shown,
                          onChanged: (mode) {
                            if (mode != null)
                              updates.add(UpdatesModeChanged(mode));
                          },
                          child: Column(
                            children: [
                              PlatformRadioListTile<UpdateMode>(
                                contentPadding: _optionPadding,
                                value: UpdateMode.automatic,
                                enabled: installs,
                                secondary: const PlatformGlyph(Icons.autorenew),
                                title: Text(localizations.updateModeAutomatic),
                                subtitle: Text(
                                  installs
                                      ? _automaticHint(
                                          localizations,
                                          state.target,
                                        )
                                      : localizations
                                            .updateModeAutomaticUnavailable,
                                ),
                              ),
                              PlatformRadioListTile<UpdateMode>(
                                contentPadding: _optionPadding,
                                value: UpdateMode.notify,
                                secondary: const PlatformGlyph(
                                  Icons.notifications_active_outlined,
                                ),
                                title: Text(localizations.updateModeNotify),
                                subtitle: Text(
                                  localizations.updateModeNotifyHint,
                                ),
                              ),
                              PlatformRadioListTile<UpdateMode>(
                                contentPadding: _optionPadding,
                                value: UpdateMode.off,
                                secondary: const PlatformGlyph(Icons.block),
                                title: Text(localizations.updateModeOff),
                                subtitle: Text(localizations.updateModeOffHint),
                              ),
                            ],
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                localizations.updateManualHint,
                                style: theme.textTheme.bodySmall,
                              ),
                              const SizedBox(height: 8),
                              Align(
                                alignment: AlignmentDirectional.centerStart,
                                child: PlatformOutlinedButton.icon(
                                  onPressed: () => updates.add(
                                    const UpdatesWebsiteRequested(),
                                  ),
                                  icon: const PlatformGlyph(
                                    Icons.open_in_new,
                                    size: 18,
                                  ),
                                  label: Text(localizations.updateWebsite),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

/// What updating automatically does with [target].
String _automaticHint(
  UpdatesLocalizations localizations,
  InstallTarget? target,
) => target?.kind == InstallKind.androidApk
    ? localizations.updateModeAutomaticHintAndroid
    : localizations.updateModeAutomaticHint;

/// Room between a card's edge and its options.
const _optionPadding = EdgeInsets.symmetric(horizontal: 24);
