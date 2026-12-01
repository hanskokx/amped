import "dart:async";

import "package:amped_vis/amped_vis.dart";
import "package:material_ui/material_ui.dart";

import "../app/content_width.dart";
import "../vis/vis_about.dart";
import "../vis/vis_settings.dart";
import "mobile_shell.dart";

/// Shows [plugin]'s page. It needn't be the visualizer selected.
Future<void> showVisPage(MobileShell shell, PresetVisPlugin plugin) async {
  await shell.navigatorKey.currentState?.push(
    MaterialPageRoute<void>(
      builder: (_) => MobileVisPage(shell: shell, plugin: plugin),
    ),
  );
}

/// What a visualizer says about itself, and its settings: the details beside
/// the list in the desktop's preferences, without the preview.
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

  @override
  Widget build(BuildContext context) {
    final text = widget.shell.localizations;
    final plugin = widget.plugin;
    return Scaffold(
      appBar: AppBar(title: Text(plugin.description)),
      body: SafeArea(
        child: ContentWidthList(
          builder: (padding) => ListView(
            padding: padding + const EdgeInsets.all(16),
            children: [
              VisAbout(preset: plugin.preset),
              const Divider(height: 24),
              VisSettings(
                key: ValueKey(_resets),
                module: plugin.modules.single,
                onChanged: _changed,
              ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () {
                    // With nothing to load, every setting is its default.
                    plugin.loadConfig(const <String, Object?>{});
                    setState(() => _resets++);
                    _changed();
                  },
                  icon: const Icon(Icons.restart_alt, size: 18),
                  label: Text(text.visResetSettings),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
