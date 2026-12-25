import "package:amped_theme/amped_theme.dart";
import "package:flutter/services.dart";
import "package:flutter/widgets.dart";

/// A question in a box over the page: a [title], a [body] and the buttons of
/// the answers. Nothing behind it takes a click, and Escape is [onCancel].
class StudioDialogBox extends StatelessWidget {
  const StudioDialogBox({
    required this.title,
    required this.body,
    required this.actions,
    required this.onCancel,
    this.content,
    super.key,
  });

  final String title;
  final String body;

  /// Something between the body and the buttons, such as a field.
  final Widget? content;
  final List<Widget> actions;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(
          child: ColoredBox(
            color: context.amped.backdrop,
            child: GestureDetector(behavior: HitTestBehavior.opaque),
          ),
        ),
        Center(
          child: FocusScope(
            autofocus: true,
            child: Focus(
              onKeyEvent: (node, event) {
                if (event is KeyDownEvent &&
                    event.logicalKey == LogicalKeyboardKey.escape) {
                  onCancel();
                  return KeyEventResult.handled;
                }
                return KeyEventResult.ignored;
              },
              child: LayoutBuilder(
                builder: (context, box) => Container(
                  width: box.maxWidth - 32 < 520 ? box.maxWidth - 32 : 520,
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: context.amped.dialog,
                    border: Border.all(color: context.amped.overlayLine),
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0xB3000000),
                        blurRadius: 80,
                        offset: Offset(0, 30),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: AmpedText.rem(
                          1.5,
                          weight: FontWeight.w700,
                          height: 1.2,
                          color: context.amped.text,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        body,
                        style: AmpedText.base.copyWith(
                          color: context.amped.text,
                        ),
                      ),
                      if (content != null) ...[
                        const SizedBox(height: 16),
                        // For text in it that says nothing of its style:
                        // there is none to take up here otherwise.
                        DefaultTextStyle(
                          style: AmpedText.base.copyWith(
                            color: context.amped.text,
                          ),
                          child: content!,
                        ),
                      ],
                      const SizedBox(height: 16),
                      Wrap(spacing: 8, runSpacing: 8, children: actions),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
