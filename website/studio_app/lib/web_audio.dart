/// The preview's sound in a browser: the file is read and decoded here, and
/// nothing is ever sent anywhere.
library;

import "dart:js_interop";
import "dart:typed_data";

import "package:amped_preset/amped_preset.dart";
import "package:amped_vis_studio/amped_vis_studio.dart";
import "package:web/web.dart" as web;

class WebAudio extends StudioAudio {
  /// Made on the first click that needs it, as browsers require.
  web.AudioContext? _context;
  web.GainNode? _gain;
  web.AudioBufferSourceNode? _node;

  /// When [_node] was at the start of its sound, on the context's clock.
  double _startedAt = 0;

  web.MediaStream? _stream;
  web.MediaStreamAudioSourceNode? _streamNode;
  List<web.AnalyserNode> _analysers = const [];

  @override
  bool get canHear => true;

  @override
  bool get canUseMicrophone => true;

  web.AudioContext _open() {
    var context = _context;
    if (context == null) {
      context = _context = web.AudioContext();
      _gain = context.createGain()
        ..gain.value = volume
        ..connect(context.destination);
    }
    return context;
  }

  @override
  Future<void> prepareToHear() async {
    if (audible) await _open().resume().toDart;
  }

  @override
  void volumeChanged() => _gain?.gain.value = volume;

  @override
  void restartPlayback() {
    _node?.stop();
    _node?.disconnect();
    _node = null;
    final sound = playing;
    final context = _context;
    if (!audible || paused || sound == null || context == null) return;
    final buffer = context.createBuffer(2, sound.left.length, sound.sampleRate);
    buffer.copyToChannel(sound.left.toJS, 0);
    buffer.copyToChannel(sound.right.toJS, 1);
    final node = context.createBufferSource()
      ..buffer = buffer
      ..loop = true;
    node.connect(_gain!);
    final offset = position % sound.seconds;
    node.start(0, offset);
    _startedAt = context.currentTime - offset;
    _node = node;
  }

  @override
  Future<StereoSound> decode(String name, Uint8List bytes) async {
    // Decoding needs no permission to play, unlike an AudioContext.
    final decoder = web.OfflineAudioContext(2.toJS, 1, 44100);
    final buffer = await decoder
        .decodeAudioData(Uint8List.fromList(bytes).buffer.toJS)
        .toDart;
    final left = buffer.getChannelData(0).toDart;
    final right = buffer.numberOfChannels > 1
        ? buffer.getChannelData(1).toDart
        : left;
    return StereoSound(left, right, buffer.sampleRate.round());
  }

  @override
  Future<void> openMicrophone() async {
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
    closeMicrophone();
    final context = _open();
    await context.resume().toDart;
    final node = context.createMediaStreamSource(stream);
    // A single microphone is heard in both channels.
    final both = context.createGain()
      ..channelCount = 2
      ..channelCountMode = "explicit"
      ..channelInterpretation = "speakers";
    final splitter = context.createChannelSplitter(2);
    node.connect(both);
    both.connect(splitter);
    _analysers = [
      for (var channel = 0; channel < 2; channel++)
        context.createAnalyser()..fftSize = audioWindow * 2,
    ];
    for (var channel = 0; channel < 2; channel++) {
      splitter.connect(_analysers[channel], channel);
    }
    _stream = stream;
    _streamNode = node;
  }

  @override
  void closeMicrophone() {
    final stream = _stream;
    if (stream == null) return;
    for (final track in stream.getTracks().toDart) {
      track.stop();
    }
    _streamNode?.disconnect();
    _stream = null;
    _streamNode = null;
    _analysers = const [];
  }

  @override
  (Float32List, Float32List)? microphoneSamples() {
    if (_analysers.length != 2) return null;
    final left = Float32List(audioWindow), right = Float32List(audioWindow);
    for (final (channel, out) in [left, right].indexed) {
      final heard = Float32List(audioWindow * 2).toJS;
      _analysers[channel].getFloatTimeDomainData(heard);
      out.setRange(0, audioWindow, heard.toDart, audioWindow);
    }
    return (left, right);
  }

  /// Moves on, by the sound's own clock while it is heard so that the
  /// picture keeps with it.
  @override
  void advance(double seconds) {
    final context = _context;
    if (_node != null && context != null && context.state == "running") {
      position = context.currentTime - _startedAt;
      final sound = playing;
      if (sound != null) position %= sound.seconds;
    } else {
      super.advance(seconds);
    }
  }

  @override
  void dispose() {
    closeMicrophone();
    _node?.stop();
    _context?.close();
    super.dispose();
  }
}
