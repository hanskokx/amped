import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:material_ui/material_ui.dart";
import "package:window_dock/window_dock.dart";

import "../features/preferences/preferences_navigation.dart";
import "../features/preferences/preferences_registry.dart";
import "../features/preferences/screens/preferences_layout.dart";
import "../features/preferences/screens/preferences_sidebar.dart";

/// The Preferences dialog: the registered pages in a tree, and the one chosen.
/// It knows nothing of the shell; its caller hands it the navigation and the
/// registry, which is how the desktop dialog and a wide mobile screen share it.
class PreferencesScreen extends StatelessWidget {
  const PreferencesScreen({
    required this.navigation,
    required this.registry,
    this.offersCoffee = false,
    super.key,
  });

  final PreferencesNavigation navigation;
  final PreferencesRegistry registry;

  /// Whether the sidebar ends in the Buy Me a Coffee button. A phone leaves
  /// it to the main menu.
  final bool offersCoffee;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: navigation,
      builder: (context, _) {
        final page = navigation.page;
        return PlatformLookPreview(
          child: Builder(
            builder: (context) {
              // The window has the system's glass behind the sidebar.
              final look = PlatformLookScope.of(context);
              final glass =
                  hasSidebarGlass() &&
                  (look == PlatformLook.drawnGlass ||
                      look == PlatformLook.fluent);
              final layout = PreferencesLayout(
                divided: !glass,
                sidebar: PreferencesSidebar(
                  navigation: navigation,
                  registry: registry,
                  windowGlass: glass,
                  offersCoffee: offersCoffee,
                ),
                // Pages are mounted on their first visit, then kept alive by
                // the IndexedStack, so switching back doesn't rebuild them.
                page: IndexedStack(
                  index: registry.indexOf(page),
                  children: [
                    for (final spec in registry.pages)
                      if (navigation.hasVisited(spec.page))
                        KeyedSubtree(
                          key: ValueKey(spec.page),
                          child: spec.builder(
                            context,
                            active: page == spec.page,
                          ),
                        )
                      else
                        const SizedBox.shrink(),
                  ],
                ),
              );
              return glass
                  ? PlatformGlassBackdrop(
                      width: PreferencesSidebar.width,
                      bottom: offersCoffee
                          ? PreferencesSidebar.coffeeHeight
                          : 0,
                      child: layout,
                    )
                  // The window is see-through where it can have glass, so a
                  // style without any paints all of it.
                  : hasSidebarGlass()
                  ? ColoredBox(
                      key: const Key("preferences-background"),
                      color: Theme.of(context).scaffoldBackgroundColor,
                      child: layout,
                    )
                  : layout;
            },
          ),
        );
      },
    );
  }
}
