import "package:amped_l10n/amped_l10n.dart";
import "package:material_ui/material_ui.dart";

/// The red button at the end of a source's settings that removes it. Pressing
/// it asks [confirmation] first, with a way out.
class RemoveSourceButton extends StatefulWidget {
  const RemoveSourceButton({
    required this.confirmation,
    required this.onRemove,
    super.key,
  });

  /// What is asked before removing.
  final String confirmation;
  final VoidCallback onRemove;

  @override
  State<RemoveSourceButton> createState() => _RemoveSourceButtonState();
}

class _RemoveSourceButtonState extends State<RemoveSourceButton> {
  bool _confirming = false;

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    FilledButton remove(VoidCallback onPressed) => FilledButton(
      style: FilledButton.styleFrom(
        backgroundColor: scheme.error,
        foregroundColor: scheme.onError,
      ),
      onPressed: onPressed,
      child: Text(localizations.libraryRemoveSource),
    );
    if (!_confirming) {
      return Align(
        alignment: Alignment.centerLeft,
        child: remove(() => setState(() => _confirming = true)),
      );
    }
    return Row(
      children: [
        Expanded(child: Text(widget.confirmation)),
        const SizedBox(width: 8),
        TextButton(
          onPressed: () => setState(() => _confirming = false),
          child: Text(localizations.cancel),
        ),
        const SizedBox(width: 4),
        remove(widget.onRemove),
      ],
    );
  }
}
