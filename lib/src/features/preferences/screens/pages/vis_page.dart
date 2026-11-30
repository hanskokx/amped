import "package:amped_l10n/amped_l10n.dart";
import "package:amped_vis/amped_vis.dart";
import "package:material_ui/material_ui.dart";

import "../../../../app/amped_shell.dart";
import "../../../../vis/preset_store.dart";
import "../../../../vis/vis_host.dart";

/// Preferences > Plug-ins > Visualization: the plug-ins, the selected
/// one's modules, and Start/Stop.
class VisPage extends StatelessWidget {
  const VisPage({required this.shell, super.key});

  final AmpedShell shell;

  @override
  Widget build(BuildContext context) {
    final localizations = AppLocalizations.of(context);
    final VisHost vis = shell.vis;
    return ListenableBuilder(
      listenable: vis,
      builder: (context, _) => Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              localizations.visualizationPlugins,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            DropdownButton<PresetVisPlugin>(
              value: vis.plugin,
              isExpanded: true,
              items: [
                for (final plugin in vis.plugins)
                  DropdownMenuItem(
                    value: plugin,
                    child: Text(plugin.description),
                  ),
              ],
              onChanged: (plugin) {
                if (plugin != null) vis.select(plugin, 0);
              },
            ),
            const SizedBox(height: 8),
            Expanded(
              child: RadioGroup<int>(
                groupValue: vis.moduleIndex,
                onChanged: (index) {
                  if (vis.plugin case final plugin? when index != null) {
                    vis.select(plugin, index);
                  }
                },
                child: ListView(
                  children: [
                    for (final (index, module)
                        in (vis.plugin?.modules ?? const []).indexed)
                      RadioListTile<int>(
                        dense: true,
                        value: index,
                        title: Text(module.description),
                      ),
                  ],
                ),
              ),
            ),
            if (vis.presetProblem case final problem?)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: SelectableText(
                  problem,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton(
                  onPressed: shell.importVisPresets,
                  child: Text(localizations.importVisPreset),
                ),
                if (vis.plugin case final preset?) ...[
                  OutlinedButton(
                    onPressed: () => shell.exportVisPreset(preset),
                    child: Text(localizations.exportVisPreset),
                  ),
                  if (PresetStore.isUserPreset(preset))
                    OutlinedButton(
                      onPressed: () => _confirmRemoval(context, preset),
                      child: Text(localizations.removeVisPreset),
                    ),
                ],
                OutlinedButton(
                  onPressed: vis.plugin == null
                      ? null
                      : shell.configureVisPlugin,
                  child: Text(localizations.configureActivePlugin),
                ),
                FilledButton(
                  onPressed: vis.plugin == null && !vis.isRunning
                      ? null
                      : vis.toggle,
                  child: Text(
                    vis.isRunning ? localizations.stop : localizations.start,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// Asks before deleting [preset]'s file.
  Future<void> _confirmRemoval(
    BuildContext context,
    PresetVisPlugin preset,
  ) async {
    final localizations = AppLocalizations.of(context);
    // A DialogRoute, not showDialog: with windowing on, showDialog opens a
    // native window that macOS leaves at 0x0, an invisible modal.
    final remove = await Navigator.of(context).push(
      DialogRoute<bool>(
        context: context,
        builder: (context) => AlertDialog(
          content: Text(
            localizations.removeVisPresetQuestion(preset.description),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(localizations.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(localizations.removeAction),
            ),
          ],
        ),
      ),
    );
    if (remove ?? false) await shell.vis.removePreset(preset);
  }
}
