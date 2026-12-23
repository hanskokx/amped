import "dart:io";

import "package:amped/src/app/file_actions.dart";
import "package:amped/src/app/skin_studio.dart";
import "package:amped/src/common/amped_dialog.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_skin_project/amped_skin_project.dart";
import "package:amped_skin_studio/amped_skin_studio.dart";
import "package:amped_skins/amped_skins.dart" show SkinManager;
import "package:amped_storage/amped_storage.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

import "shell_fakes.dart";

class _Files implements FileActions {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Skins implements SkinManager {
  @override
  bool get isPreviewing => false;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Dialogs extends FakeDialogManager {
  @override
  Future<void> open(AmpedDialog dialog) async {}
}

void main() {
  testWidgets("a dropped skin does not replace unsaved changes unasked", (
    tester,
  ) async {
    await tester.runAsync(() async {
      final folder = await Directory.systemTemp.createTemp("skin_studio");
      addTearDown(() => folder.delete(recursive: true));
      final dropped = File("${folder.path}/other.ampskin");
      await dropped.writeAsBytes(
        SkinStudioFile(SkinProject.blank(SkinKind.classic, "Other")).encode(),
      );
      final studio = SkinStudio(
        store: MemoryKeyValueStore(),
        files: _Files(),
        skins: _Skins(),
        dialogs: _Dialogs(),
        localizations: () => lookupAppLocalizations(const Locale("en")),
        changed: () {},
      );
      await studio.adopt(SkinProject.blank(SkinKind.modern, "Mine"));
      final mine = studio.controller!;
      addTearDown(() => studio.controller?.dispose());

      var opened = studio.openPath(dropped.path);
      mine.answerLeave(LeaveAnswer.cancel);
      await opened;
      expect(studio.controller, same(mine));

      opened = studio.openPath(dropped.path);
      mine.answerLeave(LeaveAnswer.discard);
      await opened;
      expect(studio.controller, isNot(same(mine)));
      expect(studio.controller!.hasUnsavedChanges, isFalse);
    });
  });

  testWidgets(
    "the studio's preview pane gets the skin in a folder of its own",
    (
      tester,
    ) async {
      await tester.runAsync(() async {
        final studio = SkinStudio(
          store: MemoryKeyValueStore(),
          files: _Files(),
          skins: _Skins(),
          dialogs: _Dialogs(),
          localizations: () => lookupAppLocalizations(const Locale("en")),
          changed: () {},
        );
        final project = SkinProject.blank(SkinKind.modern, "Mine");
        final render = (await studio.render(project))!;
        final folder = render.controller.directory;
        expect(File("${folder.path}/skin.xml").existsSync(), isTrue);
        render.dispose();
        await Future<void>.delayed(const Duration(milliseconds: 200));
        expect(folder.existsSync(), isFalse);
      });
    },
  );

  testWidgets("remembers what was opened and fails on what is gone", (
    tester,
  ) async {
    await tester.runAsync(() async {
      final folder = await Directory.systemTemp.createTemp("skin_studio");
      addTearDown(() => folder.delete(recursive: true));
      final file = File("${folder.path}/kept.ampskin");
      await file.writeAsBytes(
        SkinStudioFile(SkinProject.blank(SkinKind.classic, "Kept")).encode(),
      );
      final store = MemoryKeyValueStore();
      var changes = 0;
      final studio = SkinStudio(
        store: store,
        files: _Files(),
        skins: _Skins(),
        dialogs: _Dialogs(),
        localizations: () => lookupAppLocalizations(const Locale("en")),
        changed: () => changes++,
      );
      addTearDown(() => studio.controller?.dispose());

      expect(await studio.openPath(file.path), isNull);
      expect(RecentSkins(store).all.single.path, file.path);
      expect(await studio.isThere(file.path), isTrue);

      await studio.close();
      expect(studio.controller, isNull);
      expect(changes, 2);

      await file.delete();
      expect(await studio.isThere(file.path), isFalse);
      expect(await studio.openPath(file.path), "kept.ampskin");
      expect(studio.controller, isNull);
    });
  });

  testWidgets("a script nothing loads is run, and says what it says", (
    tester,
  ) async {
    await tester.runAsync(() async {
      final studio = SkinStudio(
        store: MemoryKeyValueStore(),
        files: _Files(),
        skins: _Skins(),
        dialogs: _Dialogs(),
        localizations: () => lookupAppLocalizations(const Locale("en")),
        changed: () {},
      );
      final project = SkinProject.blank(SkinKind.modern, "Mine")
        ..files.writeText("scripts/new.m", """
#include <lib/std.mi>

System.onScriptLoaded() {
  debugString("Hello world", 0);
}
""");
      final c = SkinStudioController(project)..open("scripts/new.m");
      addTearDown(c.dispose);
      expect(c.compileAll(), 0);
      final said = <String>[];
      c.debug
        ..onOutput = said.add
        ..attach();

      final run = project.loading("scripts/new.maki");
      expect(run, isNot(same(project)));
      expect(project.files.readText("skin.xml"), isNot(contains("new.maki")));
      expect(run.loading("scripts/new.maki"), same(run));

      await studio.runScripts(run, onFolder: c.debug.debugIn);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(said, contains("MAKI: Hello world"));

      await studio.stopScripts();
      c.debug.detach();
    });
  });
}
