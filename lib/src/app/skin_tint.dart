import "package:amped_classic_skin/amped_classic_skin.dart" show PlEditConfig;
import "package:amped_skin/amped_skin.dart" show baseSkinName;
import "package:amped_theme/amped_theme.dart";
import "package:material_ui/material_ui.dart";

/// The accent the app's theme takes under "Match skin": a modern skin's, else
/// the one from a classic skin's artwork, else its selection color. The base
/// skin has none of its own.
Color? skinTintAccent({
  required String skinName,
  required PlEditConfig colors,
  Color? modernAccent,
  Color? artworkAccent,
}) => skinName == baseSkinName
    ? null
    : modernAccent ?? artworkAccent ?? colors.selectedBg;

/// The color the app's text takes under "Match skin": what the skin's lists are
/// written in. The base skin has none of its own.
Color? skinTintText({
  required String skinName,
  required PlEditConfig colors,
}) => skinName == baseSkinName ? null : colors.normal;

/// Keeps [appearance] told of the current skin's colors, and of the saved
/// theme mode once the app is up.
class SkinTintSync extends StatefulWidget {
  const SkinTintSync({
    required this.appearance,
    required this.listenables,
    required this.accent,
    required this.text,
    required this.child,
    super.key,
  });

  final AppearanceService appearance;

  /// What says the accent may have changed. Read again after every change,
  /// since a new skin brings color themes of its own.
  final List<Listenable?> Function() listenables;

  final Color? Function() accent;

  /// The color the skin's lists are written in.
  final Color? Function() text;
  final Widget child;

  @override
  State<SkinTintSync> createState() => _SkinTintSyncState();
}

class _SkinTintSyncState extends State<SkinTintSync> {
  Listenable? _listening;

  @override
  void initState() {
    super.initState();
    _listen();
    // After the first frame: the themes it changes may be building.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      widget.appearance.applyMode();
      _sync();
    });
  }

  @override
  void dispose() {
    _listening?.removeListener(_changed);
    super.dispose();
  }

  void _listen() {
    _listening?.removeListener(_changed);
    _listening = Listenable.merge(widget.listenables())..addListener(_changed);
  }

  void _changed() {
    _listen();
    _sync();
  }

  void _sync() => widget.appearance.setSkinColors(
    accent: widget.accent(),
    text: widget.text(),
  );

  @override
  Widget build(BuildContext context) => widget.child;
}
