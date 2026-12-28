import "package:amped_theme/amped_theme.dart";
import "package:flutter/services.dart";
import "package:flutter/widgets.dart";

import "layout/studio_layout.dart";
import "model/controller.dart";
import "panels/preview_pane.dart";
import "reference/reference_drawer.dart";
import "ui/dialogs.dart";
import "ui/scope.dart";
import "ui/toasts.dart";

/// The studio: give it a controller made over the host's backend.
class StudioView extends StatefulWidget {
  const StudioView({required this.controller, super.key});

  final StudioController controller;

  @override
  State<StudioView> createState() => _StudioViewState();
}

class _StudioViewState extends State<StudioView> {
  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    // The studio's brightness is set under it, so its colors are read there.
    return StudioBrightness(
      child: Builder(
        builder: (context) => StudioScope(
          controller: controller,
          child: CallbackShortcuts(
            bindings: {
              const SingleActivator(LogicalKeyboardKey.keyS, control: true):
                  _save,
              const SingleActivator(LogicalKeyboardKey.keyS, meta: true): _save,
              const SingleActivator(
                LogicalKeyboardKey.keyF,
                shift: true,
                alt: true,
              ): () =>
                  controller.active?.format(),
              const SingleActivator(LogicalKeyboardKey.escape): () {
                if (controller.maximized) {
                  controller.toggleMaximized();
                } else if (controller.referenceOpen) {
                  controller.setReference(open: false);
                }
              },
            },
            child: Focus(
              autofocus: true,
              child: DefaultTextStyle(
                style: AmpedText.base.copyWith(color: context.amped.text),
                child: ColoredBox(
                  color: context.amped.background,
                  child: Overlay(
                    initialEntries: [
                      OverlayEntry(builder: (context) => const _Body()),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _save() {
    final session = widget.controller.active;
    if (session != null) widget.controller.save(session);
  }
}

class _Body extends StatelessWidget {
  const _Body();

  @override
  Widget build(BuildContext context) {
    final controller = StudioScope.of(context);
    final viewport = controller.backend.viewport;
    return LayoutBuilder(
      builder: (context, box) => ValueListenableBuilder<Rect?>(
        valueListenable: viewport,
        builder: (context, view, _) {
          final whole = Offset.zero & box.biggest;
          var shown = view ?? whole;
          if (!shown.isFinite) shown = whole;
          final wide = box.maxWidth > controller.backend.narrowBelow;
          final fill = controller.expanded && wide && box.hasBoundedHeight;
          return Stack(
            fit: StackFit.passthrough,
            children: [
              StudioLayout(key: const ValueKey("layout"), viewport: view),
              if (fill || (controller.drawerLeaving && wide))
                const ExpandedDrawer(key: ValueKey("drawer")),
              if (controller.referenceOpen)
                Positioned.fromRect(
                  rect: shown,
                  child: const Stack(
                    children: [
                      Positioned.fill(child: ReferenceDrawer()),
                    ],
                  ),
                ),
              if (controller.maximized && controller.active != null)
                Positioned.fromRect(
                  rect: shown,
                  child: ColoredBox(
                    color: const Color(0xFF000000),
                    child: StageView(
                      key: ObjectKey(controller.active),
                      session: controller.active!,
                      expandedExit: true,
                    ),
                  ),
                ),
              if (controller.dropping)
                Positioned.fromRect(rect: shown, child: const DropNote()),
              Positioned.fromRect(rect: shown, child: const ToastStack()),
              if (controller.question case final question?)
                Positioned.fromRect(
                  rect: shown,
                  child: QuestionDialog(question: question),
                ),
            ],
          );
        },
      ),
    );
  }
}
