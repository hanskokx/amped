import 'dart:js_interop';
import 'dart:typed_data';

import 'package:amped_preset/amped_preset.dart';
import 'package:amped_website/studio/client/preview.dart';
import 'package:universal_web/web.dart' as web;

import 'preset_preview_stub.dart' show PreviewControl;

export 'preset_preview_stub.dart' show PreviewControl;

/// How many samples of each channel the engine is given, as the app does.
const int _window = 1024;

/// Runs [source] on [canvas] to the studio's own demo sound, only while the
/// canvas is on screen, and returns how to stop it and how to pause it. With [still] it draws one
/// frame and stops, for visitors who ask for less motion.
PreviewControl runPreview(Object canvas, String source, {required bool still}) {
  final preview = StudioPreview(canvas as web.HTMLCanvasElement);
  final sound = demoSignal();

  var stopped = false;
  var loadStarted = false;
  var loaded = false;
  var visible = false;
  var looping = false;
  var paused = false;
  double? lastTick;
  var time = 0.0;
  late final JSFunction tick;

  (Float32List, Float32List) samples() {
    final left = Float32List(_window), right = Float32List(_window);
    final length = sound.left.length;
    final end = ((time % sound.seconds) * sound.sampleRate).floor();
    for (var i = 0; i < _window; i++) {
      final at = (end - _window + i) % length;
      left[i] = sound.left[at];
      right[i] = sound.right[at];
    }
    return (left, right);
  }

  void draw() => preview.draw(
    time: time,
    samples: samples(),
    title: '',
    position: 0,
    length: 0,
    titleAge: time,
  );

  void schedule() {
    if (stopped || looping || paused || still || !visible || !loaded) return;
    looping = true;
    lastTick = null;
    web.window.requestAnimationFrame(tick);
  }

  tick = ((double milliseconds) {
    if (stopped || paused || !visible) {
      looping = false;
      return;
    }
    final now = milliseconds / 1000;
    time += (now - (lastTick ?? now)).clamp(0.0, 0.25);
    lastTick = now;
    if (preview.idle) draw();
    web.window.requestAnimationFrame(tick);
  }).toJS;

  preview
    ..onLoaded = () {
      loaded = true;
      if (still) {
        // A frame well into the preset, where it has something to show.
        time = 1.3;
        draw();
      } else {
        schedule();
      }
    }
    ..onFailed = (reason, {required slow}) {
      stopped = true;
      web.console.error('The preset preview stopped: $reason'.toJS);
    };

  final observer = web.IntersectionObserver(
    ((JSArray<web.IntersectionObserverEntry> entries, web.IntersectionObserver _) {
      visible = entries.toDart.last.isIntersecting;
      if (!visible) return;
      if (!loadStarted) {
        loadStarted = true;
        preview.load(source, '{}');
      } else {
        schedule();
      }
    }).toJS,
  )..observe(canvas);

  // The picture is kept to the canvas's size, which changes with the window.
  final resize = web.ResizeObserver(
    ((JSArray<web.ResizeObserverEntry> _, web.ResizeObserver _) => preview.paint()).toJS,
  )..observe(canvas);

  return (
    stop: () {
      stopped = true;
      observer.disconnect();
      resize.disconnect();
      preview.stop();
    },
    pause: (value) {
      paused = value;
      // Where it was left, it picks up again.
      if (!paused) schedule();
    },
  );
}
