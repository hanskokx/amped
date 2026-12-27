import "package:material_ui/material_ui.dart";

/// One tab of a [PlatformTabBar].
class PlatformTab extends Tab {
  const PlatformTab({
    this.enabled = true,
    super.text,
    super.child,
    super.height,
    super.key,
  });

  /// Whether the tab can be picked. A disabled one is faded.
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final tab = super.build(context);
    if (enabled) return tab;
    return Semantics(
      enabled: false,
      // The fade Material gives a disabled control.
      child: Opacity(opacity: 0.38, child: tab),
    );
  }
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
