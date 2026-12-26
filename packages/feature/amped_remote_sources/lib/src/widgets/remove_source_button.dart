import "package:amped_l10n/amped_l10n.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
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
    if (!_confirming) {
      return Align(
        alignment: Alignment.centerLeft,
        child: _RemoveButton(
          onPressed: () => setState(() => _confirming = true),
        ),
      );
    }
    return Row(
      children: [
        Expanded(child: Text(widget.confirmation)),
        const SizedBox(width: 8),
        PlatformTextButton(
          onPressed: () => setState(() => _confirming = false),
          child: Text(localizations.cancel),
        ),
        const SizedBox(width: 4),
        _RemoveButton(onPressed: widget.onRemove),
      ],
    );
  }
}

class _RemoveButton extends StatelessWidget {
  const _RemoveButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return PlatformFilledButton(
      style: FilledButton.styleFrom(
        backgroundColor: scheme.error,
        foregroundColor: scheme.onError,
      ),
      onPressed: onPressed,
      child: Text(AppLocalizations.of(context).libraryRemoveSource),
    );
  }
}
