import "package:material_ui/material_ui.dart";

/// One tab of a [PlatformTabBar].
class PlatformTab extends Tab {
  const PlatformTab({super.text, super.child, super.height, super.key});
}

/// Keeps the tabs and the pages below it on the same one.
class PlatformTabController extends DefaultTabController {
  const PlatformTabController({
    required super.length,
    required super.child,
    super.key,
  });
}

/// The pages of the tabs.
class PlatformTabView extends TabBarView {
  const PlatformTabView({
    required super.children,
    super.controller,
    super.physics,
    super.key,
  });
}
