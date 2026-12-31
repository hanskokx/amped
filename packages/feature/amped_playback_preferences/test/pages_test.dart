import "package:amped_l10n/amped_l10n.dart";
import "package:amped_playback_preferences/amped_playback_preferences.dart";
import "package:amped_playback_preferences/src/screens/audio_page.dart";
import "package:amped_playback_preferences/src/screens/video_page.dart";
import "package:amped_preferences/amped_preferences.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

class _Settings extends ChangeNotifier
    implements VideoSettings, PlaybackSettings {
  @override
  bool videoAutoResume = false;
  @override
  bool videoAutoOpen = false;
  @override
  bool videoAutoClose = false;
  @override
  bool videoStopOnClose = true;
  @override
  bool autoResume = false;
  @override
  bool crossfade = false;
  @override
  bool keepPitch = true;
  @override
  bool timeRemaining = false;
  @override
  bool actualTime = false;

  @override
  void setVideoAutoResume(bool value) {
    videoAutoResume = value;
    notifyListeners();
  }

  @override
  void setVideoAutoOpen(bool value) {
    videoAutoOpen = value;
    notifyListeners();
  }

  @override
  void setVideoAutoClose(bool value) {
    videoAutoClose = value;
    notifyListeners();
  }

  @override
  void setVideoStopOnClose(bool value) {
    videoStopOnClose = value;
    notifyListeners();
  }

  @override
  void setAutoResume(bool value) {
    autoResume = value;
    notifyListeners();
  }

  @override
  void setCrossfade(bool value) {
    crossfade = value;
    notifyListeners();
  }

  @override
  void setKeepPitch(bool value) {
    keepPitch = value;
    notifyListeners();
  }

  @override
  void setTimeRemaining(bool value) {
    timeRemaining = value;
    notifyListeners();
  }

  @override
  void setActualTime(bool value) {
    actualTime = value;
    notifyListeners();
  }
}

