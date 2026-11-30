import "dart:async";

import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:material_ui/material_ui.dart";
import "package:window_dock/window_dock.dart" show NativeMenuItem;

import "../vis/vis_window.dart";
import "mobile_shell.dart";

/// Runs the visualization while the phone shows it: in the window under the
/// others, or over the whole screen. It rests while the app is out of sight.
class MobileVisualizer with WidgetsBindingObserver {
  MobileVisualizer(this.shell);

  final MobileShell shell;

  bool _shown = false;
  bool _inSight = true;
  bool _syncDue = false;
  bool _fullscreenOpen = false;
  bool _started = false;

  void attach() {
    WidgetsBinding.instance.addObserver(this);
    shell.vis.addListener(_visChanged);
    _started = true;
  }

  void dispose() {
    if (!_started) return;
    WidgetsBinding.instance.removeObserver(this);
    shell.vis.removeListener(_visChanged);
  }

  /// Whether the screen has the visualizer's window on it now.
  void show(bool shown) {
    if (!_started || _shown == shown) return;
    _shown = shown;
    _syncSoon();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _inSight = state == AppLifecycleState.resumed;
    _syncSoon();
  }

  /// Starts or stops it after the frame: the screen asks while it builds.
  void _syncSoon() {
    if (_syncDue) return;
    _syncDue = true;
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        _syncDue = false;
        if (_shown && _inSight) {
          shell.vis.start();
        } else {
          shell.vis.stop();
        }
      })
      ..scheduleFrame();
  }

  /// A double tap, the window's button or its menu asked for the whole screen.
  void _visChanged() {
    if (!shell.vis.fullscreen || _fullscreenOpen) return;
    final navigator = shell.navigatorKey.currentState;
    if (navigator == null) return;
    _fullscreenOpen = true;
    unawaited(
      navigator
          .push(
            MaterialPageRoute<void>(
              builder: (_) => _FullscreenVis(shell: shell),
            ),
          )
          .whenComplete(() {
            _fullscreenOpen = false;
            shell.vis.setFullscreen(false);
          }),
    );
  }

  /// The choices of the window's options button.
  List<NativeMenuItem> options() {
    final text = shell.localizations;
    final vis = shell.vis;
    return [
      NativeMenuItem(label: text.fullscreen, onSelected: vis.toggleFullscreen),
      NativeMenuItem(
        label: text.random,
        checked: vis.random,
        onSelected: () => vis.setRandom(!vis.random),
      ),
      // Phones have no options dialog, so the title's switch is here.
      if (vis.plugin != null)
        NativeMenuItem(
          label: text.visShowSongTitle,
          checked: vis.showTitle,
          onSelected: () => unawaited(vis.setShowTitle(!vis.showTitle)),
        ),
      const NativeMenuItem.separator(),
      for (final plugin in vis.plugins)
        for (var i = 0; i < plugin.modules.length; i++)
          NativeMenuItem(
            label: plugin.modules[i].description,
            checked: identical(plugin, vis.plugin) && i == vis.moduleIndex,
            onSelected: () => vis.select(plugin, i),
          ),
    ];
  }
}

/// The visualization in its skinned window.
class MobileVisWindow extends StatelessWidget {
  const MobileVisWindow({required this.shell, super.key});

  final MobileShell shell;

  @override
  Widget build(BuildContext context) {
    final text = shell.localizations;
    final vis = shell.vis;
    return ListenableBuilder(
      listenable: vis,
      builder: (context, _) => VisWindow(
        host: shell,
        content: VisWindowContent(host: vis, fullscreen: false),
        title: text.visualizerTitle,
        labels: (
          previous: text.previous,
          next: text.next,
          random: text.random,
          fullscreen: text.fullscreen,
          options: text.options,
        ),
        random: vis.random,
        onPrevious: vis.previous,
        onNext: vis.next,
        onRandom: () => vis.setRandom(!vis.random),
        onFullscreen: vis.toggleFullscreen,
        onOptions: (_) =>
            unawaited(shell.showItems(shell.visualizer.options())),
      ),
    );
  }
}

/// The visualization over the whole screen; a double tap or back leaves.
class _FullscreenVis extends StatefulWidget {
  const _FullscreenVis({required this.shell});

  final MobileShell shell;

  @override
  State<_FullscreenVis> createState() => _FullscreenVisState();
}

class _FullscreenVisState extends State<_FullscreenVis> {
  @override
  void initState() {
    super.initState();
    widget.shell.vis.addListener(_changed);
  }

  @override
  void dispose() {
    widget.shell.vis.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    final route = ModalRoute.of(context);
    if (!widget.shell.vis.fullscreen && (route?.isCurrent ?? false)) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: const Color(0xFF000000),
    child: SafeArea(
      child: VisWindowContent(host: widget.shell.vis, fullscreen: true),
    ),
  );
}
