import "dart:async";

import "package:amped_core/amped_core.dart";
import "package:amped_skins/amped_skins.dart";
import "package:amped_storage/amped_storage.dart";
import "package:amped_visualization/amped_visualization.dart";
import "package:amped_wasabi/amped_wasabi.dart";
import "package:flutter/foundation.dart" show VoidCallback;

import "../player/player_state.dart";
import "modern_host.dart";
import "modern_video.dart";
import "vis_controller.dart";
import "window_geometry.dart";

/// The scripts of the active modern skin: starting them when such a skin
/// comes up, stopping the previous skin's (which saves their settings as they
/// unload), and moving the video and the visualization to where the new skin
/// shows them.
class ModernScripts {
  ModernScripts({
    required this.skins,
    required this.player,
    required this.vis,
    required this.host,
    required this.modernVideo,
    required this.visualization,
    required this.geometry,
    required this._scriptsChanged,
    required this._followSkinEq,
    required this._playerChanged,
    required this._changed,
    required this._stopped,
  });

  final SkinManager skins;
  final PlayerState player;
  final VisHost vis;
  final ShellWasabiHost host;
  final ModernVideo modernVideo;
  final VisController visualization;
  final WindowGeometry geometry;

  /// The scripts moved or resized something.
  final VoidCallback _scriptsChanged;

  /// The skin's scripts decide whether the skin shows the equalizer itself.
  final VoidCallback _followSkinEq;
  final VoidCallback _playerChanged;
  final VoidCallback _changed;

  /// The scripts were stopped, and what the app kept of them goes.
  final VoidCallback _stopped;

  /// The active modern skin's running scripts; null with a classic skin.
  WasabiScriptRuntime? runtime;

  WasabiSkinData? _scriptedSkin;

  /// The skin changed: when it is another modern skin's data, the video and
  /// the visualization go where the new skin shows them: in their windows for
  /// a classic skin, in the drawer for a modern one. The old skin's slots
  /// giving them up (they detach after the next frame) must not end them.
  void skinChanged() {
    if (identical(skins.current.wasabi, _scriptedSkin)) return;
    final video = player.videoPlaying || modernVideo.shown;
    final visualizing = vis.isRunning;
    if (video) modernVideo.skinChanging();
    if (visualizing) visualization.skinChanging();
    unawaited(start(video: video, visualization: visualizing));
  }

  /// Shows the video, or the visualization when there is no video, in the way
  /// the skin that has just come up shows them. A modern skin has one place
  /// for both (its scripts open it), so the video comes first.
  void _showComponentsAfterSkinChange({
    required bool video,
    required bool visualization,
  }) {
    if (video) {
      modernVideo.skinChanged();
      if (player.videoOpen) {
        _playerChanged();
      } else {
        player.setVideoOpen(true);
      }
    } else if (visualization) {
      runtime?.cancelsComponent(wasabiVisGuid, goingVisible: true);
    }
  }

  /// Runs the active modern skin's scripts, stopping the previous skin's.
  Future<void> start({bool video = false, bool visualization = false}) async {
    stop();
    final current = skins.current;
    _scriptedSkin = current.wasabi;
    if (current is! ModernSkin) {
      _showComponentsAfterSkinChange(
        video: video,
        visualization: visualization,
      );
      return;
    }
    host.prefs ??= Injector.instance<KeyValueStore>();
    if (!identical(skins.current, current)) return;
    // The sizes the user dragged resizable layouts to.
    current.restoreSizes();
    geometry.fitLayoutsToDisplay(current);
    runtime = WasabiScriptRuntime(skin: current.data, host: host)
      ..addListener(_scriptsChanged)
      ..start();
    _followSkinEq();
    _showComponentsAfterSkinChange(video: video, visualization: visualization);
    // The skin may have been left detached by an earlier run.
    this.visualization.followDetached();
    _playerChanged();
    _changed();
  }

  /// Stops the running scripts, which save their settings as they unload.
  void stop() {
    final scripts = runtime;
    runtime = null;
    modernVideo.scriptsStopped();
    _stopped();
    scripts
      ?..removeListener(_scriptsChanged)
      ..dispose();
  }
}
