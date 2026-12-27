import "dart:async";

import "package:amped_l10n/amped_l10n.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_preferences/amped_preferences.dart";
import "package:amped_theme/amped_theme.dart";
import "package:flutter/foundation.dart";
import "package:material_ui/material_ui.dart";

import "../generated/general_preferences_localizations.dart";
import "../widgets/tint_color_dialog.dart";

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
        PreferenceThemeModes(
          id: "themeMode",
          label: l10n.themeLabel,
          value: appearance.mode,
          labelOf: (mode) => switch (mode) {
            ThemeMode.system => l10n.themeSystem,
            ThemeMode.light => l10n.themeLight,
            ThemeMode.dark => l10n.themeDark,
          },
          onChanged: appearance.setMode,
        ),
        PreferenceChoice<TintSource>(
          id: "tintSource",
          label: l10n.tintLabel,
          value: appearance.source,
          values: [
            TintSource.skin,
            // iOS has no accent color of the system's to match.
            if (defaultTargetPlatform != TargetPlatform.iOS) TintSource.system,
            TintSource.own,
          ],
          labelOf: (source) => switch (source) {
            TintSource.skin => l10n.tintSkin,
            TintSource.system => l10n.tintSystem,
            TintSource.own => l10n.tintOwn,
          },
          subtitleOf: (source) => switch (source) {
            TintSource.skin => l10n.tintSkinHint,
            TintSource.system => l10n.tintSystemHint,
            TintSource.own => l10n.tintOwnHint,
          },
          onChanged: appearance.setSource,
        ),
        if (appearance.source == TintSource.own)
          PreferenceSwatches(
            id: "themeTint",
            label: l10n.tintColors,
            value: appearance.tint.name,
            swatches: [
              for (final tint in AmpedTint.values.where((t) => t.color != null))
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
                    AmpedTint.custom => l10n.tintCustom,
                    AmpedTint.skin => l10n.tintSkin,
                    AmpedTint.system => l10n.tintSystem,
                  },
                ),
              PreferenceSwatch(
                id: AmpedTint.custom.name,
                label: l10n.tintCustom,
                color: appearance.customColor,
                onPick: (context) =>
                    unawaited(_chooseColor(context, appearance, l10n)),
              ),
            ],
            onChanged: (name) =>
                appearance.setTint(AmpedTint.values.byName(name)),
          ),
      ],
    ),
  ];
}

/// Asks for a color of the user's own, and tints with it.
Future<void> _chooseColor(
  BuildContext context,
  AppearanceService appearance,
  GeneralPreferencesLocalizations l10n,
) async {
  // A DialogRoute, not showDialog: with windowing on, showDialog opens a
  // native window that macOS leaves at 0x0, an invisible modal.
  final color = await Navigator.of(context).push(
    DialogRoute<Color>(
      context: context,
      builder: platformDialogBuilder(
        context,
        (context) => TintColorDialog(initial: appearance.color, l10n: l10n),
      ),
    ),
  );
  if (color != null) appearance.setCustomColor(color);
}

GeneralPreferencesLocalizations _lookup(AppLocalizations localizations) =>
    lookupGeneralPreferencesLocalizations(
      Locale(localizations.localeName.split("_").first),
    );

/// The General page as the Preferences dialog lists it. [more] are the
/// groups the app puts after the page's own, rebuilt on [moreChanges] and
/// [moreListenable].
PreferencesPageSpec generalPageSpec({
  required AppearanceService appearance,
  List<PreferenceGroup> Function(AppLocalizations localizations)? more,
  Stream<Object?>? moreChanges,
  Listenable? moreListenable,
}) => PreferencesPageSpec(
  page: generalPage,
  title: (localizations) => _lookup(localizations).generalPreferencesTitle,
  icon: Icons.tune,
  builder: (context, {required active}) => StreamBuilder<Object?>(
    stream: moreChanges,
    builder: (context, _) => _GeneralPage(
      appearance: appearance,
      more: more,
      moreListenable: moreListenable,
    ),
  ),
);

class _GeneralPage extends StatelessWidget {
  const _GeneralPage({
    required this.appearance,
    this.more,
    this.moreListenable,
  });

  final AppearanceService appearance;
  final List<PreferenceGroup> Function(AppLocalizations localizations)? more;
  final Listenable? moreListenable;

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final l10n = _lookup(localizations);
    return ListenableBuilder(
      listenable: Listenable.merge([appearance, moreListenable]),
      builder: (context, _) => PreferencesGroupsPage(
        icon: Icons.tune,
        title: l10n.generalPreferencesTitle,
        hint: l10n.generalPreferencesHint,
        groups: [
          ...generalPreferences(
            appearance: appearance,
            localizations: localizations,
          ),
          ...?more?.call(localizations),
        ],
      ),
    );
  }
}
