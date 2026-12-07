import "dart:async";
import "dart:isolate";
import "dart:typed_data";

import "package:amped_preset/amped_preset.dart";

import "renderer.dart";

/// Draws in an isolate of its own, as the app does.
class IsolatePreviewRenderer implements PreviewRenderer {
  Isolate? _isolate;
  SendPort? _commands;
  ReceivePort? _replies;
  StreamSubscription<Object?>? _subscription;
  Completer<Object?>? _pending;
  Future<void>? _starting;

  Future<void> _start() async {
    final replies = ReceivePort();
    _replies = replies;
    final ready = Completer<SendPort>();
    _subscription = replies.listen((message) {
      if (message is SendPort) {
        ready.complete(message);
        return;
      }
      final pending = _pending;
      _pending = null;
      pending?.complete(message);
    });
    _isolate = await Isolate.spawn(_entry, replies.sendPort);
    _commands = await ready.future;
  }

  Future<Object?> _ask(List<Object?> message) async {
    await (_starting ??= _start());
    final commands = _commands;
    if (commands == null) throw const RenderFailure("The preview stopped.");
    final pending = _pending = Completer<Object?>();
    commands.send(message);
    return pending.future;
  }

  @override
  Future<void> load(String source, Object? config) async {
    final reply = await _ask(["load", source, config]);
    if (reply is String) throw RenderFailure(reply);
    if (reply != true) throw const RenderFailure("The preset did not start.");
  }

  @override
  Future<RenderedFrame> frame(FrameRequest request) async {
    final reply = await _ask([
      "frame",
      request.time,
      request.left,
      request.right,
      request.width,
      request.height,
      request.title,
      request.position,
      request.length,
      request.titleAge,
      request.mask,
    ]);
    if (reply is String) throw RenderFailure(reply);
    if (reply is! List) throw const RenderFailure("The preview stopped.");
    return RenderedFrame(
      pixels: (reply[0]! as TransferableTypedData).materialize().asUint8List(),
      width: reply[1]! as int,
      height: reply[2]! as int,
      title: reply[3] as String?,
      style: reply[4]! as VisTitleStyle,
      overBudget: reply[5]! as bool,
      milliseconds: reply[6]! as double,
    );
  }

  @override
  void abandon() {
    _isolate?.kill(priority: Isolate.immediate);
    _isolate = null;
    _commands = null;
    _starting = null;
    unawaited(_subscription?.cancel());
    _replies?.close();
    _subscription = null;
    _replies = null;
    final pending = _pending;
    _pending = null;
    pending?.complete("The preview stopped.");
  }

  @override
  void dispose() => abandon();
}

class _Context implements VisContext {
  @override
  String title = "";

  @override
  int positionSeconds = 0;

  @override
  int lengthSeconds = 0;
}

void _entry(SendPort replies) {
  final commands = ReceivePort();
  replies.send(commands.sendPort);
  final context = _Context();
  PresetVisPlugin? plugin;
  VisSurface? surface;
  var now = Duration.zero;
  commands.listen((Object? message) {
    final m = message! as List<Object?>;
    try {
      switch (m[0]) {
        case "load":
          plugin = null;
          final loaded = PresetVisPlugin(
            "studio",
            Preset.parse(m[1]! as String),
            clock: () => now,
          )..loadConfig(m[2]);
          if (!loaded.modules.single.init(context)) {
            replies.send("The preset did not start.");
            return;
          }
          plugin = loaded;
          replies.send(true);
        case "frame":
          final running = plugin;
          if (running == null) {
            replies.send("The preset isn't running.");
            return;
          }
          final watch = Stopwatch()..start();
          now = Duration(microseconds: ((m[1]! as double) * 1e6).round());
          context
            ..title = m[6]! as String
            ..positionSeconds = m[7]! as int
            ..lengthSeconds = m[8]! as int;
          final module = running.modules.single as VisTitledModule;
          module.titleAge = m[9]! as double;
          if (m[10] case final VisTitleMask mask) module.titleMask = mask;
          final width = m[4]! as int, height = m[5]! as int;
          var target = surface;
          if (target == null ||
              target.width != width ||
              target.height != height) {
            target = surface = VisSurface(width, height);
          }
          module.render(
            VisFrame.analyze(m[2]! as Float32List, m[3]! as Float32List),
            target,
          );
          replies.send([
            TransferableTypedData.fromList([target.pixels]),
            width,
            height,
            target.title,
            module.titleStyle,
            running.overBudget,
            watch.elapsedMicroseconds / 1000,
          ]);
      }
    } on Object catch (error) {
      plugin = null;
      replies.send("$error");
    }
  });
}
