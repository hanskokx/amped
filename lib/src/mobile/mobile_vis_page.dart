import "dart:async";

import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:amped_shared_ui/amped_shared_ui.dart";
import "package:amped_vis/amped_vis.dart";
import "package:amped_visualization/amped_visualization.dart";
import "package:material_ui/material_ui.dart";

import "mobile_shell.dart";

/// Shows [plugin]'s page. It needn't be the visualizer selected.
Future<void> showVisPage(MobileShell shell, PresetVisPlugin plugin) async {
  await shell.pushPage((_) => MobileVisPage(shell: shell, plugin: plugin));
}

/// What a visualizer says about itself, and its settings: the details beside
/// the list in the desktop's preferences, without the preview. One the user
/// added can be removed at the bottom.
class MobileVisPage extends StatefulWidget {
  const MobileVisPage({required this.shell, required this.plugin, super.key});

  final MobileShell shell;
  final PresetVisPlugin plugin;

  /// How long a setting rests before it is saved and shown: a slider being
  /// dragged changes many times a second, and each change starts the preset
  /// anew.
  static const Duration settle = Duration(milliseconds: 150);

  @override
  State<MobileVisPage> createState() => _MobileVisPageState();
}

class _MobileVisPageState extends State<MobileVisPage> {
  Timer? _saveTimer;

  /// Counts resets, after which the settings are laid out anew.
  int _resets = 0;

  void _changed() {
    _saveTimer?.cancel();
    _saveTimer = Timer(MobileVisPage.settle, _save);
  }

  void _save() {
    _saveTimer = null;
    unawaited(widget.shell.vis.saveConfig(widget.plugin));
  }

  @override
  void dispose() {
    // Left before the last change was saved.
    if (_saveTimer case final timer?) {
      timer.cancel();
      _save();
    }
    super.dispose();
  }

  /// Asks first, then deletes the preset's file and goes back to the player.
  Future<void> _remove() async {
    final text = widget.shell.localizations;
    final plugin = widget.plugin;
    final confirmed = await showPlatformDialog<bool>(
      context: context,
      builder: (context) => PlatformDialog(
        content: Text(text.removeVisPresetQuestion(plugin.description)),
        actions: [
          PlatformTextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(text.cancel),
          ),
          PlatformTextButton(
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(text.removeAction),
          ),
        ],
      ),
    );
    if (!(confirmed ?? false) || !mounted) return;
    // A change still waiting to be saved has nothing left to be saved to.
    _saveTimer?.cancel();
    _saveTimer = null;
    final shell = widget.shell;
    final vis = shell.vis;
    // The one showing gives way to the next in the list, before it goes:
    // removing it while selected would stop the visualization.
    final showing = identical(vis.plugin, plugin);
    final listed = vis.listedPlugins;
    if (showing && listed.length > 1) {
      vis.select(listed[(listed.indexOf(plugin) + 1) % listed.length], 0);
    }
    await vis.removePreset(plugin);
    if (vis.plugins.contains(plugin)) {
      if (showing) vis.select(plugin, 0);
      shell.showMessage(vis.presetProblem ?? text.mobilePresetFailed);
      return;
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final text = widget.shell.localizations;
    final plugin = widget.plugin;
    return PlatformScaffold(
      appBar: PlatformAppBar(title: Text(plugin.description)),
      body: SafeArea(
        child: ContentWidthList(
          builder: (padding) => ListView(
            padding: padding + const EdgeInsets.all(16),
            children: [
              VisAbout(preset: plugin.preset),
              const PlatformDivider(height: 24),
              VisSettings(
                key: ValueKey(_resets),
                module: plugin.modules.single,
                onChanged: _changed,
              ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: PlatformTextButton.icon(
                  onPressed: () {
                    // With nothing to load, every setting is its default.
                    plugin.loadConfig(const <String, Object?>{});
                    setState(() => _resets++);
                    _changed();
                  },
                  icon: const PlatformGlyph(Icons.restart_alt, size: 18),
                  label: Text(text.visResetSettings),
                ),
              ),
              if (PresetStore.isUserPreset(plugin)) ...[
                const PlatformDivider(height: 24),
                Align(
                  alignment: Alignment.centerLeft,
                  child: PlatformTextButton.icon(
                    style: TextButton.styleFrom(
                      foregroundColor: Theme.of(context).colorScheme.error,
                    ),
                    onPressed: () => unawaited(_remove()),
                    icon: const PlatformGlyph(Icons.delete_outline, size: 18),
                    label: Text(text.removeVisPreset),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
