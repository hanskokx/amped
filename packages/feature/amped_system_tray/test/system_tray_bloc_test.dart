import "package:amped_storage/amped_storage.dart";
import "package:amped_system_tray/amped_system_tray.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  late MemoryKeyValueStore store;
  late SystemTrayBloc bloc;

  setUp(() {
    store = MemoryKeyValueStore();
    bloc = SystemTrayBloc(SystemTrayApi(store));
  });

  tearDown(() => bloc.close());

  test("the tray starts on, with the Dock icon kept", () {
    expect(bloc.state.mode, TrayMode.keepDock);
    expect(bloc.state.miniPlayer, const TrayMiniPlayerPrefs());
    expect(bloc.state.missing, isFalse);
  });

  test("a picked mode is remembered and saved", () async {
    bloc.add(const SystemTrayModeChanged(TrayMode.hideDock));
    final state = await bloc.stream.firstWhere(
      (s) => s.mode == TrayMode.hideDock,
    );
    expect(state.mode, TrayMode.hideDock);
    await pumpEventQueue();
    expect(TrayMode.load(store), TrayMode.hideDock);
  });

  test("the mini-player's choices are remembered and saved", () async {
    const choices = TrayMiniPlayerPrefs(artwork: false);
    bloc.add(const SystemTrayMiniPlayerChanged(choices));
    final state = await bloc.stream.firstWhere((s) => !s.miniPlayer.artwork);
    expect(state.miniPlayer, choices);
    await pumpEventQueue();
    expect(TrayMiniPlayerPrefs.load(store), choices);
  });

  test("a desktop without a tray is noted, and not saved", () async {
    bloc.add(const SystemTrayMissingChanged(missing: true));
    final state = await bloc.stream.firstWhere((s) => s.missing);
    expect(state.missing, isTrue);
    expect(store.keys, isEmpty);
  });
}
