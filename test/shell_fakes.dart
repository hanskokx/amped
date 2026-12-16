import "package:amped/src/app/amped_shell.dart";
import "package:amped/src/app/cast_playback.dart";
import "package:amped/src/app/dialog_manager.dart";
import "package:amped/src/app/modern_video.dart";
import "package:amped/src/app/video_window.dart";
import "package:amped/src/app/window_openness.dart";
import "package:amped/src/common/amped_dialog.dart";
import "package:amped/src/player/audio_engine.dart";
import "package:amped/src/player/player_state.dart";
import "package:amped/src/player/video_engine.dart";
import "package:amped_classic_skin/amped_classic_skin.dart" hide VideoWindow;
import "package:amped_file_info/amped_file_info.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library_browser/amped_library_browser.dart";
import "package:amped_notifications/amped_notifications.dart";
import "package:amped_playback_preferences/amped_playback_preferences.dart";
import "package:amped_playlist/amped_playlist.dart";
import "package:amped_remote_sources/amped_remote_sources.dart";
import "package:amped_skin/amped_skin.dart";
import "package:amped_skins/amped_skins.dart";
import "package:amped_storage/amped_storage.dart";
import "package:amped_system_tray/amped_system_tray.dart";
import "package:amped_updates/amped_updates.dart";
import "package:amped_video_cast/amped_video_cast.dart";
import "package:amped_visualization/amped_visualization.dart";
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
  final Skin skin = ClassicSkin(
    const SkinInfo(name: "Amped Classic"),
    ClassicSkinData(name: "Amped Classic", images: const {}),
  );
  @override
  final VideoCastController chromecast = VideoCastController();
  @override
  final CastPlayback casting = FakeCasting();
  @override
  final FakeModernVideo modernVideo = FakeModernVideo();
  @override
  final FakeOpenness windowOpenness = FakeOpenness();

  /// The menus the player asked to show.
  final List<List<NativeMenuItem>> menus = [];
  @override
  void showMenu(List<NativeMenuItem> items, Offset? position) =>
      menus.add(items);
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeCasting implements CastPlayback {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeModernVideo implements ModernVideo {
  final List<String> calls = [];
  @override
  void attachSlot() => calls.add("attach");
  @override
  void detachSlot() => calls.add("detach");
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeOpenness implements WindowOpenness {
  final List<String> calls = [];
  final Set<SkinWindow> open = {};
  @override
  bool isOpen(SkinWindow window) => open.contains(window);
  @override
  void toggle(SkinWindow window) => calls.add("toggle ${window.name}");
  @override
  void setOpen(SkinWindow window, bool value) =>
      calls.add("set ${window.name} $value");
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
          FileInfoLocalizations.delegate,
          LibraryBrowserLocalizations.delegate,
          NotificationsLocalizations.delegate,
          PlaybackPreferencesLocalizations.delegate,
          PlaylistLocalizations.delegate,
          RemoteSourcesLocalizations.delegate,
          SkinsLocalizations.delegate,
          SystemTrayLocalizations.delegate,
          UpdatesLocalizations.delegate,
          VideoCastLocalizations.delegate,
          VisualizationLocalizations.delegate,
        ],
        child: MediaQuery(
          data: MediaQueryData(size: size),
          child: Center(
            child: SizedBox.fromSize(size: size, child: child),
          ),
        ),
      ),
    );
