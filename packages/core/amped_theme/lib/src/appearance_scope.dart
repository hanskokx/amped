import "package:arcane_framework/arcane_framework.dart";
import "package:material_ui/material_ui.dart";

import "appearance.dart";

/// Hands [builder] the themes and mode of [appearance] for a `MaterialApp`,
/// and builds again when they change.
class AppearanceScope extends StatefulWidget {
  const AppearanceScope({
    required this.appearance,
    required this.builder,
    super.key,
  });

  final AppearanceService appearance;
  final Widget Function(
    BuildContext context,
    ThemeData light,
    ThemeData dark,
    ThemeMode mode,
  )
  builder;

  @override
  State<AppearanceScope> createState() => _AppearanceScopeState();
}

class _AppearanceScopeState extends State<AppearanceScope> {
  @override
  void initState() {
    super.initState();
    // After ArcaneApp's theme switcher, which follows the system on the
    // first build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.appearance.applyMode();
    });
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([
      widget.appearance,
      Arcane.theme.lightTheme,
      Arcane.theme.darkTheme,
    ]),
    builder: (context, _) => widget.builder(
      context,
      Arcane.theme.light,
      Arcane.theme.dark,
      widget.appearance.mode,
    ),
  );
}
