import "package:flutter/services.dart";
import "package:flutter/widgets.dart";

import "../model/controller.dart";
import "../theme/colors.dart";
import "../theme/icons.dart";
import "../ui/buttons.dart";
import "../ui/scope.dart";
import "reference_view.dart";

/// The preset language's reference, in a drawer at the right edge.
class ReferenceDrawer extends StatefulWidget {
  const ReferenceDrawer({super.key});

  @override
  State<ReferenceDrawer> createState() => _ReferenceDrawerState();
}

class _ReferenceDrawerState extends State<ReferenceDrawer> {
  final FocusNode _close = FocusNode();
  Future<String>? _text;

  @override
  void dispose() {
    _close.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = StudioScope.of(context);
    _text ??= controller.backend.loadReference();
    return Align(
      alignment: Alignment.centerRight,
      child: LayoutBuilder(
        builder: (context, box) => Focus(
          onKeyEvent: (node, event) {
            if (event is KeyDownEvent &&
                event.logicalKey == LogicalKeyboardKey.escape) {
              controller.setReference(open: false);
              return KeyEventResult.handled;
            }
            return KeyEventResult.ignored;
          },
          child: Container(
            width: box.maxWidth < 680 ? box.maxWidth : 680,
            height: double.infinity,
            decoration: const BoxDecoration(
              color: AmpedColors.panel,
              border: Border(
                left: BorderSide(color: AmpedColors.overlayLine),
              ),
              boxShadow: [
                BoxShadow(
                  color: Color(0x8C000000),
                  blurRadius: 60,
                  offset: Offset(-30, 0),
                ),
              ],
            ),
            child: Stack(
              children: [
                Positioned.fill(
                  child: _Body(controller: controller, text: _text!),
                ),
                Positioned(
                  top: 10,
                  right: 22,
                  child: StudioButton(
                    label: "Close",
                    icon: StudioIcon.close,
                    focusNode: _close,
                    autofocus: true,
                    onPressed: () => controller.setReference(open: false),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.controller, required this.text});

  final StudioController controller;
  final Future<String> text;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String>(
      future: text,
      builder: (context, snapshot) {
        final markdown = snapshot.data;
        if (markdown == null) return const SizedBox.shrink();
        // All of its text can be selected and copied, Ctrl or Cmd+A included.
        return SelectableRegion(
          selectionControls: emptyTextSelectionControls,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(22, 10, 22, 40),
            child: ReferenceView(
              markdown: markdown,
              onLink: controller.backend.openLink,
            ),
          ),
        );
      },
    );
  }
}
