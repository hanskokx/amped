import "package:amped_l10n/amped_l10n.dart";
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
      width: 200,
      child: ListenableBuilder(
        listenable: navigation,
        builder: (context, _) => ListView(
          // Room at the sides, so a chosen page's highlight is clear of the
          // edge, as the rows' highlights on the pages are.
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          children: [
            for (final spec in registry.pages)
              ListTile(
                dense: true,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                selected: spec.page == navigation.page,
                contentPadding: EdgeInsets.only(
                  left: 12.0 + registry.depthOf(spec.page) * 16,
                  right: 8,
                ),
                leading: spec.icon == null ? null : Icon(spec.icon, size: 18),
                horizontalTitleGap: 8,
                minLeadingWidth: 18,
                title: Text(spec.title(localizations)),
                onTap: () => navigation.select(spec.page),
              ),
          ],
        ),
      ),
    );
  }
}
