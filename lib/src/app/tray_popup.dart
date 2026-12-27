import "dart:async";
import "dart:io";

import "package:amped_platform_ui/amped_platform_ui.dart";
import "package:material_ui/material_ui.dart";
import "package:window_dock/window_dock.dart";

import "amped_menus.dart";
import "amped_shell.dart";
import "dialog_windows.dart";

/// The mini-player that opens under the tray icon on Windows and Linux, where
/// a tray menu cannot hold a view: a small frameless window with the cover,
/// the track, its progress and the transport buttons. It closes when it
/// loses focus, like a menu.
class TrayPopup extends ChangeNotifier {
  TrayPopup({
    NativeWindow Function(AppWindowController)? nativeOf,
    AppWindowController Function({
      required Size size,
      String? title,
      AppWindowDelegate? delegate,
    })?
    createWindow,
    List<Rect> Function()? workAreas,
    Offset Function()? cursor,
  }) : _nativeOf = nativeOf ?? NativeWindow.of,
       _createWindow = createWindow ?? AppWindowController.new,
       _workAreas = workAreas ?? NativeScreen.workAreas,
       _cursor = cursor ?? NativeScreen.cursorPosition;

  /// How native windows are made, reached and measured: the real ones
  /// unless a test gives its own.
  final NativeWindow Function(AppWindowController) _nativeOf;
  final AppWindowController Function({
    required Size size,
    String? title,
    AppWindowDelegate? delegate,
  })
  _createWindow;
  final List<Rect> Function() _workAreas;
  final Offset Function() _cursor;

  /// The window, while it is open.
  AppWindowController? get controller => _controller;
  AppWindowController? _controller;

  bool _activated = false;

  /// Whether the popup can be used here: Windows and Linux with the windowing
  /// API on (macOS shows the card in the menu itself).
  bool get available => !Platform.isMacOS && windowingEnabled;

  /// Whether a click on the tray icon can reach the popup. Where the panel
  /// opens the menu on a click instead (GNOME's), the menu holds the player.
  bool get reachable => available && (!Platform.isLinux || _isKde);

  /// Wayland leaves where a window goes to the compositor, so the popup can
  /// only open beside the tray icon where the compositor can be asked to
  /// move it: KDE's, through a KWin script. Elsewhere it opens wherever the
  /// compositor puts a new window.
  static bool get _onWayland =>
      Platform.isLinux &&
      (Platform.environment["XDG_SESSION_TYPE"] == "wayland" ||
          (Platform.environment["WAYLAND_DISPLAY"] ?? "").isNotEmpty);

  static bool get _isKde => (Platform.environment["XDG_CURRENT_DESKTOP"] ?? "")
      .toUpperCase()
      .contains("KDE");

  static const String _title = "Amped Tray Popup";

  static const double width = 320;
  static const double _margin = 8;

  /// Opens the popup beside the pointer, which is on the tray icon, or closes
  /// it when it is open. [height] is the card's height.
  Future<void> toggle({required double height}) async {
    if (_controller != null) {
      close();
      return;
    }
    // KWin places the window when it appears, so the script is in place
    // before it.
    final script = _onWayland && _isKde ? await _KWinPlacer.load() : null;
    if (_controller != null) return;
    final controller = _createWindow(
      size: Size(width, height),
      title: _title,
      delegate: _Delegate(this),
    );
    _controller = controller;
    _activated = false;
    final native = _nativeOf(controller)
      ..configure(transparent: true)
      ..setAlwaysOnTop(true);
    native.setFrame(_frameNearPointer(Size(width, height)));
    controller
      ..addListener(() => _focusChanged(controller))
      ..activate();
    native.focus();
    // Not every platform reports a lost focus as a change (Windows does
    // not), so look at it now and then as well.
    _poll?.cancel();
    _poll = Timer.periodic(
      const Duration(milliseconds: 250),
      (_) => _focusChanged(controller),
    );
    notifyListeners();
    if (script != null) {
      // Placed on mapping, which is quick; the script is not needed after.
      unawaited(
        Future<void>.delayed(const Duration(seconds: 3), script.unload),
      );
    }
  }

  void close() {
    final controller = _controller;
    if (controller == null) return;
    _closeTimer?.cancel();
    _poll?.cancel();
    _controller = null;
    controller.destroy();
    notifyListeners();
  }

  /// A panel hands the focus back to itself when its icon's click ends, so
  /// losing it right after the popup opened (or for a moment) is not a reason
  /// to close it.
  void _focusChanged(AppWindowController controller) {
    if (!identical(controller, _controller)) return;
    if (!controller.isActivated && (_closeTimer?.isActive ?? false)) return;
    _closeTimer?.cancel();
    if (controller.isActivated) {
      _activated = true;
      return;
    }
    if (!_activated) return;
    _closeTimer = Timer(_graceAfterFocusLost, () {
      if (identical(controller, _controller) && !controller.isActivated) {
        close();
      }
    });
  }

