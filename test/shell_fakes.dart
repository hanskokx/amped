import "package:amped/src/app/amped_shell.dart";
import "package:amped/src/app/dialog_manager.dart";
import "package:amped/src/app/video_window.dart";
import "package:amped/src/common/amped_dialog.dart";
import "package:amped/src/player/audio_engine.dart";
import "package:amped/src/player/player_state.dart";
import "package:amped/src/player/video_engine.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter/foundation.dart";
import "package:flutter/widgets.dart";
import "package:window_dock/window_dock.dart";

/// An audio engine that makes no sound.
class QuietEngine extends AudioEngine {
  @override
  void setPaused(bool paused) {}
  @override
  void setVolume(double volume) {}
  @override
  void seek(Duration position) {}
  @override
  Future<void> stop() async {}
}

/// A video engine with tracks to choose from.
class FakeVideoEngine extends VideoEngine {
  bool _active = false;
  final List<String> calls = [];

  @override
  bool get active => _active;
  set active(bool value) {
    _active = value;
    notifyListeners();
  }

  @override
  Size? get videoSize => const Size(1920, 1080);
  @override
  final ValueNotifier<int?> textureId = ValueNotifier(null);
  @override
  Future<String?> extractAudio(String location) async => null;
  @override
  Future<Duration?> play(
    String location, {
    required double volume,
    required double speed,
    required VoidCallback onFinished,
  }) async {
    _active = true;
    notifyListeners();
    return const Duration(minutes: 2);
  }

  @override
  Duration get position => Duration.zero;
  @override
  void setPaused(bool paused) => calls.add("paused $paused");
  @override
  void seek(Duration position) => calls.add("seek ${position.inSeconds}");
  @override
  void setVolume(double volume) {}
  @override
  void setSpeed(double speed) {}
  @override
  Future<void> stop() async {
    _active = false;
    notifyListeners();
  }

  @override
  List<TrackOption> get subtitles => const [
    TrackOption(id: "s1", language: "en"),
    TrackOption(id: "s2", title: "Forced", supported: false),
  ];
  String? subtitle;
  @override
  String? get subtitleId => subtitle;
  @override
  void selectSubtitle(String? id) {
    subtitle = id;
    calls.add("subtitle $id");
    notifyListeners();
  }

  @override
  List<TrackOption> get audioTracks => const [
    TrackOption(id: "a1", language: "en"),
    TrackOption(id: "a2", language: "fr"),
  ];
  String audio = "a1";
  @override
  String? get audioId => audio;
  @override
  void selectAudio(String id) {
    audio = id;
    calls.add("audio $id");
    notifyListeners();
  }

  @override
  List<VideoChapter> get chapters => const [
    VideoChapter(time: Duration(seconds: 30), title: "Part two"),
  ];
}

class FakeVideoWindow implements VideoWindow {
  final List<String> calls = [];
  @override
  void toggleFullscreen() => calls.add("fullscreen");
  @override
  void zoom(double factor) => calls.add("zoom $factor");
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeDialogManager implements DialogManager {
  @override
  final Map<AmpedDialog, AppWindowController> windows = {};
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// The part of the shell the video widgets read.
class FakeVideoShell extends ChangeNotifier implements AmpedShell {
  FakeVideoShell({VideoEngine? video})
    : player = PlayerState(
        store: MemoryKeyValueStore(),
        engine: QuietEngine(),
        video: video,
      );

  @override
  final PlayerState player;
  @override
  final FakeVideoWindow videoWindow = FakeVideoWindow();
  @override
  final FakeDialogManager dialogManager = FakeDialogManager();
  @override
  final AppLocalizations localizations = lookupAppLocalizations(
    const Locale("en"),
  );
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Wraps [child] with the app's words and a screen size.
Widget localized(Widget child, {Size size = const Size(900, 600)}) =>
    Directionality(
      textDirection: TextDirection.ltr,
      child: Localizations(
        locale: const Locale("en"),
        delegates: const [
          AppLocalizations.delegate,
          DefaultWidgetsLocalizations.delegate,
        ],
        child: MediaQuery(
          data: MediaQueryData(size: size),
          child: Center(child: SizedBox.fromSize(size: size, child: child)),
        ),
      ),
    );
