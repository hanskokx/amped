import "package:amped_theme/amped_theme.dart";
import "package:fluent_ui/fluent_ui.dart" as fluent;
import "package:liquid_glass_widgets/liquid_glass_widgets.dart";
import "package:material_ui/material_ui.dart";
import "package:yaru/widgets.dart";

import "containers.dart";
import "icons.dart";
import "logged.dart";
import "platform_look.dart";

/// The surface a group of settings sits on.
class PlatformPanel extends StatelessWidget {
  const PlatformPanel({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      PlatformCard(margin: EdgeInsets.zero, child: child);
}

/// One page in a [PlatformSidebar].
class PlatformSidebarEntry {
  const PlatformSidebarEntry({
    required this.label,
    required this.selected,
    required this._onTap,
    this.icon,
    this.depth = 0,
    this.logName,
  });

  /// The fixed name its use is logged under; nothing is logged without one.
  final String? logName;
  final String label;
  final bool selected;

  /// Opens the page, logging [logName].
  VoidCallback get onTap => Logged.tap(logName, _onTap)!;

  /// What opens the page.
  final VoidCallback _onTap;
  final IconData? icon;

  /// How far below the top level the page sits.
  final int depth;
}

/// How far the sidebar's glass sits from the window's edges, and its corners
/// where the system draws it (macOS).
const double platformSidebarInset = 8;
const double platformSidebarRadius = 18;

/// The corners of Windows' controls, which its sidebar shares.
const double _fluentSidebarRadius = 4;

/// A window's background with a hole where the system's glass sits behind a
/// sidebar [width] wide, down the left side of [child], ending [bottom] short
/// of where it otherwise would.
class PlatformGlassBackdrop extends StatelessWidget {
  const PlatformGlassBackdrop({
    required this.width,
    required this.child,
    this.bottom = 0,
    super.key,
  });

  final double width;
  final double bottom;
  final Widget child;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _Backdrop(
      width,
      bottom,
      PlatformLookScope.of(context) == PlatformLook.fluent
          ? _fluentSidebarRadius
          : platformSidebarRadius,
      Theme.of(context).scaffoldBackgroundColor,
    ),
    child: child,
  );
}

class _Backdrop extends CustomPainter {
  const _Backdrop(this.width, this.bottom, this.radius, this.color);

  final double width;
  final double bottom;
  final double radius;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final glass = Rect.fromLTRB(
      platformSidebarInset,
      platformSidebarInset,
      width - platformSidebarInset,
      size.height - platformSidebarInset - bottom,
    );
    canvas.drawPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(Offset.zero & size)
        ..addRRect(
          RRect.fromRectAndRadius(
            glass,
            Radius.circular(radius),
          ),
        ),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_Backdrop old) =>
      old.width != width ||
      old.bottom != bottom ||
      old.radius != radius ||
      old.color != color;
}

/// A tree of pages down the side of a window.
class PlatformSidebar extends StatelessWidget {
  const PlatformSidebar({
    required this.entries,
    this.windowGlass = false,
    super.key,
  });

  final List<PlatformSidebarEntry> entries;

  /// Whether the window has the system's glass behind the sidebar, so it
  /// draws none of its own.
  final bool windowGlass;

  @override
  Widget build(BuildContext context) {
    final look = PlatformLookScope.of(context);
    final list = ListView(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      children: [for (final entry in entries) _SidebarRow(entry)],
    );
    if (look == PlatformLook.fluent && windowGlass) {
      return Padding(
        padding: const EdgeInsets.all(platformSidebarInset),
        child: list,
      );
    }
    if (look != PlatformLook.drawnGlass) return list;
    final rows = Material(type: MaterialType.transparency, child: list);
    return Padding(
      padding: const EdgeInsets.all(platformSidebarInset),
      child: windowGlass
          ? rows
          : GlassContainer.card(
              padding: EdgeInsets.zero,
              useOwnLayer: true,
              child: rows,
            ),
    );
  }
}

class _SidebarRow extends StatelessWidget {
  const _SidebarRow(this.entry);

  final PlatformSidebarEntry entry;

  @override
  Widget build(BuildContext context) {
    final look = PlatformLookScope.of(context);
    final colors = Theme.of(context).colorScheme;
    final inset = 12.0 + entry.depth * 16;
    final icon = entry.icon;
    final leading = icon == null
        ? null
        : Icon(platformIconFor(icon, look), size: 18);
    final title = Text(entry.label, maxLines: 1, softWrap: false);
    // Enough color to stand out, on glass or off it.
    final chosen = context.amped.accent.withValues(alpha: 0.36);
    return switch (look) {
      PlatformLook.fluent => Padding(
        padding: EdgeInsets.only(left: entry.depth * 8.0),
        child: fluent.ListTile.selectable(
          tileColor: entry.selected
              ? WidgetStateColor.resolveWith((_) => chosen)
              : null,
          selected: entry.selected,
          onSelectionChange: (_) => entry.onTap(),
          leading: leading,
          title: title,
        ),
      ),
      PlatformLook.yaru => Padding(
        padding: EdgeInsets.only(left: entry.depth * 8.0),
        // Yaru's tile reads the theme itself, not a ListTileTheme above it.
        child: Theme(
          data: Theme.of(context).copyWith(
            listTileTheme: Theme.of(
              context,
            ).listTileTheme.copyWith(selectedTileColor: chosen),
          ),
          child: YaruMasterTile(
            selected: entry.selected,
            onTap: entry.onTap,
            leading: leading,
            title: title,
          ),
        ),
      ),
      PlatformLook.amped ||
      PlatformLook.material ||
      PlatformLook.drawnGlass => ListTile(
        dense: true,
        visualDensity: look == PlatformLook.material
            ? VisualDensity.standard
            : null,
        shape: look == PlatformLook.material
            ? const StadiumBorder()
            : RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(
                  look == PlatformLook.drawnGlass ? 12 : 8,
                ),
              ),
        selected: entry.selected,
        selectedTileColor: look == PlatformLook.material
            ? colors.secondaryContainer
            : look == PlatformLook.drawnGlass
            ? chosen
            : null,
        contentPadding: EdgeInsets.only(left: inset, right: 8),
        leading: leading,
        horizontalTitleGap: 8,
        minLeadingWidth: 18,
        title: title,
        onTap: entry.onTap,
      ),
    };
  }
}
