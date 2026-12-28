import "package:amped_l10n/amped_l10n.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_shared_ui/amped_shared_ui.dart";
import "package:material_ui/material_ui.dart";
import "package:url_launcher/url_launcher.dart";

import "../preferences_navigation.dart";
import "../preferences_registry.dart";

/// The page tree on the left of the Preferences dialog.
class PreferencesSidebar extends StatelessWidget {
  const PreferencesSidebar({
    required this.navigation,
    required this.registry,
    this.windowGlass = false,
    this.offersCoffee = false,
    super.key,
  });

  static const double width = 220;

  /// What the coffee button and the gap under it take from the bottom.
  static const double coffeeHeight = _buttonHeight + platformSidebarInset;

  static const double _buttonHeight = 48;

  /// Whether the Buy Me a Coffee button shows under the tree.
  final bool offersCoffee;

  /// See [PlatformSidebar.windowGlass].
  final bool windowGlass;

  final PreferencesNavigation navigation;
  final PreferencesRegistry registry;

  @override
  Widget build(BuildContext context) {
    final AppLocalizations localizations = AppLocalizations.of(context);
    final Widget tree = ListenableBuilder(
      listenable: navigation,
      builder: (context, _) => PlatformSidebar(
        windowGlass: windowGlass,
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
    );
    return SizedBox(
      width: width,
      child: offersCoffee
          ? Column(
              children: [
                Expanded(child: tree),
                SizedBox(
                  height: coffeeHeight,
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: BuyMeACoffeeButton(
                      height: _buttonHeight,
                      onPressed: () => launchUrl(
                        buyMeACoffeeUrl,
                        mode: LaunchMode.externalApplication,
                      ),
                    ),
                  ),
                ),
              ],
            )
          : tree,
    );
  }
}
