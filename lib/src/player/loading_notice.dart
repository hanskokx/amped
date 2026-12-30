import "package:amped_library/amped_library.dart";
import "package:flutter/foundation.dart";

import "playback_outputs.dart";

/// Says whether a track that is not on this machine is still loading.
class LoadingNotice {
  /// Merges what the audio engine of [outputs] says with what the player
  /// knows: how the copy in [buffering] is coming along, and whether the login
  /// of a share is being tried on the server ([checkingLogin]).
  LoadingNotice({
    required this._outputs,
    required this._buffering,
    required this._checkingLogin,
  }) {
    _outputs.audio.loading.addListener(_loadingChanged);
    _checkingLogin.addListener(_loadingChanged);
    _buffering.addListener(_bufferingChanged);
  }

  final PlaybackOutputs _outputs;
  final ValueListenable<RemoteProgress?> _buffering;
  final ValueListenable<bool> _checkingLogin;
  final ValueNotifier<bool> _isLoading = ValueNotifier(false);

  /// Whether a track that is not on this machine is still loading — a URL
  /// downloading, a live stream connecting — so a simple notice can say the
  /// audio has not started yet. False while casting, while one track
  /// crosses over into the next, and while a copy from a network share shows
  /// its progress, which says more.
  ValueListenable<bool> get isLoading => _isLoading;

  void _loadingChanged() {
    _isLoading.value =
        (_outputs.audio.loading.value || _checkingLogin.value) &&
        !_outputs.casting &&
        !_outputs.audio.crossfading &&
        _buffering.value == null;
  }

  /// The detailed progress of a network-share copy takes the place of the
  /// simple notice while it runs.
  void _bufferingChanged() {
    if (_buffering.value != null) _isLoading.value = false;
  }

  /// Stops following the player.
  void dispose() {
    _outputs.audio.loading.removeListener(_loadingChanged);
    _checkingLogin.removeListener(_loadingChanged);
    _buffering.removeListener(_bufferingChanged);
    _isLoading.dispose();
  }
}
