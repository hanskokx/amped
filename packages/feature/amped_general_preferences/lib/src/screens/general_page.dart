import "package:amped_l10n/amped_l10n.dart";
import "package:amped_preferences/amped_preferences.dart";
import "package:amped_theme/amped_theme.dart";
import "package:material_ui/material_ui.dart";

import "../generated/general_preferences_localizations.dart";
import "../widgets/platform_comparison.dart";

/// The General page of the Preferences dialog.
const PreferencesPage generalPage = PreferencesPage("general");

/// The General page's groups: the theme, and its tint.
List<PreferenceGroup> generalPreferences({
  required AppearanceService appearance,
  required AppLocalizations localizations,
}) {
  final l10n = _lookup(localizations);
  return [
    PreferenceGroup(
      id: "appearance",
      title: l10n.appearanceGroup,
      icon: Icons.palette_outlined,
      items: [
        PreferenceSegmented<ThemeMode>(
          id: "themeMode",
          label: l10n.themeLabel,
          value: appearance.mode,
          values: ThemeMode.values,
          labelOf: (mode) => switch (mode) {
            ThemeMode.system => l10n.themeSystem,
            ThemeMode.light => l10n.themeLight,
            ThemeMode.dark => l10n.themeDark,
          },
          onChanged: appearance.setMode,
        ),
        PreferenceSwatches(
          id: "themeTint",
          label: l10n.tintLabel,
          value: appearance.tint.name,
          swatches: [
            for (final tint in AmpedTint.values)
              PreferenceSwatch(
                id: tint.name,
                color: tint.color,
                label: switch (tint) {
                  AmpedTint.violet => l10n.tintViolet,
                  AmpedTint.blue => l10n.tintBlue,
                  AmpedTint.teal => l10n.tintTeal,
                  AmpedTint.green => l10n.tintGreen,
                  AmpedTint.amber => l10n.tintAmber,
                  AmpedTint.orange => l10n.tintOrange,
                  AmpedTint.red => l10n.tintRed,
                  AmpedTint.pink => l10n.tintPink,
                  AmpedTint.graphite => l10n.tintGraphite,
                  AmpedTint.skin => l10n.tintSkin,
                },
              ),
          ],
          onChanged: (name) =>
              appearance.setTint(AmpedTint.values.byName(name)),
        ),
      ],
    ),
    PreferenceGroup(
      id: "platformPrototype",
      title: "Platform prototype",
      icon: Icons.devices_outlined,
      items: [
        PreferenceCustom(
          id: "platformComparison",
          label: "Platform prototype",
          builder: (_) => PlatformComparison(appearance: appearance),
        ),
      ],
    ),
  ];
}

GeneralPreferencesLocalizations _lookup(AppLocalizations localizations) =>
    lookupGeneralPreferencesLocalizations(
      Locale(localizations.localeName.split("_").first),
    );

/// The General page as the Preferences dialog lists it.
PreferencesPageSpec generalPageSpec({required AppearanceService appearance}) =>
    PreferencesPageSpec(
      page: generalPage,
      title: (localizations) => _lookup(localizations).generalPreferencesTitle,
      icon: Icons.tune,
      builder: (context, {required active}) =>
          _GeneralPage(appearance: appearance),
    );

class _GeneralPage extends StatelessWidget {
  const _GeneralPage({required this.appearance});

  final AppearanceService appearance;

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final l10n = _lookup(localizations);
    return ListenableBuilder(
      listenable: appearance,
      builder: (context, _) => PreferencesGroupsPage(
        icon: Icons.tune,
        title: l10n.generalPreferencesTitle,
        hint: l10n.generalPreferencesHint,
        groups: generalPreferences(
          appearance: appearance,
          localizations: localizations,
        ),
      ),
    );
  }
}
