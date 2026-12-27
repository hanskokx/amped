import "dart:async";

import "package:amped_l10n/amped_l10n.dart";
import "package:amped_preferences/amped_preferences.dart";
import "package:amped_theme/amped_theme.dart";
import "package:material_ui/material_ui.dart";
import "package:url_launcher/url_launcher.dart";

import "../generated/general_preferences_localizations.dart";

/// The Studio page of the Preferences dialog.
const PreferencesPage studioPage = PreferencesPage("studio");

/// The Studio page's groups: the studios' brightness, and the code editor's
/// theme for each. [open] shows a theme's page.
List<PreferenceGroup> studioPreferences({
  required StudioSettings settings,
  required AppLocalizations localizations,
  ValueChanged<Uri>? open,
}) {
  final l10n = _lookup(localizations);
  PreferenceChoice<String> themes(Brightness brightness) {
    final found = settings.themes(brightness);
    return PreferenceChoice<String>(
      id: "${brightness.name}Theme",
      label: brightness == Brightness.light
          ? l10n.studioLightTheme
          : l10n.studioDarkTheme,
      value: settings.themeId(brightness),
      values: [EditorTheme.amped, for (final theme in found) theme.id],
      labelOf: (id) =>
          found.where((theme) => theme.id == id).firstOrNull?.name ??
          l10n.studioAmpedTheme,
      onChanged: (id) => unawaited(settings.setTheme(brightness, id)),
    );
  }

  // The themes in use that someone else made.
  final credited = {
    for (final brightness in Brightness.values) ?settings.themeFor(brightness),
  }.where((theme) => theme.credit != null);

  return [
    PreferenceGroup(
      id: "studioAppearance",
      title: l10n.appearanceGroup,
      icon: Icons.brightness_6_outlined,
      items: [
        PreferenceSegmented<ThemeMode>(
          id: "studioBrightness",
          label: l10n.studioBrightness,
          value: settings.brightness,
          values: ThemeMode.values,
          labelOf: (mode) => switch (mode) {
            ThemeMode.system => l10n.studioMatchAmped,
            ThemeMode.light => l10n.themeLight,
            ThemeMode.dark => l10n.themeDark,
          },
          onChanged: (mode) => unawaited(settings.setBrightness(mode)),
        ),
      ],
    ),
    PreferenceGroup(
      id: "studioEditor",
      title: l10n.studioEditorThemes,
      icon: Icons.code,
      items: [
        themes(Brightness.light),
        themes(Brightness.dark),
        for (final theme in credited)
          PreferenceAction(
            id: "credit-${theme.id}",
            label: l10n.studioThemeCredit(theme.name, theme.credit!),
            icon: Icons.open_in_new,
            onPressed: () => (open ?? _launch)(Uri.parse(theme.link!)),
          ),
      ],
    ),
  ];
}

void _launch(Uri uri) =>
    unawaited(launchUrl(uri, mode: LaunchMode.externalApplication));

GeneralPreferencesLocalizations _lookup(AppLocalizations localizations) =>
    lookupGeneralPreferencesLocalizations(
      Locale(localizations.localeName.split("_").first),
    );

/// The Studio page as the Preferences dialog lists it.
PreferencesPageSpec studioPageSpec({
  required StudioSettings settings,
  ValueChanged<Uri>? open,
}) => PreferencesPageSpec(
  page: studioPage,
  title: (localizations) => _lookup(localizations).studioPreferencesTitle,
  icon: Icons.code,
  builder: (context, {required active}) {
    final localizations = AppLocalizations.of(context);
    final l10n = _lookup(localizations);
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) => PreferencesGroupsPage(
        icon: Icons.code,
        title: l10n.studioPreferencesTitle,
        hint: l10n.studioPreferencesHint,
        groups: studioPreferences(
          settings: settings,
          localizations: localizations,
          open: open,
        ),
      ),
    );
  },
);
