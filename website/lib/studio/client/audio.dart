/// The preview's sound. The engine is fed as the app feeds it: the latest
/// 1024 samples of each channel as the decoder gave them, before the volume.
/// Nothing is ever sent anywhere.
library;

import 'dart:js_interop';
import 'dart:typed_data';

import 'package:amped_preset/amped_preset.dart';
import 'package:universal_web/web.dart' as web;

const int _window = 1024;

enum SoundSource { demo, file, microphone }

class StudioAudio {
  late final StereoSound _demo = demoSignal();
  StereoSound? _file;

  SoundSource source = SoundSource.demo;

  /// The name of the user's file, once one is loaded.
  String? fileName;

  /// Made on the first click that needs it, as browsers require.
  web.AudioContext? _context;
  web.GainNode? _gain;
  web.AudioBufferSourceNode? _playing;

  /// When [_playing] was at the start of its sound, on the context's clock.
  double _startedAt = 0;

  /// How far into the sound the preview is, in seconds.
  double _position = 0;

  bool _audible = false;
  double _volume = 0.5;
  bool _paused = false;

  web.MediaStream? _microphone;
  web.MediaStreamAudioSourceNode? _microphoneNode;
  List<web.AnalyserNode> _analysers = const [];

  /// Whether the sound is also heard. Silent, the preview reacts all the same.
  bool get audible => _audible;

  bool get hasFile => _file != null;

  StereoSound? get _sound => switch (source) {
    SoundSource.demo => _demo,
    SoundSource.file => _file,
    SoundSource.microphone => null,
  };

  int get positionSeconds => _sound == null ? 0 : _position.floor();
  int get lengthSeconds => _sound?.seconds.floor() ?? 0;

  web.AudioContext _open() {
    var context = _context;
    if (context == null) {
      context = _context = web.AudioContext();
      _gain = context.createGain()
        ..gain.value = _volume
        ..connect(context.destination);
    }
    return context;
  }

  /// Turns hearing the sound on or off. Call it from a click.
  Future<void> setAudible(bool value) async {
    _audible = value;
    if (value) {
      await _open().resume().toDart;
    }
    _restart();
  }

  void setVolume(double value) {
    _volume = value;
    _gain?.gain.value = value;
  }

  void setPaused(bool value) {
    if (_paused == value) return;
    _paused = value;
    _restart();
  }

  /// Starts the sound over from where it is, or stops it, as things stand.
  void _restart() {
    _playing?.stop();
    _playing?.disconnect();
    _playing = null;
    final sound = _sound;
    final context = _context;
    if (!_audible || _paused || sound == null || context == null) return;
    final buffer = context.createBuffer(2, sound.left.length, sound.sampleRate);
    buffer.copyToChannel(sound.left.toJS, 0);
    buffer.copyToChannel(sound.right.toJS, 1);
    final node = context.createBufferSource()
      ..buffer = buffer
      ..loop = true;
    node.connect(_gain!);
    final offset = _position % sound.seconds;
    node.start(0, offset);
    _startedAt = context.currentTime - offset;
    _playing = node;
  }

  /// Takes in the user's audio file. It is read and decoded in the browser.
  Future<void> loadFile(web.File file) async {
    final data = await file.arrayBuffer().toDart;
    // Decoding needs no permission to play, unlike an AudioContext.
    final decoder = web.OfflineAudioContext(2.toJS, 1, 44100);
    final buffer = await decoder.decodeAudioData(data).toDart;
    if (buffer.length < _window) throw StateError('The file is too short.');
    final left = buffer.getChannelData(0).toDart;
    final right = buffer.numberOfChannels > 1 ? buffer.getChannelData(1).toDart : left;
    _file = StereoSound(left, right, buffer.sampleRate.round());
    fileName = file.name;
    _stopMicrophone();
    source = SoundSource.file;
    _position = 0;
    _restart();
  }

  /// Switches to the demo signal or the loaded file.
  void use(SoundSource next) {
    assert(next != SoundSource.microphone);
    _stopMicrophone();
    source = next;
    _position = 0;
    _restart();
  }

  /// Asks for the microphone, and listens to it. Call it from a click. It is
  /// never played back.
  Future<void> useMicrophone() async {
    final stream = await web.window.navigator.mediaDevices
        .getUserMedia(
          web.MediaStreamConstraints(
            audio: web.MediaTrackConstraints(
              echoCancellation: false.toJS,
              noiseSuppression: false.toJS,
              autoGainControl: false.toJS,
            ),
          ),
        )
        .toDart;
    _stopMicrophone();
    final context = _open();
    await context.resume().toDart;
    final node = context.createMediaStreamSource(stream);
    // A single microphone is heard in both channels.
    final both = context.createGain()
      ..channelCount = 2
      ..channelCountMode = 'explicit'
      ..channelInterpretation = 'speakers';
    final splitter = context.createChannelSplitter(2);
    node.connect(both);
    both.connect(splitter);
    _analysers = [
      for (var channel = 0; channel < 2; channel++) context.createAnalyser()..fftSize = _window * 2,
    ];
    for (var channel = 0; channel < 2; channel++) {
      splitter.connect(_analysers[channel], channel);
    }
    _microphone = stream;
    _microphoneNode = node;
    source = SoundSource.microphone;
    _restart();
  }

  void _stopMicrophone() {
    final stream = _microphone;
    if (stream == null) return;
    for (final track in stream.getTracks().toDart) {
      track.stop();
    }
    _microphoneNode?.disconnect();
    _microphone = null;
    _microphoneNode = null;
    _analysers = const [];
  }

  /// Moves on [seconds], by the sound's own clock while it is heard so that
  /// the picture keeps with it.
  void advance(double seconds) {
    final context = _context;
    if (_playing != null && context != null && context.state == 'running') {
      _position = context.currentTime - _startedAt;
    } else {
      _position += seconds;
    }
    final sound = _sound;
    if (sound != null) _position %= sound.seconds;
  }

  /// The latest samples of the two channels.
  (Float32List, Float32List) latest() {
    final left = Float32List(_window), right = Float32List(_window);
    final sound = _sound;
    if (sound != null) {
      final length = sound.left.length;
      final end = (_position * sound.sampleRate).floor();
      for (var i = 0; i < _window; i++) {
        final at = (end - _window + i) % length;
        left[i] = sound.left[at];
        right[i] = sound.right[at];
      }
    } else if (_analysers.length == 2) {
      for (final (channel, out) in [left, right].indexed) {
        final heard = Float32List(_window * 2).toJS;
        _analysers[channel].getFloatTimeDomainData(heard);
        out.setRange(0, _window, heard.toDart, _window);
      }
    }
    return (left, right);
  }
}