  Timer? _closeTimer;
  Timer? _poll;
  static const Duration _graceAfterFocusLost = Duration(milliseconds: 400);

  void _gone(AppWindowController? controller) {
    if (!identical(controller, _controller)) return;
    _poll?.cancel();
    _controller = null;
    notifyListeners();
  }

  /// Where [size] goes: on the side of the pointer away from the screen edge
  /// the task bar or panel is on, kept inside the work area.
  Rect _frameNearPointer(Size size) {
    final pointer = _cursor();
    final areas = _workAreas();
    final area = areas.firstWhere(
      (area) => area.inflate(80).contains(pointer),
      orElse: () => areas.isEmpty
          ? Rect.fromLTWH(0, 0, size.width * 4, size.height * 4)
          : areas.first,
    );
    final below = pointer.dy < area.center.dy;
    final y = below ? pointer.dy + _margin : pointer.dy - size.height - _margin;
    final x = pointer.dx - size.width / 2;
    final left = x.clamp(
      area.left + _margin,
      (area.right - size.width - _margin).clamp(area.left, double.infinity),
    );
    final top = y.clamp(
      area.top + _margin,
      (area.bottom - size.height - _margin).clamp(area.top, double.infinity),
    );
    return Rect.fromLTWH(left, top, size.width, size.height);
  }
}

class _Delegate with AppWindowDelegate {
  _Delegate(this.popup);

  final TrayPopup popup;

  @override
  void onWindowDestroyed() {
    super.onWindowDestroyed();
    // Destruction is reported after the controller is gone from the shell's
    // point of view, so clear whichever is current.
    popup._gone(popup._controller);
  }
}

/// The card inside the tray popup, in the skin's colors.
class TrayPopupView extends StatelessWidget {
  const TrayPopupView({required this.shell, super.key});

  final AmpedShell shell;

  /// The height of the window for [card].
  static double heightFor(NativePlayerCard card) =>
      // A little over what the content needs: fonts differ in height.
      44 + (card.showArtwork ? 64 : 38) + (card.showProgress ? 34 : 0) + 6 + 46;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([shell, shell.player, shell.skins]),
      builder: (context, _) {
        final card = AmpedMenus.miniPlayerCard(shell);
        if (card == null) return const SizedBox.shrink();
        // The popup is a window of its own, with no theme or look above it.
        return PlatformTheme(
          data: DialogWindowContent.skinThemeOf(shell),
          child: PlatformLookPreview(child: TrayPopupCard(card: card)),
        );
      },
    );
  }
}

/// The tray player's panel and controls, in the platform's look and the
/// theme's colors.
@visibleForTesting
class TrayPopupCard extends StatelessWidget {
  const TrayPopupCard({required this.card, super.key});

  final NativePlayerCard card;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // The corners of each platform's own flyouts.
    final radius = switch (PlatformLookScope.of(context)) {
      PlatformLook.fluent => 8.0,
      PlatformLook.yaru => 12.0,
      _ => 14.0,
    };
    return Padding(
      padding: const EdgeInsets.all(4),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: scheme.surface,
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(color: scheme.onSurface.withAlpha(36)),
          boxShadow: const [
            BoxShadow(color: Color(0x66000000), blurRadius: 8),
          ],
        ),
        child: PlatformMaterial(
          type: MaterialType.transparency,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: _Card(
              card: card,
              accent: scheme.primary,
              text: scheme.onSurface,
              muted: scheme.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({
    required this.card,
    required this.accent,
    required this.text,
    required this.muted,
  });

  final NativePlayerCard card;
  final Color accent;
  final Color text;
  final Color muted;

  static String _clock(int seconds) {
    final s = seconds < 0 ? 0 : seconds;
    final hours = s ~/ 3600;
    final minutes = (s % 3600) ~/ 60;
    final rest = (s % 60).toString().padLeft(2, "0");
    return hours > 0
        ? "$hours:${minutes.toString().padLeft(2, "0")}:$rest"
        : "$minutes:$rest";
  }

  @override
  Widget build(BuildContext context) {
    final duration = card.durationSec;
    final known = duration != null && duration > 0;
    final fraction = known ? (card.elapsedSec / duration).clamp(0.0, 1.0) : 0.0;
    final cover = card.artwork;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            if (card.showArtwork) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(
                  PlatformLookScope.of(context) == PlatformLook.fluent ? 4 : 8,
                ),
                child: SizedBox(
                  width: 64,
                  height: 64,
                  child: cover != null
                      ? Image.memory(cover, fit: BoxFit.cover)
                      : ColoredBox(
                          color: text.withAlpha(26),
                          child: PlatformGlyph(
                            Icons.music_note,
                            color: muted,
                            size: 28,
                          ),
                        ),
                ),
              ),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    card.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: text,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      decoration: TextDecoration.none,
                    ),
                  ),
                  if (card.subtitle != null)
                    Text(
                      card.subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: muted,
                        fontSize: 12,
                        decoration: TextDecoration.none,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        if (card.showProgress) ...[
          const SizedBox(height: 12),
          PlatformProgressBar(
            value: fraction,
            minHeight: 4,
            color: accent,
            backgroundColor: text.withAlpha(46),
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _Time(
                muted: muted,
                card.hasTracks ? _clock(card.elapsedSec) : "",
              ),
              _Time(muted: muted, known ? _clock(duration) : ""),
            ],
          ),
        ],
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _Button(
              icon: Icons.shuffle,
              size: 16,
              color: card.shuffle ? accent : muted,
              onTap: card.onShuffle,
            ),
            const SizedBox(width: 14),
            _Button(
              icon: Icons.skip_previous,
              size: 22,
              color: text,
              enabled: card.hasTracks,
              onTap: card.onPrevious,
            ),
            const SizedBox(width: 8),
            _Button(
              icon: card.playing
                  ? Icons.pause_circle_filled
                  : Icons.play_circle_filled,
              size: 30,
              color: accent,
              enabled: card.hasTracks,
              onTap: card.onTogglePlay,
            ),
            const SizedBox(width: 8),
            _Button(
              icon: Icons.skip_next,
              size: 22,
              color: text,
              enabled: card.hasTracks,
              onTap: card.onNext,
            ),
            const SizedBox(width: 14),
            _Button(
              icon: card.repeatMode < 0 ? Icons.repeat_one : Icons.repeat,
              size: 16,
              color: card.repeatMode != 0 ? accent : muted,
              onTap: card.onRepeat,
            ),
          ],
        ),
      ],
    );
  }
}

