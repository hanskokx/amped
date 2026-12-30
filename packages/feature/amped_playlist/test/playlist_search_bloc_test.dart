import "dart:io";

import "package:amped_playlist/amped_playlist.dart";
import "package:amped_playlist/src/bloc/playlist_search_bloc.dart";
import "package:flutter_bloc/flutter_bloc.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  late Playlist playlist;
  late PlaylistSearchBloc bloc;
  late Directory dir;

  setUp(() async {
    dir = Directory.systemTemp.createTempSync("playlist_search_bloc");
    playlist = Playlist();
    await playlist.add([
      for (final name in ["Alpha.mp3", "Love Song.mp3", "Beta.mp3", "Love.mp3"])
        (File("${dir.path}/$name")..createSync()).path,
    ]);
    bloc = PlaylistSearchBloc(playlist);
  });

  tearDown(() async {
    await bloc.close();
    dir.deleteSync(recursive: true);
  });

  test("nothing is searched for until something is typed", () {
    expect(bloc.state.searching, isFalse);
    expect(bloc.state.matches, isEmpty);
    expect(bloc.state.highlighted, isNull);
  });

  test(
    "typing lists the matches (ties in playlist order) and highlights the first",
    () async {
      bloc.add(const PlaylistSearchQueryChanged("love"));
      final state = await bloc.stream.firstWhere((s) => s.matches.isNotEmpty);
      expect(state.matches.map((m) => m.index), [1, 3]);
      expect(state.highlight, 0);
      expect(state.highlighted?.index, 1);
    },
  );

  test("the highlight moves and stays among the matches", () async {
    bloc.add(const PlaylistSearchQueryChanged("love"));
    await bloc.stream.firstWhere((s) => s.matches.isNotEmpty);
    bloc.add(const PlaylistSearchHighlightMoved(delta: 5));
    expect((await bloc.stream.first).highlight, 1);
    bloc.add(const PlaylistSearchHighlightMoved(delta: -5));
    expect((await bloc.stream.first).highlight, 0);
    bloc.add(const PlaylistSearchHighlightMoved(to: 1));
    expect((await bloc.stream.first).highlight, 1);
  });

  test("a new query starts at the best match again", () async {
    bloc.add(const PlaylistSearchQueryChanged("love"));
    await bloc.stream.firstWhere((s) => s.matches.isNotEmpty);
    bloc.add(const PlaylistSearchHighlightMoved(delta: 1));
    await bloc.stream.first;
    bloc.add(const PlaylistSearchQueryChanged("alpha"));
    final state = await bloc.stream.first;
    expect(state.highlight, 0);
    expect(state.matches.map((m) => m.index), [0]);
  });

  test("the playlist changing searches again", () async {
    bloc.add(const PlaylistSearchQueryChanged("gamma"));
    await pumpEventQueue();
    expect(bloc.state.matches, isEmpty);
    await playlist.add([(File("${dir.path}/Gamma.mp3")..createSync()).path]);
    final state = await bloc.stream.firstWhere((s) => s.matches.isNotEmpty);
    expect(state.matches.single.index, 4);
  });

  test("a selection does not search again", () async {
    final events = _Events();
    final previous = Bloc.observer;
    Bloc.observer = events;
    addTearDown(() => Bloc.observer = previous);
    // A Bloc keeps the observer there was when it was made.
    await bloc.close();
    bloc = PlaylistSearchBloc(playlist);
    bloc.add(const PlaylistSearchQueryChanged("love"));
    await pumpEventQueue();
    expect(events.seen, hasLength(1));

    playlist
      ..select({0})
      ..select({0, 1});

    expect(events.seen, hasLength(1));
  });
}

class _Events extends BlocObserver {
  final List<Object?> seen = [];

  @override
  void onEvent(Bloc<dynamic, dynamic> bloc, Object? event) {
    super.onEvent(bloc, event);
    seen.add(event);
  }
}
