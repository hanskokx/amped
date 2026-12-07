import "package:amped_preset/amped_preset.dart";
import "package:flutter/foundation.dart";

/// How many samples of each channel the engine is fed: the latest, as the
/// decoder gave them, before the volume.
const int audioWindow = 1024;

/// What the previews react to.
enum SoundSource {
  /// The demo signal, made here.
  demo,

  /// A sound file the user chose.
  file,

  /// The microphone, where there is one.
  microphone,

  /// What the app is playing, where the studio is in the app.
  live,
}

/// The preview's sound. The engine is fed as the app feeds it, with the
/// latest samples of the two channels. This holds the demo signal and a
/// file the user chose, and keeps time by them; a host adds what it can on
/// top: playing the sound, the microphone, or what the app is playing.
class StudioAudio extends ChangeNotifier {
  late final StereoSound _demo = demoSignal();
  StereoSound? _file;

  SoundSource _source = SoundSource.demo;

  SoundSource get source => _source;

  /// The name of the user's file, once one is loaded.
  String? get fileName => _fileName;
  String? _fileName;

  /// How far into the sound the preview is, in seconds.
  double position = 0;

  bool _audible = false;
  double _volume = 0.5;
  bool _paused = false;

  /// Whether the sound is also heard. Silent, the preview reacts all the
  /// same.
  bool get audible => _audible;

  double get volume => _volume;

  bool get paused => _paused;

  bool get hasFile => _file != null;

  /// Whether the sound can be heard.
  bool get canHear => false;

  /// Whether the microphone can be listened to.
  bool get canUseMicrophone => false;

  /// Whether the app's own sound can be followed.
  bool get canFollowApp => false;

  StereoSound? get _sound => switch (_source) {
    SoundSource.demo => _demo,
    SoundSource.file => _file,
    SoundSource.microphone || SoundSource.live => null,
  };

  /// The title the song has, where the sound is the app's.
  String? get liveTitle => null;

  int get positionSeconds => switch (_source) {
    SoundSource.live => livePosition,
    _ => _sound == null ? 0 : position.floor(),
  };

  int get lengthSeconds => switch (_source) {
    SoundSource.live => liveLength,
    _ => _sound?.seconds.floor() ?? 0,
  };

  /// How far along the app's song is, in seconds, and how long it is.
  @protected
  int get livePosition => 0;

  @protected
  int get liveLength => 0;

  /// The latest samples of what the app plays, or null for silence.
  @protected
  (Float32List, Float32List)? liveSamples() => null;

  /// Decodes the bytes of a sound file. Throws when it can't.
  @protected
  Future<StereoSound> decode(String name, Uint8List bytes) =>
      throw UnsupportedError("This studio can't read sound files.");

  /// Called when the sound is to be played again from [position], or not.
  @protected
  void restartPlayback() {}

  /// Called when the source is the microphone, and the user asked for it.
  /// Throws when it can't be used.
  @protected
  Future<void> openMicrophone() =>
      throw UnsupportedError("This studio can't listen.");

  /// Called when the microphone is let go.
  @protected
  void closeMicrophone() {}

  /// The latest samples of the microphone.
  @protected
  (Float32List, Float32List)? microphoneSamples() => null;

  /// The sound is heard, or not. Call it from a click.
  Future<void> setAudible(bool value) async {
    _audible = value;
    await prepareToHear();
    restartPlayback();
    notifyListeners();
  }

  /// Gets the means of playing ready: browsers want a click first.
  @protected
  Future<void> prepareToHear() async {}

  void setVolume(double value) {
    _volume = value;
    volumeChanged();
  }

  @protected
  void volumeChanged() {}

  void setPaused(bool value) {
    if (_paused == value) return;
    _paused = value;
    restartPlayback();
  }

  /// The sound that plays now, for the host to play: the two channels and
  /// the rate.
  StereoSound? get playing => _sound;

  /// Takes in the user's sound file.
  Future<void> loadFile(String name, Uint8List bytes) async {
    final sound = await decode(name, bytes);
    if (sound.left.length < audioWindow) {
      throw StateError("The file is too short.");
    }
    _file = sound;
    _fileName = name;
    closeMicrophone();
    _source = SoundSource.file;
    position = 0;
    restartPlayback();
    notifyListeners();
  }

  /// Switches to the demo signal, the loaded file or the app's sound.
  void use(SoundSource next) {
    assert(next != SoundSource.microphone, "Use useMicrophone.");
    closeMicrophone();
    _source = next;
    position = 0;
    restartPlayback();
    notifyListeners();
  }

  /// Asks for the microphone, and listens to it. Call it from a click.
  Future<void> useMicrophone() async {
    await openMicrophone();
    _source = SoundSource.microphone;
    restartPlayback();
    notifyListeners();
  }

  /// Moves on [seconds]; a host that plays the sound sets [position] from
  /// the player's own clock instead.
  void advance(double seconds) {
    position += seconds;
    final sound = _sound;
    if (sound != null) position %= sound.seconds;
  }

  /// The latest samples of the two channels.
  (Float32List, Float32List) latest() {
    final left = Float32List(audioWindow), right = Float32List(audioWindow);
    final sound = _sound;
    if (sound != null) {
      final length = sound.left.length;
      final end = (position * sound.sampleRate).floor();
      for (var i = 0; i < audioWindow; i++) {
        final at = (end - audioWindow + i) % length;
        left[i] = sound.left[at];
        right[i] = sound.right[at];
      }
    } else {
      final samples = _source == SoundSource.microphone
          ? microphoneSamples()
          : liveSamples();
      if (samples != null) return samples;
    }
    return (left, right);
  }
}
