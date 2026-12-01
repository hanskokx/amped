import "dart:io";
import "dart:typed_data";

import "package:amped_vis/amped_vis.dart";
import "package:flutter_test/flutter_test.dart";

/// The app's presets, from the package's folder (as CI runs the tests) or
/// the repository's.
final String _presets = Directory("assets/visualizers").existsSync()
    ? "assets/visualizers"
    : "../../assets/visualizers";

const String _minimalShape = "[shape s]\npoints: 1\n";

String _preset(String body) => "amped-preset 1\nname: Test\n$body";

void main() {
  test("a worker passes on the title and its style", () async {
    final plugin = PresetVisPlugin.parse(
      "preset.test",
      _preset("[frame]\ntitle_color = rgb(1, 0, 0)\n$_minimalShape"),
    );
    (plugin.modules.single as VisTitledModule).showTitle = true;
    final worker = await VisWorker.start(
      plugins: plugin.factory,
      pluginId: plugin.id,
      module: 0,
      config: plugin.saveConfig(),
    );
    addTearDown(() => worker?.dispose());
    final frame = await worker!.render(
      left: null,
      right: null,
      width: 32,
      height: 24,
      title: "3. Song",
      positionSeconds: 5,
      lengthSeconds: 100,
      titleAge: 0,
    );
    expect(frame!.title, "3. Song");
    expect(frame.titleStyle!.color, 0xff0000);
  });

  test("a preset runs in a worker's isolate from its source", () async {
    final plugin = PresetVisPlugin.parse(
      "preset.test",
      File("$_presets/milkdrop.ampvis").readAsStringSync(),
    );
    final worker = await VisWorker.start(
      plugins: plugin.factory,
      pluginId: plugin.id,
      module: 0,
      config: plugin.saveConfig(),
    );
    addTearDown(() => worker?.dispose());
    final tone = Float32List(1024)..fillRange(0, 1024, 0.2);
    final frame = await worker!.render(
      left: tone,
      right: tone,
      width: 320,
      height: 240,
      title: "",
      positionSeconds: 0,
      lengthSeconds: 0,
    );
    expect(frame!.pixels, hasLength(320 * 240 * 4));
  });
}
