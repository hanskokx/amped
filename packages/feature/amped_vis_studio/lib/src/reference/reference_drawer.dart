import "package:flutter/services.dart";
import "package:flutter/widgets.dart";

import "../theme/colors.dart";
import "../theme/icons.dart";
import "../ui/scope.dart";
import "../ui/tool_button.dart";
import "reference_view.dart";

/// The preset language's reference, in a drawer at the right edge.
class ReferenceDrawer extends StatefulWidget {
  const ReferenceDrawer({super.key});

  @override
  State<ReferenceDrawer> createState() => _ReferenceDrawerState();
}

class _ReferenceDrawerState extends State<ReferenceDrawer> {
  final FocusNode _focus = FocusNode();
  Future<String>? _text;

  @override
  void dispose() {
    _focus.dispose();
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
          // So that Escape closes it from the moment it opens.
          focusNode: _focus,
          autofocus: true,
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
            decoration: BoxDecoration(
              color: context.amped.panel,
              border: Border(
                left: BorderSide(color: context.amped.overlayLine),
              ),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x8C000000),
                  blurRadius: 60,
                  offset: Offset(-30, 0),
                ),
              ],
            ),
            child: FutureBuilder<String>(
              future: _text,
              builder: (context, snapshot) => ReferenceView(
                markdown: snapshot.data ?? "",
                onLink: controller.backend.openLink,
                actions: [
                  ToolButton(
                    label: "Close",
                    icon: StudioIcon.close,
                    atEnd: true,
                    onPressed: () => controller.setReference(open: false),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
