import "dart:io";

import "package:amped/src/app/dialog_manager.dart";
import "package:amped/src/app/quit_sequence.dart";
import "package:amped/src/app/skin_studio.dart";
import "package:amped/src/common/amped_dialog.dart";
import "package:amped_logging/amped_logging.dart";
import "package:amped_vis_studio/amped_vis_studio.dart" show StudioController;
import "package:flutter_test/flutter_test.dart";

class _Dialogs implements DialogManager {
  final List<AmpedDialog> opened = [];

  @override
  void open(AmpedDialog dialog) => opened.add(dialog);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _SkinStudio implements SkinStudio {
  _SkinStudio({required this.leave});

  final bool leave;

  @override
  bool get hasUnsaved => true;

  @override
  Future<bool> confirmLeaving() async => leave;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Studio implements StudioController {
  _Studio({required this.unsaved, required this.leave});

  final bool unsaved;
  final bool leave;

  @override
  bool get hasUnsaved => unsaved;

  @override
  Future<bool> confirmLeaving() async => leave;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late _Dialogs dialogs;
  late List<String> steps;

  QuitSequence sequence(StudioController? studio, [SkinStudio? skin]) =>
      QuitSequence(
        dialogs: dialogs,
        studio: () => studio,
        skinStudio: () => skin,
        save: () async => steps.add("saved"),
        exit: () => steps.add("exited"),
      );

  setUp(() {
    dialogs = _Dialogs();
    steps = [];
  });

  test("with nothing unsaved the app saves and then exits", () async {
    await sequence(null).quit();

    expect(steps, ["saved", "exited"]);
    expect(dialogs.opened, isEmpty);
  });

  test("the log says the run ended cleanly before the exit", () async {
    final Directory folder = Directory.systemTemp.createTempSync("amped_quit");
    addTearDown(() {
      Arcane.logger.reset();
      folder.deleteSync(recursive: true);
    });
    AppLogging.openFile(folder, writer: "app");
    Arcane.log("something");
    final File log = File("${folder.path}/app.current.a.log");
    String? atExit;

    final QuitSequence quitting = QuitSequence(
      dialogs: dialogs,
      studio: () => null,
      skinStudio: () => null,
      save: () async => Arcane.log("saved"),
      exit: () => atExit = log.readAsStringSync().trim().split("\n").last,
    );
    await quitting.quit();

    expect(atExit, '{"clean":true}');
  });

  test("a bug in the save does not keep the app from exiting, and the log "
      "says that the run went wrong", () async {
    final Directory folder = Directory.systemTemp.createTempSync("amped_quit");
    addTearDown(() {
      Arcane.logger.reset();
      folder.deleteSync(recursive: true);
    });
    AppLogging.openFile(folder, writer: "app");
    String? atExit;

    final QuitSequence quitting = QuitSequence(
      dialogs: dialogs,
      studio: () => null,
      skinStudio: () => null,
      save: () async => throw StateError("broken"),
      exit: () =>
          atExit = File("${folder.path}/app.current.a.log").readAsStringSync(),
    );
    await quitting.quit();

    expect(atExit, contains("broken"));
    expect(atExit, isNot(contains('"clean":true')));
  });

  test("a studio with no unsaved work does not hold the quit", () async {
    final quitting = sequence(_Studio(unsaved: false, leave: true));

    expect(quitting.hold(), isFalse);
    await quitting.quit();

    expect(steps, ["saved", "exited"]);
  });

  test("unsaved work holds the quit and shows the studio", () async {
    final quitting = sequence(_Studio(unsaved: true, leave: false));

    await quitting.quit();
    await pumpEventQueue();

    expect(steps, isEmpty);
    expect(dialogs.opened, [AmpedDialog.visStudio]);
  });

  test("once leaving is confirmed the quit goes on", () async {
    final quitting = sequence(_Studio(unsaved: true, leave: true));

    await quitting.quit();
    await pumpEventQueue();

    expect(steps, ["saved", "exited"]);
  });

  test("unsaved work in the skin studio holds the quit too", () async {
    await sequence(null, _SkinStudio(leave: false)).quit();
    await pumpEventQueue();

    expect(steps, isEmpty);
    expect(dialogs.opened, [AmpedDialog.skinStudio]);
  });

  test("and lets it go once answered", () async {
    await sequence(null, _SkinStudio(leave: true)).quit();
    await pumpEventQueue();

    expect(steps, ["saved", "exited"]);
  });
}
