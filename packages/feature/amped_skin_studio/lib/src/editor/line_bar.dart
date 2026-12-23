import "package:flutter/services.dart";
import "package:material_ui/material_ui.dart";

import "../generated/skin_studio_localizations.dart";

/// The bar that asks which line to go to. Enter goes there, Escape closes it.
class LineBar extends StatefulWidget {
  const LineBar({required this.onGo, required this.onClose, super.key});

  final ValueChanged<int> onGo;
  final VoidCallback onClose;

  @override
  State<LineBar> createState() => _LineBarState();
}

class _LineBarState extends State<LineBar> {
  final TextEditingController _line = TextEditingController();

  @override
  void dispose() {
    _line.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CallbackShortcuts(
    bindings: {
      const SingleActivator(LogicalKeyboardKey.escape): widget.onClose,
    },
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: SizedBox(
        width: 240,
        child: TextField(
          key: const ValueKey("goToLine"),
          controller: _line,
          autofocus: true,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: InputDecoration(
            isDense: true,
            labelText: SkinStudioLocalizations.of(context).skinStudioGoToLine,
          ),
          onSubmitted: (text) {
            final line = int.tryParse(text);
            if (line == null) return widget.onClose();
            widget.onGo(line);
          },
        ),
      ),
    ),
  );
}