Future<void> _show(WidgetTester tester, Widget page) => tester.pumpWidget(
  MaterialApp(
    localizationsDelegates: const [
      ...AppLocalizations.localizationsDelegates,
      PlaybackPreferencesLocalizations.delegate,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(body: page),
  ),
);

void main() {
  final l = lookupAppLocalizations(const Locale("en"));
  final l10n = lookupPlaybackPreferencesLocalizations(const Locale("en"));

  testWidgets("the Audio page changes the five audio settings", (
    tester,
  ) async {
    final settings = _Settings();
    await _show(tester, AudioPage(settings: settings));

    final boxes = find.byType(Checkbox);
    expect(boxes, findsNWidgets(5));
    await tester.tap(boxes.at(0));
    await tester.tap(boxes.at(1));
    await tester.tap(boxes.at(2));
    await tester.tap(boxes.at(3));
    await tester.tap(boxes.at(4));
    await tester.pump();

    expect(settings.autoResume, isTrue);
    expect(settings.crossfade, isTrue);
    expect(settings.keepPitch, isFalse);
    expect(settings.timeRemaining, isTrue);
    expect(settings.actualTime, isTrue);
  });

  testWidgets("the Audio page is headed Audio, over its two groups", (
    tester,
  ) async {
    final settings = _Settings();
    await _show(tester, AudioPage(settings: settings));

    expect(find.text(l10n.audio), findsOneWidget);
    expect(find.text(l10n.audiobooksAndPodcasts), findsOneWidget);
    expect(find.text(l10n.playbackPreferences), findsOneWidget);
    // The resume setting explains itself, as it does on the phone.
    expect(find.text(l10n.autoResumeHint), findsOneWidget);
  });

  testWidgets("the Video page changes the four video settings", (
    tester,
  ) async {
    final settings = _Settings();
    await _show(tester, VideoPage(settings: settings));

    final boxes = find.byType(Checkbox);
    expect(boxes, findsNWidgets(4));
    await tester.tap(boxes.at(0));
    await tester.tap(boxes.at(1));
    await tester.tap(boxes.at(2));
    await tester.tap(boxes.at(3));
    await tester.pump();

    expect(settings.videoAutoResume, isTrue);
    expect(settings.videoAutoOpen, isTrue);
    expect(settings.videoAutoClose, isTrue);
    expect(settings.videoStopOnClose, isFalse);
  });

  testWidgets("the Video page groups resume apart from the window", (
    tester,
  ) async {
    final settings = _Settings();
    await _show(tester, VideoPage(settings: settings));

    expect(find.text(l.video), findsOneWidget);
    expect(find.text(l10n.playbackPreferences), findsOneWidget);
    expect(find.text(l.window), findsOneWidget);
    // The video resume hint is the one audio uses.
    expect(find.text(l10n.autoResumeHint), findsOneWidget);
  });

  test("each page is a spec under its own key", () {
    final settings = _Settings();

    expect(audioPageSpec(settings: settings).page, audioPage);
    expect(videoPageSpec(settings: settings).page, videoPage);
    expect(audioPage.name, "audio");
    expect(videoPage.name, "video");
  });

  test("each page's spec shows the icon its header shows", () {
    final settings = _Settings();

    expect(audioPageSpec(settings: settings).icon, Icons.volume_up_outlined);
    expect(videoPageSpec(settings: settings).icon, Icons.movie_outlined);
  });

  test("the Audio page's groups are the ones the app composes", () {
    final settings = _Settings();

    final groups = audioPreferences(settings: settings, localizations: l);
    expect(groups.map((group) => group.id), [
      "audiobooksAndPodcasts",
      "playback",
    ]);
    expect(groups.first.items.map((item) => item.id), ["autoResume"]);
    expect(groups.last.items.map((item) => item.id), [
      "crossfade",
      "keepPitch",
      "timeRemaining",
      "actualTime",
    ]);
  });

  test("the Video page's groups are the ones the app composes", () {
    final settings = _Settings();

    final groups = videoPreferences(settings: settings, localizations: l);
    expect(groups.map((group) => group.id), ["playback", "window"]);
    expect(groups.first.items.map((item) => item.id), ["videoAutoResume"]);
    expect(groups.last.items.map((item) => item.id), [
      "videoAutoOpen",
      "videoAutoClose",
      "videoStopOnClose",
    ]);
  });

  for (final (name, spec, page) in [
    (
      "Audio",
      audioPageSpec(settings: _Settings()),
      AudioPage(settings: _Settings()),
    ),
    (
      "Video",
      videoPageSpec(settings: _Settings()),
      VideoPage(settings: _Settings()),
    ),
  ]) {
    testWidgets("the $name page opens with a header matching its spec", (
      tester,
    ) async {
      await _show(tester, page);

      final header = tester.widget<PreferencesPageHeader>(
        find.byType(PreferencesPageHeader),
      );
      expect(header.icon, spec.icon);
      expect(header.text, spec.title(l));
      expect(
        tester.getTopLeft(find.byType(PreferencesPageHeader)).dy,
        lessThan(tester.getTopLeft(find.byType(PreferencesGroup).first).dy),
      );
    });
  }

  testWidgets("each page lists itself for the Preferences dialog", (
    tester,
  ) async {
    final settings = _Settings();
    final audio = audioPageSpec(settings: settings);
    final video = videoPageSpec(settings: settings);
    expect(audio.page, audioPage);
    expect(video.page, videoPage);
    expect(audio.title(l), l10n.audio);
    expect(video.title(l), l.video);

    late Widget audioBuilt;
    late Widget videoBuilt;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [
          ...AppLocalizations.localizationsDelegates,
          PlaybackPreferencesLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) {
            audioBuilt = audio.builder(context, active: true);
            videoBuilt = video.builder(context, active: true);
            return const SizedBox();
          },
        ),
      ),
    );
    expect(audioBuilt, isA<AudioPage>());
    expect(videoBuilt, isA<VideoPage>());
  });
}
