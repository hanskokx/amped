import "package:material_ui/material_ui.dart";

import "../generated/shoutcast_localizations.dart";

/// Asks for the developer key the directory answers to.
class ShoutcastKeyForm extends StatefulWidget {
  const ShoutcastKeyForm({required this.onSave, this.error, super.key});

  final ValueChanged<String> onSave;

  /// Why the key given before did not work.
  final String? error;

  @override
  State<ShoutcastKeyForm> createState() => _ShoutcastKeyFormState();
}

class _ShoutcastKeyFormState extends State<ShoutcastKeyForm> {
  final _key = TextEditingController();

  @override
  void dispose() {
    _key.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = ShoutcastLocalizations.of(context);
    final theme = Theme.of(context);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.shoutcastKeyHeading,
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              SelectableText(l10n.shoutcastKeyExplanation),
              const SizedBox(height: 16),
              TextField(
                controller: _key,
                decoration: InputDecoration(
                  labelText: l10n.shoutcastKeyLabel,
                  errorText: widget.error,
                  border: const OutlineInputBorder(),
                ),
                onSubmitted: widget.onSave,
              ),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton(
                  onPressed: () => widget.onSave(_key.text),
                  child: Text(l10n.shoutcastKeySave),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
