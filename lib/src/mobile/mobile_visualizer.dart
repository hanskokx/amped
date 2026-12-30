import "dart:async";

import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_core/amped_core.dart";
import "package:amped_shared_ui/amped_shared_ui.dart";
import "package:amped_storage/amped_storage.dart";
import "package:amped_vis/amped_vis.dart";
import "package:amped_visualization/amped_visualization.dart";
import "package:material_ui/material_ui.dart";
import "package:window_dock/window_dock.dart" show NativeMenuItem;

import "../app/fullscreen_video_controls.dart" show videoJump;
import "mobile_menu_sheet.dart";
import "mobile_shell.dart";
import "mobile_vis_page.dart";

/// Runs the visualization while the phone shows it: in its window among the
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

  /// Fills the screen with the visualizer, whether or not its window is open.
  void showFullscreen() {
    shell.vis.start();
    shell.vis.setFullscreen(true);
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
    _fullscreenOpen = true;
    unawaited(
      shell.pushPage((_) => _FullscreenVis(shell: shell)).whenComplete(() {
        _fullscreenOpen = false;
        shell.vis.setFullscreen(false);
        // With its window closed there is nothing left to draw it in.
        if (!_shown) shell.vis.stop();
      }),
    );
  }

  /// The icons of the options that aren't a visualization, by label.
  Map<String, IconData> get optionIcons {
    final text = shell.localizations;
    return {
      text.fullscreen: Icons.fullscreen,
      text.random: Icons.shuffle,
      text.mobileImportVisPreset: Icons.file_open_outlined,
    };
  }

  static const _foldedKey = "amped.mobile_vis_folded";

  /// Opens the menu of the window's options button.
  Future<void> showOptions() async {
    final KeyValueStore store = Injector.instance<KeyValueStore>();
    // The categories stay folded as they were left.
    final folded = {...?store.getStringList(_foldedKey)};
    TouchMenuContent content() {
      final details = <NativeMenuItem, TouchMenuDetail>{};
      final sections = <TouchMenuSection>[];
      final items = options(details: details, sections: sections);
      return (items: items, details: details, sections: sections);
    }

    await shell.showItems(
      content().items,
      icons: optionIcons,
      // Anew as the visualizations change, as when one is removed from its
      // page with the menu still open.
      changes: shell.vis,
      latest: content,
      folded: folded,
      onFold: () => unawaited(store.setStringList(_foldedKey, folded.toList())),
    );
  }

  /// The choices of the window's options button. What the visualizations
  /// among them show besides their names is put in [details]. Those that come
  /// with the app are listed first, then the user's, each by name; once the
  /// user has one, [sections] gets a category for each of the two.
  List<NativeMenuItem> options({
    Map<NativeMenuItem, TouchMenuDetail>? details,
    List<TouchMenuSection>? sections,
  }) {
    final text = shell.localizations;
    final vis = shell.vis;
    List<NativeMenuItem> listed({required bool custom}) => [
      for (final plugin in vis.listedPlugins)
        if (PresetStore.isUserPreset(plugin) == custom)
          for (var i = 0; i < plugin.modules.length; i++)
            _entry(plugin, i, details),
    ];

    final builtIn = listed(custom: false);
    final custom = listed(custom: true);
    if (custom.isNotEmpty) {
      sections?.addAll([
        if (builtIn.isNotEmpty)
          (id: "builtIn", title: text.visBuiltInHeading, items: builtIn),
        (id: "custom", title: text.visCustomHeading, items: custom),
      ]);
    }
    return [
      NativeMenuItem(label: text.fullscreen, onSelected: vis.toggleFullscreen),
      NativeMenuItem(
        label: text.random,
        checked: vis.random,
        onSelected: () => vis.setRandom(!vis.random),
      ),
      const NativeMenuItem.separator(),
      NativeMenuItem(
        label: text.mobileImportVisPreset,
        onSelected: () => unawaited(shell.presets.import()),
      ),
      const NativeMenuItem.separator(),
      ...builtIn,
      ...custom,
    ];
  }

  /// The menu entry of [plugin]'s module [index], with who made it and what
  /// it is, where its file says: it selects it, and its cog opens its page.
  /// One the user added can be shared from here too.
  NativeMenuItem _entry(
    PresetVisPlugin plugin,
    int index,
    Map<NativeMenuItem, TouchMenuDetail>? details,
  ) {
    final text = shell.localizations;
    final vis = shell.vis;
    final name = plugin.modules[index].description;
    final item = NativeMenuItem(
      label: name,
      checked: identical(plugin, vis.plugin) && index == vis.moduleIndex,
      onSelected: () => vis.select(plugin, index),
    );
    // An empty line in a file says nothing.
    String? said(String? words) => (words?.isEmpty ?? true) ? null : words;
    details?[item] = (
      chip: said(plugin.preset.author),
      description: said(plugin.preset.description),
      share: PresetStore.isUserPreset(plugin)
          ? (
              label: text.visShareNamed(name),
              onPressed: () => unawaited(shell.presets.share(plugin)),
            )
          : null,
      settingsLabel: text.visSettingsFor(name),
      onSettings: () => unawaited(showVisPage(shell, plugin)),
    );
    return item;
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
        content: VisFlow(host: vis, fullscreen: false),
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
        onOptions: (_) => unawaited(shell.visualizer.showOptions()),
      ),
    );
  }
}

