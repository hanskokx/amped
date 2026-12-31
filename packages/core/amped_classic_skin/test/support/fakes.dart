import "package:amped_classic_skin/amped_classic_skin.dart";
import "package:amped_skin/amped_skin.dart";
import "package:amped_vis/amped_vis.dart";
import "package:flutter/foundation.dart";
import "package:flutter/widgets.dart";

class FakeEntry implements ClassicPlaylistEntry {
  FakeEntry(
    this.title, {
    this.duration = const Duration(minutes: 3, seconds: 5),
    this.channels = 2,
    this.unavailable = false,
  });

  @override
  final String title;
  @override
  final Duration? duration;
  @override
  final int? channels;
  @override
  final bool unavailable;
}

class FakePlaylist extends ChangeNotifier implements ClassicPlaylist {
  FakePlaylist([List<ClassicPlaylistEntry>? entries]) : entries = entries ?? [];

  @override
  List<ClassicPlaylistEntry> entries;
  @override
  int current = 0;
  @override
  Set<int> selected = {};
  @override
  int? addingCount;

  final List<String> calls = [];

  @override
  int get length => entries.length;
  @override
  bool get isEmpty => entries.isEmpty;
  @override
  ClassicPlaylistEntry? get currentEntry =>
      current >= 0 && current < entries.length ? entries[current] : null;

  @override
  void select(Set<int> indices) {
    selected = {...indices};
    calls.add("select ${(indices.toList()..sort()).join(",")}");
    notifyListeners();
  }

  @override
  void selectAll() {
    calls.add("selectAll");
    selected = {for (var i = 0; i < length; i++) i};
    notifyListeners();
  }

  @override
  void selectNone() {
    calls.add("selectNone");
    selected = {};
    notifyListeners();
  }

  @override
  void moveSelection(int delta) {
    calls.add("move $delta");
    final rows = selected.toList()..sort();
    if (rows.isEmpty) return;
    if (rows.first + delta < 0 || rows.last + delta >= length) return;
    final order = delta < 0 ? rows : rows.reversed;
    for (final i in order) {
      entries.insert(i + delta, entries.removeAt(i));
    }
    selected = {for (final i in rows) i + delta};
    notifyListeners();
  }

  @override
  void invertSelection() => calls.add("invert");
  @override
  void removeSelected() => calls.add("removeSelected");
  @override
  void crop() => calls.add("crop");
  @override
  void clear() => calls.add("clear");

  void changed() => notifyListeners();
}

class FakePlayer extends ChangeNotifier implements ClassicPlayer {
  FakePlayer(this.playlist);

  @override
  final FakePlaylist playlist;
  final List<String> calls = [];
  final List<String> visCalls = [];

  @override
  bool playing = false;
  @override
  bool paused = false;
  @override
  bool shuffle = false;
  @override
  bool repeat = false;
  @override
  bool timeRemaining = false;
  @override
  bool alwaysOnTop = false;
  @override
  bool windowShade = false;
  @override
  bool eqOpen = false;
  @override
  bool eqShade = false;
  @override
  bool plOpen = false;
  @override
  bool plShade = false;
  @override
  double uiScale = 1;
  @override
  int volume = 128;
  @override
  double playbackSpeed = 1;
  @override
  List<double> playbackSpeeds = const [0.5, 0.75, 1, 1.25, 1.5];
  @override
  int position = 0;
  @override
  int elapsedSec = 0;
  @override
  int durationSec = 0;
  @override
  int bitrate = 0;
  @override
  int mixrate = 0;
  @override
  int playIcon = 0;
  @override
  String title = "";
  @override
  int preamp = 31;
  @override
  List<int> eqBands = List.filled(10, 31);
  @override
  bool eqEnabled = true;
  @override
  bool eqAuto = false;
  @override
  ClassicVisOptions classicVis = const ClassicVisOptions();
  @override
  (Float32List, Float32List)? visualizationSamples;

  /// The fake never turns the actual-time setting on, so what the time
  /// displays show is the track's own seconds.
  @override
  int get shownElapsedSec => elapsedSec;

  @override
  int get shownRemainingSec => (durationSec - elapsedSec).clamp(0, 1 << 30);

  @override
  int get shownDurationSec => durationSec;

  void changed() => notifyListeners();

