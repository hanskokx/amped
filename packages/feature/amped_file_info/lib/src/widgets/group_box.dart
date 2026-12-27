import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:material_ui/material_ui.dart";

/// An outlined box with its name on the frame, as the classic dialog groups
/// its controls.
class GroupBox extends StatelessWidget {
  const GroupBox({required this.label, required this.child, super.key});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => PlatformInputDecorator(
    decoration: InputDecoration(
      labelText: label,
      border: const OutlineInputBorder(),
      contentPadding: const EdgeInsets.fromLTRB(8, 12, 8, 8),
    ),
    child: child,
  );
}
