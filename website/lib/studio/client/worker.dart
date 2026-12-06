/// Runs the preview's preset off the page's own thread, so that a heavy one
/// can't hold up the editor. It is the same engine the app runs in an isolate.
library;

import 'dart:convert';
import 'dart:js_interop';

import 'package:amped_preset/amped_preset.dart';
import 'package:universal_web/web.dart' as web;

import 'messages.dart';

class _Context implements VisContext {
  @override
  String title = '';

  @override
  int positionSeconds = 0;

  @override
  int lengthSeconds = 0;
}

void runWorker() {
  final scope = globalContext as web.DedicatedWorkerGlobalScope;
  final context = _Context();
  PresetVisPlugin? plugin;
  VisSurface? surface;
  var run = -1;
  // The preview's own time, which stops when it is paused.
  var now = Duration.zero;

  scope.onmessage = ((web.MessageEvent event) {
    final message = event.data as Message;
    try {
      switch (message.t) {
        case 'load':
          run = message.run;
          plugin = null;
          final loaded = PresetVisPlugin(
            'studio',
            Preset.parse(message.source),
            clock: () => now,
          )..loadConfig(jsonDecode(message.config));
          if (!loaded.modules.single.init(context)) throw StateError('The preset did not start.');
          plugin = loaded;
          scope.postMessage(Message(t: 'loaded', run: run));
        case 'frame':
          final running = plugin;
          if (running == null || message.run != run) return;
          final watch = Stopwatch()..start();
          now = Duration(microseconds: (message.time * 1e6).round());
          context
            ..title = message.title ?? ''
            ..positionSeconds = message.position
            ..lengthSeconds = message.length;
          final module = running.modules.single as VisTitledModule;
          module.titleAge = message.titleAge;
          // Sent only when it changes.
          if (message.mask case final mask?) {
            module.titleMask = VisTitleMask(
              title: mask.title,
              alpha: mask.alpha.toDart,
              width: mask.width,
              height: mask.height,
              margin: mask.margin,
            );
          }
          var target = surface;
          if (target == null || target.width != message.width || target.height != message.height) {
            target = surface = VisSurface(message.width, message.height);
          }
          final left = message.left?.toDart, right = message.right?.toDart;
          module.render(
            left == null || right == null ? VisFrame.silent() : VisFrame.analyze(left, right),
            target,
          );
          final style = module.titleStyle;
          // A copy to give away: the surface keeps its own.
          final pixels = target.pixels.buffer.asUint8List().sublist(0).buffer.toJS;
          scope.postMessage(
            Message(
              t: 'picture',
              run: run,
              pixels: pixels,
              width: target.width,
              height: target.height,
              title: target.title,
              style: TitleStyle(
                x: style.x,
                y: style.y,
                align: style.align,
                size: style.size,
                color: style.color,
                alpha: style.alpha,
              ),
              overBudget: running.overBudget,
              milliseconds: watch.elapsedMicroseconds / 1000,
            ),
            [pixels].toJS,
          );
      }
    } on Object catch (error) {
      // Without an answer the page would wait for this one for good.
      plugin = null;
      scope.postMessage(Message(t: 'failed', run: message.run, reason: '$error'));
    }
  }).toJS;
}
