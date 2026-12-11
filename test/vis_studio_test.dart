import "dart:ui" show Locale;

import "package:amped/src/app/dialog_manager.dart";
import "package:amped/src/app/dialog_requests.dart";
import "package:amped/src/app/file_actions.dart";
import "package:amped/src/app/vis_studio.dart";
import "package:amped/src/player/audio_engine.dart";
import "package:amped/src/player/player_state.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_storage/amped_storage.dart";
import "package:amped_visualization/amped_visualization.dart";
import "package:flutter_test/flutter_test.dart";
import "package:shared_preferences/shared_preferences.dart";

class _Vis implements VisHost {
  final List<String> added = [];
  bool accept = true;

  @override
  Future<bool> addPreset(String path) async {
    added.add(path);
    return accept;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Files implements FileActions {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Requests implements DialogRequests {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Dialogs implements DialogManager {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _Vis vis;
  late int shown;
  late VisStudio studio;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    vis = _Vis();
    shown = 0;
    studio = VisStudio(
      vis: vis,
      player: PlayerState(store: MemoryKeyValueStore(), engine: AudioEngine()),
      files: _Files(),
      requests: _Requests(),
      dialogs: _Dialogs(),
      localizations: () => lookupAppLocalizations(const Locale("en")),
      showVisualizers: () => shown++,
      changed: () {},
    );
  });

  test("with no studio open its window may close and nothing is held", () {
    expect(studio.controller, isNull);
    expect(studio.mayClose(), isTrue);

    studio.end();
    studio.dropped("a.preset");

    expect(studio.controller, isNull);
  });

  test("a link that is not for the studio opens nothing", () async {
    await studio.openLink(Uri.parse("amped://settings"));

    expect(studio.controller, isNull);
  });

  test("an added preset with errors shows the Visualizers page", () async {
    vis.accept = false;

    await studio.addPreset("bad.preset");

    expect(vis.added, ["bad.preset"]);
    expect(shown, 1);
  });

  test("an added preset that loads leaves the page alone", () async {
    await studio.addPreset("good.preset");

    expect(vis.added, ["good.preset"]);
    expect(shown, 0);
  });
}
