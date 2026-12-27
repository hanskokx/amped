import "dart:async";

import "package:amped_preset/amped_preset.dart";
import "package:amped_vis_studio/amped_vis_studio.dart";
import "package:flutter/foundation.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

/// A renderer that draws nothing.
class StubRenderer implements PreviewRenderer {
  @override
  Future<void> load(String source, Object? config) async {}

  @override
  Future<RenderedFrame> frame(FrameRequest request) =>
      Future.error(const RenderFailure("stub"));

  @override
  void abandon() {}

  @override
  void dispose() {}
}

/// A renderer the test scripts: it records what it is asked, and answers
/// with small frames until told to fail or to hang.
class ScriptRenderer implements PreviewRenderer {
  final List<(String, Object?)> loads = [];
  final List<FrameRequest> requests = [];
  int abandoned = 0;
  bool disposed = false;

  /// What the next load or frame fails with.
  String? failLoad;
  String? failFrame;

  /// Whether a load never answers.
  bool hang = false;

  double milliseconds = 2;
  bool overBudget = false;
  String? title;

  @override
  Future<void> load(String source, Object? config) async {
    loads.add((source, config));
    if (hang) return Completer<void>().future;
    if (failLoad != null) throw RenderFailure(failLoad!);
  }

  @override
  Future<RenderedFrame> frame(FrameRequest request) async {
    requests.add(request);
    if (failFrame != null) throw RenderFailure(failFrame!);
    return RenderedFrame(
      pixels: Uint8List(request.width * request.height * 4),
      width: request.width,
      height: request.height,
      title: title,
      style: const VisTitleStyle(),
      overBudget: overBudget,
      milliseconds: milliseconds,
    );
  }

  @override
  void abandon() => abandoned++;

  @override
  void dispose() => disposed = true;
}

/// Sound that decodes anything of 2048 bytes or more, and records playback.
class FakeAudio extends StudioAudio {
  FakeAudio({this.hear = true, this.microphone = true});

  final bool hear;
  final bool microphone;
  int restarts = 0;
  bool micOpen = false;
  bool decodeFails = false;
  final List<double> volumes = [];

  @override
  bool get canHear => hear;

  @override
  bool get canUseMicrophone => microphone;

  @override
  Future<StereoSound> decode(String name, Uint8List bytes) async {
    if (decodeFails) throw StateError("no");
    final samples = Float32List(bytes.length);
    return StereoSound(samples, samples, 8000);
  }

  @override
  void restartPlayback() => restarts++;

  @override
  Future<void> openMicrophone() async {
    if (!microphone) throw StateError("denied");
    micOpen = true;
  }

  @override
  void closeMicrophone() => micOpen = false;

  @override
  void volumeChanged() => volumes.add(volume);
}

/// A backend that keeps documents in memory.
class FakeBackend extends StudioBackend {
  FakeBackend({
    this.tabs = true,
    this.features_,
    this.initial,
    this.initialLink,
    this.notice,
    this.audio,
  });

  final bool tabs;
  final StudioFeatures? features_;
  final StudioDocument? initial;

  @override
  final SharedPreset? initialLink;
  final String? notice;
  final FakeAudio? audio;

  final List<ScriptRenderer> renderers = [];
  final List<String> events = [];
  StudioAppOpen appOpen = StudioAppOpen.unavailable;
  final StreamController<bool> draggingController =
      StreamController.broadcast();
  final StreamController<bool> fullscreenController =
      StreamController.broadcast();
  final StreamController<void> elsewhereController =
      StreamController.broadcast();
  StudioFile? pickedPreset;
  StudioFile? pickedSound;
  bool wrap = false;
  bool? lastKeepMine;

  final List<String> saved = [];
  bool saves = true;
  final StreamController<StudioFile> dropController =
      StreamController.broadcast();

  @override
  StudioFeatures get features => features_ ?? StudioFeatures(tabs: tabs);

  @override
  StudioDocument? initialDocument() => initial;

  @override
  String? get startNotice => notice;

  @override
  bool get wrapLines => wrap;

  @override
  set wrapLines(bool value) => wrap = value;

  @override
  Stream<bool> get dragging => draggingController.stream;

  @override
  Stream<bool> get fullscreenChanges => fullscreenController.stream;

  @override
  Stream<void> get keptElsewhere => elsewhereController.stream;

  @override
  Future<StudioAppOpen> openInApp(StudioDocument document) async {
    events.add("app ${document.label}");
    return appOpen;
  }

  StudioShare shared = StudioShare.copied;
  final StreamController<SharedPreset> linkController =
      StreamController.broadcast();

