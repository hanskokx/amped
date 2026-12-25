import "package:amped_shared_ui/design.dart";
import "package:amped_theme/amped_theme.dart";
import "package:flutter/services.dart";
import "package:flutter/widgets.dart";

/// The bar that asks which line to go to. Enter goes there, Escape closes it.
class LineBar extends StatefulWidget {
  const LineBar({
    required this.label,
    required this.onGo,
    required this.onClose,
    super.key,
  });

  final String label;
  final ValueChanged<int> onGo;
  final VoidCallback onClose;

  @override
  State<LineBar> createState() => _LineBarState();
}

class _LineBarState extends State<LineBar> {
  final TextEditingController _line = TextEditingController();
  final FocusNode _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.requestFocus();
  }

  @override
  void dispose() {
    _line.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CallbackShortcuts(
    bindings: {
      const SingleActivator(LogicalKeyboardKey.escape): widget.onClose,
    },
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Row(
        children: [
          Text(
            widget.label,
            style: AmpedText.button.copyWith(color: context.amped.text),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 120,
            child: AmpedTextField(
              key: const ValueKey("goToLine"),
              controller: _line,
              focusNode: _focus,
              semanticLabel: widget.label,
              onSubmitted: (text) {
                final line = int.tryParse(text.trim());
                if (line == null) return widget.onClose();
                widget.onGo(line);
              },
            ),
          ),
        ],
      ),
    ),
  );
}