class _Time extends StatelessWidget {
  const _Time(this.value, {required this.muted});

  final String value;
  final Color muted;

  @override
  Widget build(BuildContext context) => Text(
    value,
    style: TextStyle(
      color: muted,
      fontSize: 11,
      decoration: TextDecoration.none,
      fontFeatures: const [FontFeature.tabularFigures()],
    ),
  );
}

class _Button extends StatelessWidget {
  const _Button({
    required this.icon,
    required this.size,
    required this.color,
    required this.onTap,
    this.enabled = true,
  });

  final IconData icon;
  final double size;
  final Color color;
  final VoidCallback onTap;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final drawn = enabled ? color : color.withAlpha(90);
    // Room for the glyph and the padding Fluent's button adds around it.
    return SizedBox.square(
      dimension: size + 16,
      child: PlatformIconButton(
        onPressed: enabled ? onTap : null,
        iconSize: size,
        color: drawn,
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints(),
        style: const ButtonStyle(
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        icon: PlatformGlyph(icon, size: size, color: drawn),
      ),
    );
  }
}

/// Asks KWin, through a script it runs, to put the tray popup beside the
/// pointer: on Wayland a client cannot place its own windows.
class _KWinPlacer {
  const _KWinPlacer(this._name);

  static const String _source = '''
function place(w) {
  if (w.caption !== "Amped Tray Popup") return;
  var cursor = workspace.cursorPos;
  var area = workspace.clientArea(KWin.MaximizeArea, workspace.activeScreen, workspace.currentDesktop);
  var g = w.frameGeometry;
  var margin = 8;
  var x = cursor.x - g.width / 2;
  x = Math.max(area.x + margin, Math.min(x, area.x + area.width - g.width - margin));
  var below = cursor.y < area.y + area.height / 2;
  var y = below ? cursor.y + margin : cursor.y - g.height - margin;
  y = Math.max(area.y + margin, Math.min(y, area.y + area.height - g.height - margin));
  w.frameGeometry = {x: x, y: y, width: g.width, height: g.height};
}
workspace.windowAdded.connect(place);
''';

  final String _name;

  static Future<_KWinPlacer?> load() async {
    try {
      const name = "amped-tray-popup";
      final file = File("${Directory.systemTemp.path}/$name.js");
      await file.writeAsString(_source);
      final loaded = await _call("loadScript", [file.path, name]);
      if (loaded.exitCode != 0) return null;
      final id = RegExp(r"-?\d+").firstMatch("${loaded.stdout}")?.group(0);
      if (id == null || id == "-1") return null;
      await Process.run("gdbus", [
        "call",
        "--session",
        "--dest",
        "org.kde.KWin",
        "--object-path",
        "/Scripting/Script$id",
        "--method",
        "org.kde.kwin.Script.run",
      ]);
      return const _KWinPlacer(name);
    } on Object {
      return null;
    }
  }

  static Future<ProcessResult> _call(String method, List<String> args) =>
      Process.run("gdbus", [
        "call",
        "--session",
        "--dest",
        "org.kde.KWin",
        "--object-path",
        "/Scripting",
        "--method",
        "org.kde.kwin.Scripting.$method",
        ...args,
      ]);

  Future<void> unload() async {
    try {
      await _call("unloadScript", [_name]);
    } on Object {
      // Nothing to do: the script goes away with the session.
    }
  }
}