  @override
  Stream<SharedPreset> get links => linkController.stream;

  @override
  Future<StudioShare> share(StudioDocument document) async {
    events.add("share ${document.label}");
    return shared;
  }

  @override
  Future<void> download(StudioDocument document) async =>
      events.add("download ${document.label}");

  @override
  void closed(StudioDocument document) =>
      events.add("closed ${document.label}");

  @override
  void expandedChanged({required bool expanded}) =>
      events.add("expanded $expanded");

  @override
  Future<bool> setFullscreen({required bool fullscreen}) async {
    events.add("fullscreen $fullscreen");
    return true;
  }

  @override
  void resolveElsewhere({required bool keepMine}) => lastKeepMine = keepMine;

  @override
  List<StudioPresetGroup> get presets => const [
    StudioPresetGroup([StudioPresetItem(id: "a", name: "A")]),
  ];

  @override
  StudioCheck check(StudioPresetItem item, StudioDocument? document) =>
      document?.link == item.id ? StudioCheck.checked : StudioCheck.none;

  @override
  Future<StudioDocument?> open(StudioPresetItem item) async =>
      StudioDocument(source: sourceFor(item.name), label: "${item.id}.ampvis")
        ..link = item.id;

  static String sourceFor(String name) =>
      "amped-preset 1\nname: $name\n\n[shape s]\npoints: 4\n";

  @override
  Future<StudioFile?> pickPreset() async => pickedPreset;

  @override
  Future<StudioFile?> pickSound() async => pickedSound;

  @override
  bool canSave(StudioDocument document) => true;

  @override
  Future<bool> save(StudioDocument document) async {
    if (!saves) return false;
    saved.add(document.text);
    document.markSaved();
    return true;
  }

  @override
  StudioAudio createAudio() => audio ?? FakeAudio();

  @override
  PreviewRenderer createRenderer() {
    final renderer = ScriptRenderer();
    renderers.add(renderer);
    return renderer;
  }

  @override
  Stream<StudioFile> get drops => dropController.stream;

  @override
  Future<String> loadReference() async => "# Reference";

  @override
  void dispose() {
    unawaited(dropController.close());
    unawaited(draggingController.close());
    unawaited(fullscreenController.close());
    unawaited(elsewhereController.close());
    unawaited(linkController.close());
  }
}

/// A preset file as a dropped file.
StudioFile presetFile(String name, String text) {
  final bytes = Uint8List.fromList(text.codeUnits);
  return StudioFile(name: name, size: bytes.length, read: () async => bytes);
}

/// A preset with one of each kind of setting.
const String controlsPreset =
    "amped-preset 1\nname: Controls\ntitle: on\n\n"
    'slider ring "Ring size" 10..100 = 50\n'
    'toggle glow "Glow" = on\n'
    'choice mode "Mode" "soft" | "hard" = "soft"\n'
    'color tint "Tint" = #102030\n\n'
    "[shape s]\npoints: 4\n";

/// Shows the studio in a window of [size], with [controller] and semantics.
Future<void> pumpStudio(
  WidgetTester tester,
  StudioController controller, {
  Size size = const Size(1300, 2000),
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  // The test font is wider than the real one: small overflows are not news.
  final previous = FlutterError.onError;
  FlutterError.onError = (details) {
    if (details.exceptionAsString().contains("overflowed")) return;
    previous?.call(details);
  };
  addTearDown(() => FlutterError.onError = previous);
  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: MediaQuery(
        data: MediaQueryData(size: size),
        child: StudioFlow(controller: controller),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 100));
}

/// Taps the control with [label].
Future<void> tapLabel(WidgetTester tester, String label) async {
  var finder = find.bySemanticsLabel(label);
  // A control may say its label twice, once for itself and once inside.
  if (finder.evaluate().isEmpty) {
    finder = find.bySemanticsLabel(RegExp("^${RegExp.escape(label)}"));
  }
  expect(finder, findsWidgets, reason: label);
  await tester.tap(finder.first);
  await tester.pump(const Duration(milliseconds: 50));
}

/// A widget test with semantics on, for finding controls by their labels.
void studioTest(String name, Future<void> Function(WidgetTester) body) {
  testWidgets(name, (tester) async {
    final handle = tester.ensureSemantics();
    try {
      await body(tester);
    } finally {
      handle.dispose();
    }
  });
}

/// Lets [duration] pass in frames, as a user would see it.
Future<void> settle(
  WidgetTester tester, [
  Duration duration = const Duration(seconds: 1),
]) async {
  for (var left = duration.inMilliseconds; left > 0; left -= 50) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}