  @override
  void cycleClassicVis() => calls.add("cycleVis");
  @override
  void startVisualization() => visCalls.add("startVis");
  @override
  void stopVisualization() => visCalls.add("stopVis");
  @override
  void togglePlay() => calls.add("togglePlay");
  @override
  void pause() => calls.add("pause");
  @override
  void stop() => calls.add("stop");
  @override
  void next() => calls.add("next");
  @override
  void prev() => calls.add("prev");
  @override
  void seekBy(Duration delta) => calls.add("seekBy ${delta.inSeconds}");
  @override
  Future<void> playIndex(int index) async => calls.add("playIndex $index");
  @override
  void setSeek(int value) {
    calls.add("setSeek $value");
    position = value;
  }

  @override
  void setVolume(int value) {
    calls.add("setVolume $value");
    volume = value;
  }

  @override
  void setPlaybackSpeed(double value) {
    calls.add("setSpeed $value");
    playbackSpeed = value;
  }

  @override
  void setPreamp(int value) {
    calls.add("setPreamp $value");
    preamp = value;
  }

  @override
  void setEqBand(int index, int value) {
    calls.add("setEqBand $index $value");
    eqBands[index] = value;
  }

  @override
  void setEqEnabled(bool value) {
    calls.add("setEqEnabled $value");
    eqEnabled = value;
  }

  @override
  void setEqAuto(bool value) {
    calls.add("setEqAuto $value");
    eqAuto = value;
  }

  @override
  void setUiScale(double value) => calls.add("setUiScale $value");
  @override
  void toggleShuffle() => calls.add("shuffle");
  @override
  void toggleRepeat() => calls.add("repeat");
  @override
  void toggleTimeRemaining() => calls.add("timeRemaining");
  @override
  void toggleAlwaysOnTop() => calls.add("alwaysOnTop");
  @override
  void toggleWindowShade() => calls.add("windowShade");
  @override
  void toggleEqShade() => calls.add("eqShade");
  @override
  void togglePlShade() => calls.add("plShade");
}

class FakeHost extends ChangeNotifier implements ClassicHost {
  FakeHost(this.skin, this.player);

  @override
  ClassicSkinData? skin;
  @override
  final FakePlayer player;

  FakePlaylist get playlist => player.playlist;

  final List<String> calls = [];
  final List<ClassicMenu> menus = [];

  @override
  final ValueNotifier<String?> songTitleOverride = ValueNotifier(null);
  @override
  PlaylistNavigator? playlistNavigator;

  Size? base;
  Size? full;

  @override
  Size baseSize(SkinWindow window) => base ?? const Size(275, 116);
  @override
  Size fullSize(SkinWindow window) => full ?? const Size(275, 116);
  @override
  void resize(SkinWindow window, Size size) =>
      calls.add("resize ${window.name} ${size.width}x${size.height}");
  @override
  void setOpen(SkinWindow window, bool open) =>
      calls.add("setOpen ${window.name} $open");
  @override
  void toggle(SkinWindow window) => calls.add("toggle ${window.name}");
  @override
  bool isWindowVisible(SkinWindow window) => true;
  @override
  Offset windowOrigin(SkinWindow window) => Offset.zero;
  @override
  Offset cursorPosition = Offset.zero;
  @override
  Offset toGlobal(SkinWindow window, Offset skinPoint) => skinPoint;
  @override
  void showMenu(ClassicMenu menu, Offset? position) => menus.add(menu);
  @override
  Future<void> openFiles() async => calls.add("openFiles");
  @override
  Future<void> openFolder() async => calls.add("openFolder");
  @override
  Future<void> openUrl() async => calls.add("openUrl");
  @override
  Future<void> addFiles() async => calls.add("addFiles");
  @override
  Future<void> addFolder() async => calls.add("addFolder");
  @override
  Future<void> addUrl() async => calls.add("addUrl");
  @override
  Future<void> loadList() async => calls.add("loadList");
  @override
  Future<void> saveList() async => calls.add("saveList");
  @override
  void minimize() => calls.add("minimize");
  @override
  Future<void> quit() async => calls.add("quit");
  @override
  void closeMainWindow() => calls.add("closeMain");
  @override
  void clickClassicVis() => calls.add("clickVis");
  @override
  void showAbout() => calls.add("about");
  @override
  void showFileInfo() => calls.add("fileInfo");

  void changed() => notifyListeners();
}

/// A host with the base skin and [titles] in the playlist.
Future<FakeHost> makeHost({List<String> titles = const []}) async {
  final skin = await loadBaseSkin();
  final playlist = FakePlaylist([for (final t in titles) FakeEntry(t)]);
  return FakeHost(skin, FakePlayer(playlist));
}
