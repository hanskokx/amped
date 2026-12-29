import "dart:async";

import "package:amped_backup/amped_backup.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_preferences/amped_preferences.dart";
import "package:material_ui/material_ui.dart";

import "../generated/general_preferences_localizations.dart";

/// The Backup and restore page of the Preferences dialog.
const PreferencesPage backupPage = PreferencesPage("backup");

GeneralPreferencesLocalizations _lookup(AppLocalizations localizations) =>
    lookupGeneralPreferencesLocalizations(
      Locale(localizations.localeName.split("_").first),
    );

/// The line under the page's header.
String backupPageHint(AppLocalizations localizations) =>
    _lookup(localizations).backupPageHint;

/// A few words on what the page holds, for a phone's section menu.
String backupPageSummary(AppLocalizations localizations) =>
    _lookup(localizations).backupPageSummary;

/// The page's groups: the skins a backup takes, then backing up and restoring.
List<PreferenceGroup> backupPreferences({
  required BackupSettings settings,
  required VoidCallback onBackUp,
  required VoidCallback onRestore,
  required AppLocalizations localizations,
}) {
  final l10n = _lookup(localizations);
  return [
    PreferenceGroup(
      id: "backupSkins",
      title: l10n.backupSkinsGroup,
      icon: Icons.palette_outlined,
      items: [
        PreferenceToggle(
          id: "allSkins",
          label: l10n.backupAllSkins,
          value: settings.allSkins,
          onChanged: (value) => unawaited(settings.setAllSkins(value: value)),
        ),
        PreferenceToggle(
          id: "currentSkin",
          label: l10n.backupCurrentSkin,
          // It is one of all of them.
          value: settings.allSkins || settings.currentSkin,
          onChanged: settings.allSkins
              ? null
              : (value) => unawaited(settings.setCurrentSkin(value: value)),
        ),
      ],
    ),
    PreferenceGroup(
      id: "backup",
      title: l10n.backupPageTitle,
      icon: Icons.settings_backup_restore,
      items: [
        PreferenceAction(
          id: "backUp",
          label: l10n.backupAction,
          subtitle: l10n.backupActionHint,
          icon: Icons.save_alt,
          onPressed: onBackUp,
        ),
        PreferenceAction(
          id: "restore",
          label: l10n.restoreBackupAction,
          subtitle: l10n.restoreBackupActionHint,
          icon: Icons.restore,
          onPressed: onRestore,
        ),
      ],
    ),
  ];
}

/// The spec of the Backup and restore page.
PreferencesPageSpec backupPageSpec({
  required BackupSettings settings,
  required VoidCallback onBackUp,
  required VoidCallback onRestore,
}) => PreferencesPageSpec(
  page: backupPage,
  title: (localizations) => _lookup(localizations).backupPageTitle,
  icon: Icons.settings_backup_restore,
  builder: (context, {required active}) {
    final localizations = AppLocalizations.of(context);
    final l10n = _lookup(localizations);
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) => PreferencesGroupsPage(
        icon: Icons.settings_backup_restore,
        title: l10n.backupPageTitle,
        hint: l10n.backupPageHint,
        groups: backupPreferences(
          settings: settings,
          onBackUp: onBackUp,
          onRestore: onRestore,
          localizations: localizations,
        ),
      ),
    );
  },
);
