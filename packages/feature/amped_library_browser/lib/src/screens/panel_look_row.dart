import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:material_ui/material_ui.dart";

import "library_view_columns.dart";

/// How one of the Media Library's panels is drawn: its name, and a small
/// drawing of each look to pick from.
class PanelLookRow extends StatelessWidget {
  const PanelLookRow({
    required this.panel,
    required this.label,
    required this.icon,
    required this.value,
    required this.nameOf,
    required this.onChanged,
    super.key,
  });

  /// The panel's key, which tells its buttons from the other rows'.
  final String panel;
  final String label;
  final IconData icon;
  final PanelLook value;
  final String Function(PanelLook look) nameOf;
  final ValueChanged<PanelLook> onChanged;

  @override
  Widget build(BuildContext context) => PlatformListTile(
    dense: true,
    leading: PlatformGlyph(icon),
    title: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
    trailing: Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 6,
      children: [
        for (final look in PanelLook.values)
          _LookButton(
            key: ValueKey(("panelLook", panel, look.name)),
            look: look,
            name: nameOf(look),
            picked: look == value,
            onTap: () => onChanged(look),
          ),
      ],
    ),
  );
}

class _LookButton extends StatelessWidget {
  const _LookButton({
    required this.look,
    required this.name,
    required this.picked,
    required this.onTap,
    super.key,
  });

  final PanelLook look;
  final String name;
  final bool picked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(6);
    return Semantics(
      button: true,
      selected: picked,
      inMutuallyExclusiveGroup: true,
      label: name,
      excludeSemantics: true,
      onTap: onTap,
      child: PlatformTooltip(
        message: name,
        child: PlatformMaterial(
          color: picked
              ? colors.primary.withValues(alpha: 0.22)
              : Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: radius,
            side: BorderSide(
              color: picked ? colors.primary : colors.outlineVariant,
            ),
          ),
          child: PlatformInkWell(
            borderRadius: radius,
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(5),
              child: CustomPaint(
                size: const Size(26, 18),
                painter: _LookPainter(
                  look,
                  picked ? colors.primary : colors.onSurfaceVariant,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A list's lines, a list's lines each after a cover, or a grid of covers.
class _LookPainter extends CustomPainter {
  const _LookPainter(this.look, this.color);

  final PanelLook look;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    void box(double left, double top, double width, double height) =>
        canvas.drawRRect(
          RRect.fromLTRBR(
            left,
            top,
            left + width,
            top + height,
            const Radius.circular(1),
          ),
          paint,
        );
    switch (look) {
      case PanelLook.list:
        for (final top in [1.0, 6.0, 11.0, 16.0]) {
          box(0, top, size.width, 1.5);
        }
      case PanelLook.listCovers:
        for (final top in [0.0, 6.5, 13.0]) {
          box(0, top, 5, 5);
          box(8, top + 1.75, size.width - 8, 1.5);
        }
      case PanelLook.covers:
        for (final top in [0.0, 10.0]) {
          for (final left in [0.0, 9.0, 18.0]) {
            box(left, top, 8, 8);
          }
        }
    }
  }

  @override
  bool shouldRepaint(_LookPainter old) =>
      look != old.look || color != old.color;
}
