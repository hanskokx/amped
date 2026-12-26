import "dart:async";

import "package:amped_l10n/amped_l10n.dart";
import "package:amped_logging/amped_logging.dart";
import "package:flutter/foundation.dart";
import "package:flutter/services.dart";
import "package:material_ui/material_ui.dart";

import "../player/album_art.dart";
import "../player/player_state.dart";
import "device_bridge.dart";

/// Turns an iPhone's screen down to the cover and what plays while a cast keeps it on: after
/// [idle] without a touch, until it is tapped. The tap reaches nothing else.
class CastDimmer extends StatefulWidget {
  const CastDimmer({
    required this.awake,
    required this.player,
    required this.art,
    required this.bridge,
    required this.child,
    super.key,
  });

  /// Whether a cast is keeping the phone awake.
  final ValueListenable<bool> awake;
  final PlayerState player;
  final NowPlayingArt art;
  final DeviceBridge bridge;
  final Widget child;

  static const idle = Duration(seconds: 30);
  static const coverKey = ValueKey("cast-dimmer-cover");

  @override
  State<CastDimmer> createState() => _CastDimmerState();
}

class _CastDimmerState extends State<CastDimmer> {
  late final AppLifecycleListener _lifecycle;
  Timer? _idle;
  bool _dimmed = false;
  bool _front = true;

  @override
  void initState() {
    super.initState();
    widget.awake.addListener(_restart);
    _lifecycle = AppLifecycleListener(
      // The brightness is the whole phone's, so it goes back on leaving.
      onInactive: () {
        _front = false;
        _restart();
      },
      onResume: () {
        _front = true;
        _restart();
      },
    );
    _restart();
  }

  @override
  void dispose() {
    _idle?.cancel();
    widget.awake.removeListener(_restart);
    _lifecycle.dispose();
    if (_dimmed) unawaited(_tell(false));
    super.dispose();
  }

  /// Lights the screen and starts counting again.
  void _restart() {
    _idle?.cancel();
    _setDimmed(false);
    if (widget.awake.value && _front) _idle = Timer(CastDimmer.idle, _dim);
  }

  void _dim() {
    // Touches on the keyboard never reach the app.
    if (MediaQuery.viewInsetsOf(context).bottom > 0) return _restart();
    _setDimmed(true);
  }

  void _setDimmed(bool dimmed) {
    if (dimmed == _dimmed || !mounted) return;
    setState(() => _dimmed = dimmed);
    unawaited(_tell(dimmed));
  }

  Future<void> _tell(bool dimmed) async {
    // The status bar would be the brightest thing left.
    unawaited(
      SystemChrome.setEnabledSystemUIMode(
        dimmed ? SystemUiMode.immersive : SystemUiMode.edgeToEdge,
      ),
    );
    try {
      await widget.bridge.setScreenDim(dimmed);
    } on Object catch (error) {
      Arcane.log(
        "Could not set the screen's brightness",
        level: Level.warning,
        module: "CastDimmer",
        metadata: {"dimmed": dimmed, "error": "$error"},
      );
    }
  }

  void _touched(PointerEvent event) {
    if (!_dimmed) _restart();
  }

  @override
  Widget build(BuildContext context) => Listener(
    behavior: HitTestBehavior.translucent,
    onPointerDown: _touched,
    onPointerMove: _touched,
    onPointerUp: _touched,
    child: Stack(
      fit: StackFit.expand,
      children: [
        ExcludeSemantics(excluding: _dimmed, child: widget.child),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 600),
          child: _dimmed
              ? Semantics(
                  key: CastDimmer.coverKey,
                  button: true,
                  label: AppLocalizations.of(context).mobileCastDimmed,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: _restart,
                    child: _Cover(player: widget.player, art: widget.art),
                  ),
                )
              : const SizedBox.shrink(),
        ),
      ],
    ),
  );
}

/// The cover, title and artist on black, moved now and then to spare an OLED screen.
class _Cover extends StatefulWidget {
  const _Cover({required this.player, required this.art});

  final PlayerState player;
  final NowPlayingArt art;

  @override
  State<_Cover> createState() => _CoverState();
}

class _CoverState extends State<_Cover> {
  static const _places = [
    Alignment(-0.3, -0.2),
    Alignment(0.3, 0.2),
    Alignment(0.3, -0.2),
    Alignment(-0.3, 0.2),
  ];

  late final Timer _move;
  int _place = 0;

  @override
  void initState() {
    super.initState();
    _move = Timer.periodic(
      const Duration(minutes: 1),
      (_) => setState(() => _place = (_place + 1) % _places.length),
    );
  }

  @override
  void dispose() {
    _move.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: Colors.black,
    child: AnimatedAlign(
      duration: const Duration(seconds: 2),
      alignment: _places[_place],
      child: FractionallySizedBox(
        widthFactor: 0.8,
        heightFactor: 0.7,
        child: ListenableBuilder(
          listenable: Listenable.merge([widget.player, widget.art]),
          builder: (context, _) {
            final image = widget.art.image;
            final entry = widget.player.playlist.currentEntry;
            final artist = entry?.artist;
            return Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Flexible(
                  child: image == null
                      ? Image.asset("assets/icons/fallback_cover.png")
                      : RawImage(image: image, fit: BoxFit.contain),
                ),
                if (entry != null) ...[
                  const SizedBox(height: 24),
                  _Line(entry.trackTitle ?? entry.playingTitle, size: 20),
                  if (artist != null)
                    _Line(artist, size: 16, color: Colors.white70),
                ],
              ],
            );
          },
        ),
      ),
    ),
  );
}

/// A line under the cover, white on the black whatever the theme.
class _Line extends StatelessWidget {
  const _Line(this.text, {required this.size, this.color = Colors.white});

  final String text;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => Text(
    text,
    maxLines: 2,
    overflow: TextOverflow.ellipsis,
    textAlign: TextAlign.center,
    style: TextStyle(
      fontSize: size,
      color: color,
      decoration: TextDecoration.none,
    ),
  );
}
