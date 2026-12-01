import "dart:async";

import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_vis/amped_vis.dart";
import "package:material_ui/material_ui.dart";
import "package:shared_preferences/shared_preferences.dart";
import "package:window_dock/window_dock.dart" show NativeMenuItem;

import "../vis/preset_store.dart";
import "../vis/vis_window.dart";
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

  /// The icons of the options that aren't a visualization, by label.
  Map<String, IconData> get optionIcons {
    final text = shell.localizations;
    return {
      text.fullscreen: Icons.fullscreen,
      text.random: Icons.shuffle,
      text.visShowSongTitle: Icons.title,
      text.visSettings: Icons.tune,
      text.importVisPreset: Icons.file_open_outlined,
      text.exportVisPreset: Icons.save_alt,
      text.shareVisPreset: Icons.share,
    };
  }

  static const _foldedKey = "amped.mobile_vis_folded";

  /// Opens the menu of the window's options button.
  Future<void> showOptions() async {
    final prefs = await SharedPreferences.getInstance();
    // The categories stay folded as they were left.
    final folded = {...?prefs.getStringList(_foldedKey)};
    final details = <NativeMenuItem, TouchMenuDetail>{};
    final sections = <TouchMenuSection>[];
    final items = options(details: details, sections: sections);
    await shell.showItems(
      items,
      icons: optionIcons,
      details: details,
      sections: sections,
      folded: folded,
      onFold: () => unawaited(prefs.setStringList(_foldedKey, folded.toList())),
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
      // Phones have no options dialog, so the title's switch is here.
      if (vis.plugin != null)
        NativeMenuItem(
          label: text.visShowSongTitle,
          checked: vis.showTitle,
          onSelected: () => unawaited(vis.setShowTitle(!vis.showTitle)),
        ),
      if (vis.plugin case final preset?)
        NativeMenuItem(
          label: text.visSettings,
          onSelected: () => unawaited(showVisPage(shell, preset)),
        ),
      const NativeMenuItem.separator(),
      NativeMenuItem(
        label: text.importVisPreset,
        onSelected: () => unawaited(shell.presets.import()),
      ),
      if (vis.plugin case final preset?) ...[
        NativeMenuItem(
          label: text.exportVisPreset,
          onSelected: () => unawaited(shell.presets.export(preset)),
        ),
        NativeMenuItem(
          label: text.shareVisPreset,
          onSelected: () => unawaited(shell.presets.share(preset)),
        ),
      ],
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
        onOptions: (_) => unawaited(shell.visualizer.showOptions()),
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
