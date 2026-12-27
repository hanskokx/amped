import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:material_ui/material_ui.dart";

/// Keeps what a list's tiles paint (the hover and selection highlights, which
/// go on the nearest [Material]) inside the list, not over what is beside or
/// below it.
class InkClip extends StatelessWidget {
  const InkClip({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return PlatformMaterial(
      type: MaterialType.transparency,
      clipBehavior: Clip.hardEdge,
      child: child,
    );
  }
}
