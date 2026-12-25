import "package:amped_theme/amped_theme.dart";
import "package:material_ui/material_ui.dart";

/// The heading line of a panel: the [title], with [actions] across from it.
class PanelHeader extends StatelessWidget {
  const PanelHeader({
    required this.title,
    this.actions = const [],
    super.key,
  });

  final String title;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 4, 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: AmpedText.rem(
                0.95,
                weight: FontWeight.w700,
                height: 1.2,
                color: context.amped.text,
              ),
            ),
          ),
          ...actions,
        ],
      ),
    );
  }
}
