import "package:amped_vis_studio/amped_vis_studio.dart";
import "package:flutter_test/flutter_test.dart";

import "support.dart";

/// A backend that adds nothing to what the studio gives every host.
class _Bare extends StudioBackend {
  @override
  StudioFeatures get features => const StudioFeatures();

  @override
  StudioDocument? initialDocument() => null;

  @override
  List<StudioPresetGroup> get presets => const [];

  @override
  Future<StudioDocument?> open(StudioPresetItem item) async => null;

  @override
  Future<StudioFile?> pickPreset() async => null;

  @override
  Future<StudioFile?> pickSound() async => null;

  @override
  bool canSave(StudioDocument document) => false;

  @override
  Future<bool> save(StudioDocument document) async => false;

  @override
  StudioAudio createAudio() => StudioAudio();

  @override
  PreviewRenderer createRenderer() => ScriptRenderer();
}

void main() {
  test("a host that does nothing special gets quiet defaults", () async {
    final backend = _Bare();
    final document = StudioDocument(source: "x", label: "x.ampvis");
    addTearDown(document.dispose);
    expect(backend.startNotice, isNull);
    expect(
      backend.check(const StudioPresetItem(id: "a", name: "A"), document),
      StudioCheck.none,
    );
    expect(backend.saveProblem, isNull);
    expect(backend.keepsWork, isTrue);
    expect(await backend.openInApp(document), StudioAppOpen.unavailable);
    expect(await backend.setFullscreen(fullscreen: true), isFalse);
    expect(backend.viewport.value, isNull);
    backend.viewport
      ..addListener(() {})
      ..removeListener(() {});
    expect(backend.narrowBelow, 900);
    expect(backend.restingRect, isNull);
    expect(backend.prefersReducedMotion, isFalse);
    expect(backend.guardsLeaving, isFalse);
    expect(backend.wrapLines, isFalse);
    expect(await backend.fullscreenChanges.isEmpty, isTrue);
    expect(await backend.drops.isEmpty, isTrue);
    expect(await backend.dragging.isEmpty, isTrue);
    expect(await backend.keptElsewhere.isEmpty, isTrue);
    backend
      ..wrapLines = true
      ..changed(document)
      ..closed(document)
      ..openLink(Uri.parse("https://example.com"))
      ..expandedChanged(expanded: true)
      ..contentHeightChanged(10)
      ..resolveElsewhere(keepMine: true)
      ..dispose();
    await backend.download(document);
  });

  test("a file's text is read as the document's source", () async {
    final backend = _Bare();
    final document = await backend.openFile(
      presetFile("mine.ampvis", "amped-preset 1\nname: Mine\n"),
    );
    addTearDown(document!.dispose);
    expect(document.label, "mine.ampvis");
    expect(document.file, "mine.ampvis");
    expect(document.text, startsWith("amped-preset 1"));
  });

  test("the default reference comes from the preset package", () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final text = await _Bare().loadReference();
    expect(text, isNotEmpty);
  });
}
