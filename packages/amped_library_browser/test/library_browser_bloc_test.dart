import "package:amped_library_browser/amped_library_browser.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  late MemoryKeyValueStore store;
  late LibraryBrowserBloc bloc;

  setUp(() {
    store = MemoryKeyValueStore();
    bloc = LibraryBrowserBloc(LibraryBrowserApi(store));
  });

  tearDown(() => bloc.close());

  test("with nothing saved, starting reads the defaults", () async {
    bloc.add(const LibraryBrowserStarted());
    final state = await bloc.stream.firstWhere((s) => s.read);
    expect(state.saved, isFalse);
    expect(state.settings, const LibraryViewSettings());
  });

  test("starting reads what was saved", () async {
    await const LibraryViewSettings(sourceId: "plex-1").save(store);
    bloc.add(const LibraryBrowserStarted());
    final state = await bloc.stream.firstWhere((s) => s.read);
    expect(state.saved, isTrue);
    expect(state.settings.sourceId, "plex-1");
  });

  test("a change is remembered at once and saved", () async {
    bloc.add(
      const LibraryBrowserSettingsChanged(
        LibraryViewSettings(sourceId: "jellyfin-2"),
      ),
    );
    final state = await bloc.stream.firstWhere((s) => s.saved);
    expect(state.settings.sourceId, "jellyfin-2");
    expect(state.preferencesRevision, 0);
    await pumpEventQueue();
    expect(LibraryViewSettings.load(store).sourceId, "jellyfin-2");
  });

  test("a change from Preferences also counts as one", () async {
    bloc.add(
      const LibraryBrowserPreferencesChanged(
        LibraryViewSettings(hideWatched: true),
      ),
    );
    final state = await bloc.stream.firstWhere((s) => s.saved);
    expect(state.settings.hideWatched, isTrue);
    expect(state.preferencesRevision, 1);
  });

  test("starting after a change does not undo it", () async {
    await const LibraryViewSettings(sourceId: "old").save(store);
    bloc
      ..add(
        const LibraryBrowserSettingsChanged(
          LibraryViewSettings(sourceId: "new"),
        ),
      )
      ..add(const LibraryBrowserStarted());
    final state = await bloc.stream.firstWhere((s) => s.read);
    expect(state.settings.sourceId, "new");
  });
}
