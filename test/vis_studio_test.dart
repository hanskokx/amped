import "dart:convert";
import "dart:io";

import "package:amped/src/common/amped_dialog.dart";
import "package:amped_skin_project/amped_skin_project.dart";
import "package:amped_skin_studio/amped_skin_studio.dart";
import "package:amped_vis/amped_vis.dart";
import "package:flutter_test/flutter_test.dart";
import "package:window_dock/window_dock.dart";

import "shell_harness.dart";

const _source = "amped-preset 1\nname: Mine\n[shape s]\npoints: 2\nx = i\n";

void main() {
  late ShellHarness h;

  setUpAll(enableFlutterWindowing);
  setUp(() async => h = await ShellHarness.start());
  tearDown(() => h.stop());

  File preset(String name, String text) =>
      File("${h.dir.path}/$name")..writeAsStringSync(text);

  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 200));

  test(
    "the studio opens once, and again brings the same one forward",
    () async {
      expect(h.shell.studio, isNull);
      h.shell.openVisStudio();
      final first = h.shell.studio;
      expect(first, isNotNull);
      expect(
        h.shell.dialogManager.windows.containsKey(AmpedDialog.visStudio),
        isTrue,
      );
      await settle();
      h.shell.openVisStudio();
      expect(h.shell.studio, same(first));
    },
  );

  test("a blank studio does not open the selected visualization", () async {
    h.shell.openVisStudio(null, true);
    await settle();
    expect(h.shell.studio?.sessions, isEmpty);
  });

  test("a preset added shows up, a broken one is reported", () async {
    final good = preset("mine.ampvis", _source);
    await h.shell.visStudio.addPreset(good.path);
    expect(
      h.shell.vis.plugins.whereType<PresetVisPlugin>().last.preset.name,
      "Mine",
    );
    final bad = preset("broken.ampvis", "not a preset");
    await h.shell.visStudio.addPreset(bad.path);
    expect(h.shell.vis.presetProblem, isNotNull);
  });

  test("a preset file opened in the app shows in the studio, once", () async {
    final file = preset("mine.ampvis", _source);
    await h.shell.addVisPreset(file.path);
    await settle();
    final added = h.shell.vis.plugins.whereType<PresetVisPlugin>().last;
    expect(h.shell.studio?.sessions.map((s) => s.document.link), [added.id]);

    // Already open: the studio comes forward on the tab it has.
    await h.shell.addVisPreset(file.path);
    await settle();
    expect(h.shell.studio?.sessions, hasLength(1));
  });

  test("a file called other than its preset keeps its name", () async {
    await h.shell.addVisPreset(preset("Angel.ampvis", _source).path);
    await settle();
    final document = h.shell.studio!.sessions.single.document;
    expect((document.title, document.stem), ("angel", "angel"));
    expect(document.unsaved, isFalse);

    h.shell.visStudio.dropped(preset("Other.ampvis", _source).path);
    await settle();
    final dropped = h.shell.studio!.sessions.last.document;
    expect((dropped.title, dropped.stem), ("Other", "Other"));
    expect(dropped.unsaved, isFalse);
  });

  test("a broken preset file opens in the studio, to be put right", () async {
    await h.shell.addVisPreset(preset("broken.ampvis", "not a preset").path);
    await settle();
    expect(
      h.shell.studio?.sessions.map((s) => s.document.text),
      ["not a preset"],
    );
  });

  test("a preset removed is gone, with its tab", () async {
    await h.shell.visStudio.addPreset(preset("mine.ampvis", _source).path);
    final added = h.shell.vis.plugins.whereType<PresetVisPlugin>().last;
    h.shell.openVisStudio(added);
    await settle();
    await h.shell.removeVisPreset(added);
    expect(h.shell.vis.plugins, isNot(contains(added)));
  });

  test("a studio link opens it, with the preset it carries", () async {
    await h.shell.openAppLink(Uri.parse("amped://other"));
    expect(h.shell.studio, isNull);
    await h.shell.openAppLink(Uri.parse("amped://studio"));
    expect(h.shell.studio, isNotNull);
    final source = base64Url.encode(utf8.encode(_source));
    await h.shell.openAppLink(
      Uri.parse("amped://studio?name=Linked&source=$source"),
    );
    await settle();
    expect(h.shell.studio?.sessions, isNotEmpty);
  });

  test(
    "a link with a preset that cannot be read opens a blank studio",
    () async {
      await h.shell.openAppLink(Uri.parse("amped://studio?z=%%%"));
      expect(h.shell.studio, isNotNull);
    },
  );

  test("a preset dropped on the studio opens in a tab", () async {
    h.shell.visStudio.dropped(preset("nothing.ampvis", _source).path);
    h.shell.openVisStudio(null, true);
    await settle();
    h.shell.visStudio.dropped(preset("dropped.ampvis", _source).path);
    await settle();
    expect(h.shell.studio?.sessions, isNotEmpty);
  });

  test(
    "the studio may close when nothing is unsaved, and goes with its window",
    () async {
      expect(h.shell.visStudio.mayClose(), isTrue);
      h.shell.openVisStudio(null, true);
      await settle();
      expect(h.shell.visStudio.mayClose(), isTrue);
      h.shell.visStudio.end();
      expect(h.shell.studio, isNull);
      h.shell.visStudio.end();
      await settle();
    },
  );

  test("with no file picked, nothing is imported or exported", () async {
    final before = h.shell.vis.plugins.length;
    await h.shell.visStudio.importPresets();
    expect(h.shell.vis.plugins.length, before);
    await h.shell.visStudio.addPreset(preset("mine.ampvis", _source).path);
    final added = h.shell.vis.plugins.whereType<PresetVisPlugin>().last;
    await h.shell.visStudio.exportPreset(added);
  });

  test("a studio with unsaved changes asks before it closes", () async {
    await h.shell.visStudio.addPreset(preset("mine.ampvis", _source).path);
    final added = h.shell.vis.plugins.whereType<PresetVisPlugin>().last;
    h.shell.openVisStudio(added);
    await settle();
    final session = h.shell.studio!.sessions.first;
    session.document.code.text = "${session.document.text}\n# edited";
    await settle();
    expect(h.shell.studio!.hasUnsaved, isTrue);
    expect(h.shell.visStudio.mayClose(), isFalse);
  });

  test("closing the skin studio's window asks about unsaved changes", () async {
    await h.shell.skinStudio.adopt(
      SkinProject.blank(SkinKind.classic, "Mine"),
    );
    final studio = h.shell.skinStudio.controller!;
    expect(h.shell.mayCloseDialog(AmpedDialog.skinStudio), isFalse);
    studio.answerLeave(LeaveAnswer.cancel);
    await settle();
    expect(h.shell.skinStudio.controller, same(studio));
  });
}
