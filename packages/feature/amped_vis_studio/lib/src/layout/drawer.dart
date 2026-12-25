import "package:flutter/widgets.dart";

import "../model/controller.dart";
import "../theme/colors.dart";
import "../theme/icons.dart";
import "../ui/pressable.dart";
import "../ui/scope.dart";
import "studio_layout.dart" show SettingsBox, SoundBox;

/// The sound and the settings as a drawer, slid in from the left edge by a
/// tab, where the studio fills the window.
class PanelsDrawer extends StatefulWidget {
  const PanelsDrawer({super.key});

  static const double width = 360;

  /// How long the drawer takes to slide.
  static const Duration slide = Duration(milliseconds: 260);

  @override
  State<PanelsDrawer> createState() => _PanelsDrawerState();
}

class _PanelsDrawerState extends State<PanelsDrawer> {
  static const double width = PanelsDrawer.width;

  @override
  Widget build(BuildContext context) {
    final controller = StudioScope.of(context);
    final session = controller.active;
    final open = controller.drawerOpen;
    return AnimatedPositioned(
      duration: PanelsDrawer.slide,
      curve: Curves.ease,
      top: 8,
      bottom: 8,
      // Wide enough for the tab, which hangs off the drawer's edge.
      width: width + 46,
      left: open ? 8 : -width,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            width: width,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              padding: const EdgeInsets.all(10),
              // Leaving, the drawer is only an outline, so that the panels
              // on their way out of it, beneath it, show through.
              decoration: BoxDecoration(
                color: controller.expanded
                    ? context.amped.background
                    : context.amped.background.withValues(alpha: 0),
                border: Border.all(color: context.amped.drawerLine),
                borderRadius: BorderRadius.circular(16),
                boxShadow: controller.expanded
                    ? const [
                        BoxShadow(
                          color: Color(0x8C000000),
                          blurRadius: 32,
                          offset: Offset(8, 0),
                        ),
                      ]
                    : const [],
              ),
              child: ExcludeFocus(
                excluding: !open,
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Empty while the drawer slides shut after the panels have
                      // gone back to the page.
                      if (session != null && controller.expanded) ...[
                        if (controller.features.soundPanel) ...[
                          SoundBox(session),
                          const SizedBox(height: 12),
                        ],
                        SettingsBox(session),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: width - 1,
            top: 0,
            bottom: 0,
            width: 46,
            child: Center(
              child: _Tab(open: open, controller: controller),
            ),
          ),
        ],
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({required this.open, required this.controller});

  final bool open;
  final StudioController controller;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onPressed: () => controller.setDrawer(open: !open),
      semanticLabel: open
          ? "Hide the sound and settings"
          : "Show the sound and settings",
      toggled: open,
      builder: (context, state) => SizedBox(
        width: 46,
        height: 114,
        child: CustomPaint(
          painter: _TabPainter(
            palette: context.amped,
          ),
          child: Align(
            alignment: Alignment.centerLeft,
            child: SizedBox(
              width: 30,
              height: 84,
              child: Center(
                child: StudioIconView(
                  StudioIcon.sliders,
                  color: state.hovered || state.focused
                      ? context.amped.text
                      : context.amped.muted,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The tab's outline: it hangs off the drawer's edge, and where it meets the
/// edge its outline flares out, above and below, into the drawer's own, so
/// that the two read as one piece.
class _TabPainter extends CustomPainter {
  const _TabPainter({required this.palette});

  final AmpedPalette palette;

  @override
  void paint(Canvas canvas, Size size) {
    const flare = 15.0;
    const tabWidth = 30.0;
    const corner = 14.0;
    final middle = size.height / 2;
    final top = middle - 42;
    final bottom = middle + 42;
    final path = Path()
      ..moveTo(0, top - flare)
      ..arcTo(
        Rect.fromCircle(center: Offset(flare, top - flare), radius: flare),
        3.141592653589793,
        -1.5707963267948966,
        false,
      )
      ..lineTo(tabWidth - corner, top)
      ..arcToPoint(
        Offset(tabWidth, top + corner),
        radius: const Radius.circular(corner),
      )
      ..lineTo(tabWidth, bottom - corner)
      ..arcToPoint(
        Offset(tabWidth - corner, bottom),
        radius: const Radius.circular(corner),
      )
      ..lineTo(flare, bottom)
      ..arcTo(
        Rect.fromCircle(center: Offset(flare, bottom + flare), radius: flare),
        -1.5707963267948966,
        -1.5707963267948966,
        false,
      );
    final fill = Path.from(path)
      ..lineTo(-1, bottom + flare)
      ..lineTo(-1, top - flare)
      ..close();
    canvas
      ..drawPath(fill, Paint()..color = palette.background)
      ..drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = palette.drawerLine,
      );
  }

  @override
  bool shouldRepaint(_TabPainter old) => old.palette != palette;
}
