import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:material_ui/material_ui.dart";

/// Asks which source to take an item from when more than one has it. Returns
/// null when the user cancels the action.
Future<ChosenSource?> showSourceChoice(
  BuildContext context,
  SourcePromptRequest request,
) => showDialog<ChosenSource>(
  context: context,
  builder: (context) => _SourceChoiceDialog(request),
);

class _SourceChoiceDialog extends StatefulWidget {
  const _SourceChoiceDialog(this.request);

  final SourcePromptRequest request;

  @override
  State<_SourceChoiceDialog> createState() => _SourceChoiceDialogState();
}

class _SourceChoiceDialogState extends State<_SourceChoiceDialog> {
  bool _remember = false;

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final request = widget.request;
    return AlertDialog(
      title: Text(localizations.sourceChoiceTitle),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              localizations.sourceChoiceMessage(
                request.item.primary.tags.title ?? request.item.primary.path,
              ),
            ),
            const SizedBox(height: 8),
            for (final option in request.options)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(option.label),
                onTap: () => Navigator.of(
                  context,
                ).pop(ChosenSource(option.sourceId, remember: _remember)),
              ),
            if (request.remaining > 0)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: _remember,
                title: Text(
                  localizations.sourceChoiceRemember(request.remaining),
                ),
                onChanged: (value) =>
                    setState(() => _remember = value ?? false),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
        ),
      ],
    );
  }
}
