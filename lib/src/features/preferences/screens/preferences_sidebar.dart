import "package:amped_l10n/amped_l10n.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:material_ui/material_ui.dart";

import "../preferences_navigation.dart";
import "../preferences_registry.dart";

/// The page tree on the left of the Preferences dialog.
class PreferencesSidebar extends StatelessWidget {
  const PreferencesSidebar({
    required this.navigation,
    required this.registry,
    super.key,
  });

  final PreferencesNavigation navigation;
  final PreferencesRegistry registry;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations localizations = AppLocalizations.of(context);
    return SizedBox(
      width: 220,
      child: ListenableBuilder(
        listenable: navigation,
        builder: (context, _) => PlatformSidebar(
          entries: [
            for (final spec in registry.pages)
              PlatformSidebarEntry(
                label: spec.title(localizations),
                icon: spec.icon,
                depth: registry.depthOf(spec.page),
                selected: spec.page == navigation.page,
                onTap: () => navigation.select(spec.page),
              ),
          ],
        ),
      ),
    );
  }
}
