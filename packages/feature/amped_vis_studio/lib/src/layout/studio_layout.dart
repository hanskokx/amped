import "dart:math";

import "package:flutter/services.dart";
import "package:flutter/widgets.dart";

import "../editor/editor_pane.dart";
import "../model/controller.dart";
import "../model/session.dart";
import "../panels/preview_pane.dart";
import "../panels/settings_panel.dart";
import "../panels/sound_panel.dart";
import "../theme/colors.dart";
import "../ui/dialogs.dart";
import "../ui/height_report.dart";
import "../ui/scope.dart";
import "../ui/tab_bar.dart";
import "drawer.dart";
import "morph.dart";

/// The editor beside the preview and its panels, or all three stacked on a
/// narrow screen, or the studio filling the window.
class StudioLayout extends StatelessWidget {
  const StudioLayout({required this.viewport, super.key});

  /// What of the view is in front of the user.
  final Rect? viewport;

  @override
  Widget build(BuildContext context) {
    final controller = StudioScope.of(context);
    final session = controller.active;
    return LayoutBuilder(
      builder: (context, box) {
        // Leaving the full window, the studio lays itself out where the page
        // will put it, so that nothing moves when the page takes it back.
        final resting = controller.drawerLeaving && !controller.expanded
            ? controller.backend.restingRect
            : null;
        final wide =
            (resting?.width ?? box.maxWidth) > controller.backend.narrowBelow;
        controller.wide = wide;
        final fill = controller.expanded && wide && box.hasBoundedHeight;
        final header = Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (controller.features.tabs) const StudioTabBar(),
            const StudioBanners(),
          ],
        );
        if (session == null) return header;
        final Widget layout;
        if (fill) {
          layout = Padding(
            padding: const EdgeInsets.symmetric(horizontal: 37, vertical: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                header,
                Expanded(
                  child: _Expanded(
                    session: session,
                    controller: controller,
                  ),
                ),
              ],
            ),
          );
        } else {
          final height = viewport?.height ?? box.maxHeight;
          final flow = Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              header,
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: wide
                    ? _SideBySide(
                        session: session,
                        viewport: viewport,
                        height: height,
                      )
                    : _Stacked(session: session, height: height),
              ),
            ],
          );
          layout = SingleChildScrollView(
            child: HeightReport(
              onHeight: controller.backend.contentHeightChanged,
              child: flow,
            ),
          );
        }
        if (resting == null || fill) return layout;
        return Stack(
          children: [
            Positioned(
              left: resting.left,
              top: resting.top,
              width: resting.width,
              child: layout,
            ),
          ],
        );
      },
    );
  }
}

class _Expanded extends StatelessWidget {
  const _Expanded({required this.session, required this.controller});

  final StudioSession session;
  final StudioController controller;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: LayoutBuilder(
        builder: (context, box) {
          final room = max(0.0, box.maxWidth - 10);
          final editor = room * controller.editorShare;
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: editor,
                child: _EditorBox(session),
              ),
              _Splitter(controller: controller, width: room),
              Expanded(
                child: _PreviewBox(session, fill: true),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _SideBySide extends StatefulWidget {
  const _SideBySide({
    required this.session,
    required this.viewport,
    required this.height,
  });

  final StudioSession session;
  final Rect? viewport;
  final double height;

  @override
  State<_SideBySide> createState() => _SideBySideState();
}

class _SideBySideState extends State<_SideBySide> {
  final GlobalKey _column = GlobalKey();

  /// Where the editor sticks: 12 pixels under the top of what is in front of
  /// the user, but within the column.
  double _offset(double editorHeight) {
    final box = _column.currentContext?.findRenderObject();
    final view = widget.viewport;
    if (box is! RenderBox || !box.hasSize || view == null) return 0;
    final top = box.localToGlobal(Offset.zero).dy;
    final room = box.size.height - editorHeight;
    return (view.top + 12 - top).clamp(0.0, max(0.0, room));
  }

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    final editorHeight = max(420.0, widget.height - 24);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: SizedBox(
            key: _column,
            height: null,
            child: _Anchored(
              height: editorHeight,
              offset: _offset(editorHeight),
              child: _EditorBox(session),
            ),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              _PreviewBox(session, fill: false),
              _PanelsRow(session: session),
            ],
          ),
        ),
      ],
    );
  }
}

/// Puts [child] at [offset] from the top of the room it is given, [height]
/// tall, and takes as much height as the row gives it.
class _Anchored extends StatelessWidget {
  const _Anchored({
    required this.child,
    required this.height,
    required this.offset,
  });

  final Widget child;
  final double height;
  final double offset;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) => Padding(
        padding: EdgeInsets.only(top: offset),
        child: SizedBox(height: height, child: child),
      ),
    );
  }
}

class _Stacked extends StatelessWidget {
  const _Stacked({required this.session, required this.height});

