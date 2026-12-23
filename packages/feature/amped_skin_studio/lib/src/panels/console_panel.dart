import "package:amped_studio_ui/amped_studio_ui.dart" hide StudioPanel;
import "package:material_ui/material_ui.dart";

import "../controller/skin_studio_controller.dart";
import "../generated/skin_studio_localizations.dart";

/// The console: what the studio reports as it works, oldest line first, with
/// a button that clears it. The newest line is kept in view.
class ConsolePanel extends StatefulWidget {
  const ConsolePanel({
    required this.lines,
    required this.onClear,
    this.onOpenInTab,
    super.key,
  });

  final List<ConsoleLine> lines;
  final VoidCallback onClear;

  /// Puts the console in a tab; null where it is in one.
  final VoidCallback? onOpenInTab;

  @override
  State<ConsolePanel> createState() => _ConsolePanelState();
}

class _ConsolePanelState extends State<ConsolePanel> {
  final ScrollController _scroll = ScrollController();

  @override
  void didUpdateWidget(ConsolePanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.lines.length != oldWidget.lines.length ||
        widget.lines.lastOrNull != oldWidget.lines.lastOrNull) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) {
          _scroll.jumpTo(_scroll.position.maxScrollExtent);
        }
      });
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = SkinStudioLocalizations.of(context);
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PanelHeader(
          title: l10n.skinStudioConsole,
          actions: [
            if (widget.onOpenInTab != null)
              IconButton(
                tooltip: l10n.skinStudioOpenInTab,
                icon: const Icon(Icons.open_in_new, size: 16),
                visualDensity: VisualDensity.compact,
                onPressed: widget.onOpenInTab,
              ),
            TextButton(
              onPressed: widget.lines.isEmpty ? null : widget.onClear,
              child: Text(l10n.skinStudioClearConsole),
            ),
          ],
        ),
        Expanded(
          child: widget.lines.isEmpty
              ? Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text(l10n.skinStudioConsoleEmpty),
                )
              : ListView(
                  controller: _scroll,
                  children: [
                    for (final line in widget.lines)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 1,
                        ),
                        child: Text(
                          line.text,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: switch (line.severity) {
                              ConsoleSeverity.info => null,
                              ConsoleSeverity.warning =>
                                theme.colorScheme.tertiary,
                              ConsoleSeverity.error => theme.colorScheme.error,
                            },
                          ),
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}