/// The visualization over the whole screen; a double tap or back leaves, and
/// a tap fades the playback controls in or out.
class _FullscreenVis extends StatefulWidget {
  const _FullscreenVis({required this.shell});

  final MobileShell shell;

  @override
  State<_FullscreenVis> createState() => _FullscreenVisState();
}

class _FullscreenVisState extends State<_FullscreenVis> {
  /// How long the controls stay after the last touch.
  static const _shownFor = Duration(seconds: 4);

  bool _controlsShown = false;
  Timer? _hide;

  @override
  void initState() {
    super.initState();
    widget.shell.vis.addListener(_changed);
  }

  @override
  void dispose() {
    _hide?.cancel();
    widget.shell.vis.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    final route = ModalRoute.of(context);
    if (!widget.shell.vis.fullscreen && (route?.isCurrent ?? false)) {
      Navigator.of(context).pop();
    }
  }

  void _toggleControls() {
    setState(() => _controlsShown = !_controlsShown);
    _restartHide();
  }

  /// Keeps the controls up for another while, as a button was pressed.
  void _restartHide() {
    _hide?.cancel();
    if (!_controlsShown) return;
    _hide = Timer(_shownFor, () {
      if (mounted) setState(() => _controlsShown = false);
    });
  }

  void _act(VoidCallback action) {
    action();
    _restartHide();
  }

  @override
  Widget build(BuildContext context) {
    final shell = widget.shell;
    final text = shell.localizations;
    final player = shell.player;
    return ColoredBox(
      color: const Color(0xFF000000),
      child: SafeArea(
        child: Stack(
          fit: StackFit.expand,
          children: [
            GestureDetector(
              onTap: _toggleControls,
              child: VisFlow(host: shell.vis, fullscreen: true),
            ),
            IgnorePointer(
              ignoring: !_controlsShown,
              child: AnimatedOpacity(
                opacity: _controlsShown ? 1 : 0,
                duration: const Duration(milliseconds: 250),
                child: ListenableBuilder(
                  listenable: player,
                  builder: (context, _) {
                    final playing = player.playing;
                    return Stack(
                      fit: StackFit.expand,
                      children: [
                        const _Scrim(top: true),
                        const _Scrim(top: false),
                        Align(
                          alignment: Alignment.topLeft,
                          child: Padding(
                            padding: const EdgeInsets.all(8),
                            child: VideoButton(
                              icon: Icons.fullscreen_exit,
                              label: text.videoExitFullscreen,
                              size: 32,
                              onPressed: () => shell.vis.setFullscreen(false),
                            ),
                          ),
                        ),
                        Center(
                          child: VideoButton(
                            icon: playing
                                ? Icons.pause_circle_filled
                                : Icons.play_circle_filled,
                            label: playing ? text.pause : text.play,
                            size: 80,
                            onPressed: () => _act(
                              playing ? player.pause : player.togglePlay,
                            ),
                          ),
                        ),
                        Align(
                          alignment: Alignment.bottomCenter,
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                              children: [
                                VideoButton(
                                  icon: Icons.skip_previous,
                                  label: text.previous,
                                  size: 32,
                                  onPressed: () => _act(player.prev),
                                ),
                                VideoButton(
                                  icon: Icons.replay_10,
                                  label: text.videoBack10,
                                  size: 32,
                                  onPressed: () =>
                                      _act(() => player.seekBy(-videoJump)),
                                ),
                                VideoButton(
                                  icon: Icons.forward_10,
                                  label: text.videoForward10,
                                  size: 32,
                                  onPressed: () =>
                                      _act(() => player.seekBy(videoJump)),
                                ),
                                VideoButton(
                                  icon: Icons.skip_next,
                                  label: text.next,
                                  size: 32,
                                  onPressed: () => _act(player.next),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A fade from black at the top or bottom edge, so the controls stand out
/// from a bright picture.
class _Scrim extends StatelessWidget {
  const _Scrim({required this.top});

  final bool top;

  @override
  Widget build(BuildContext context) => Align(
    alignment: top ? Alignment.topCenter : Alignment.bottomCenter,
    child: SizedBox(
      height: 96,
      width: double.infinity,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: top ? Alignment.topCenter : Alignment.bottomCenter,
            end: top ? Alignment.bottomCenter : Alignment.topCenter,
            colors: const [Color(0xB3000000), Color(0x00000000)],
          ),
        ),
      ),
    ),
  );
}