  final StudioSession session;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        _PreviewBox(session, fill: false),
        SizedBox(
          height: max(360.0, height * 0.7),
          child: _EditorBox(session),
        ),
        const SizedBox(height: 16),
        if (StudioScope.of(context).features.soundPanel) ...[
          SoundBox(session),
          const SizedBox(height: 12),
        ],
        SettingsBox(session),
      ],
    );
  }
}

/// The sound and the settings side by side where there is room for both.
class _PanelsRow extends StatelessWidget {
  const _PanelsRow({required this.session});

  final StudioSession session;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final settings = SettingsBox(session);
        if (!StudioScope.of(context).features.soundPanel) return settings;
        if (box.maxWidth < 2 * 260 + 12) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SoundBox(session),
              const SizedBox(height: 12),
              settings,
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: SoundBox(session)),
            const SizedBox(width: 12),
            Expanded(child: settings),
          ],
        );
      },
    );
  }
}

/// The divider between the editor and the preview, dragged or moved with the
/// arrow keys to give one more room and the other less.
class _Splitter extends StatefulWidget {
  const _Splitter({required this.controller, required this.width});

  final StudioController controller;
  final double width;

  @override
  State<_Splitter> createState() => _SplitterState();
}

class _SplitterState extends State<_Splitter> {
  bool _lit = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    return Focus(
      onFocusChange: (on) => setState(() => _focused = on),
      onKeyEvent: (node, event) {
        if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
          return KeyEventResult.ignored;
        }
        if (event.logicalKey == LogicalKeyboardKey.arrowLeft) {
          controller.setEditorShare(controller.editorShare - 0.03);
          return KeyEventResult.handled;
        }
        if (event.logicalKey == LogicalKeyboardKey.arrowRight) {
          controller.setEditorShare(controller.editorShare + 0.03);
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: Semantics(
        label: "Resize the editor and the preview",
        child: MouseRegion(
          cursor: SystemMouseCursors.resizeColumn,
          onEnter: (_) => setState(() => _lit = true),
          onExit: (_) => setState(() => _lit = false),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onHorizontalDragUpdate: (d) => controller.setEditorShare(
              controller.editorShare + d.delta.dx / widget.width,
            ),
            child: SizedBox(
              width: 10,
              child: CustomPaint(
                painter: _SplitterPainter(lit: _lit || _focused),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SplitterPainter extends CustomPainter {
  const _SplitterPainter({required this.lit});

  final bool lit;

  @override
  void paint(Canvas canvas, Size size) {
    if (lit) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Offset.zero & size,
          const Radius.circular(5),
        ),
        Paint()..color = AmpedColors.accent.withValues(alpha: 0.45),
      );
    }
    final dot = Paint()..color = lit ? AmpedColors.text : AmpedColors.muted;
    final center = size.center(Offset.zero);
    for (var column = 0; column < 2; column++) {
      for (var row = 0; row < 4; row++) {
        canvas.drawCircle(
          center + Offset((column - 0.5) * 4, (row - 1.5) * 6),
          1,
          dot,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_SplitterPainter old) => old.lit != lit;
}

/// The drawer is part of the expanded layout.
class ExpandedDrawer extends StatelessWidget {
  const ExpandedDrawer({super.key});

  @override
  Widget build(BuildContext context) => const PanelsDrawer();
}

/// The editor, in the box that morphs between layouts.
class _EditorBox extends StatelessWidget {
  const _EditorBox(this.session);

  final StudioSession session;

  @override
  Widget build(BuildContext context) => MorphBox(
    key: MorphBox.keyFor(StudioScope.read(context), session, "editor"),
    id: "editor",
    child: EditorPane(key: ObjectKey(session), session: session),
  );
}

/// The preview, in the box that morphs between layouts.
class _PreviewBox extends StatelessWidget {
  const _PreviewBox(this.session, {required this.fill});

  final StudioSession session;
  final bool fill;

  @override
  Widget build(BuildContext context) => MorphBox(
    key: MorphBox.keyFor(StudioScope.read(context), session, "preview"),
    id: "preview",
    child: PreviewPane(key: ObjectKey(session), session: session, fill: fill),
  );
}

/// The sound panel, the same part wherever it is put.
class SoundBox extends StatelessWidget {
  const SoundBox(this.session, {super.key});

  final StudioSession? session;

  @override
  Widget build(BuildContext context) {
    final session = this.session;
    if (session == null) return const SoundPanel();
    return MorphBox(
      key: MorphBox.keyFor(StudioScope.read(context), session, "sound"),
      id: "sound",
      child: const SoundPanel(),
    );
  }
}

/// The settings panel, the same part wherever it is put.
class SettingsBox extends StatelessWidget {
  const SettingsBox(this.session, {super.key});

  final StudioSession session;

  @override
  Widget build(BuildContext context) => MorphBox(
    key: MorphBox.keyFor(StudioScope.read(context), session, "settings"),
    id: "settings",
    child: SettingsPanel(key: ObjectKey(session), session: session),
  );
}
