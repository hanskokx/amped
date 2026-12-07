import "dart:async";
import "dart:typed_data";

import "package:amped_vis_studio/amped_vis_studio.dart";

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

/// A backend that keeps documents in memory.
class FakeBackend extends StudioBackend {
  FakeBackend({this.tabs = true});

  final bool tabs;

  final List<String> saved = [];
  bool saves = true;
  final StreamController<StudioFile> dropController =
      StreamController.broadcast();

  @override
  StudioFeatures get features => StudioFeatures(tabs: tabs);

  @override
  StudioDocument? initialDocument() => null;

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
      "amped-preset 1\nname: $name\n\nshape\n  points 4\n";

  @override
  Future<StudioFile?> pickPreset() async => null;

  @override
  Future<StudioFile?> pickSound() async => null;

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
  StudioAudio createAudio() => StudioAudio();

  @override
  PreviewRenderer createRenderer() => StubRenderer();

  @override
  Stream<StudioFile> get drops => dropController.stream;

  @override
  Future<String> loadReference() async => "# Reference";

  @override
  void dispose() {
    unawaited(dropController.close());
  }
}

/// A preset file as a dropped file.
StudioFile presetFile(String name, String text) {
  final bytes = Uint8List.fromList(text.codeUnits);
  return StudioFile(name: name, size: bytes.length, read: () async => bytes);
}
