import "package:amped_l10n/amped_l10n.dart";
import "package:amped_playback_preferences/amped_playback_preferences.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

class _Settings extends ChangeNotifier
    implements VideoSettings, PlaybackSettings {
  @override
  bool videoAutoOpen = false;
  @override
  bool videoAutoClose = false;
  @override
  bool videoStopOnClose = true;
  @override
  bool autoResume = false;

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
}

Future<void> _show(WidgetTester tester, Widget page) => tester.pumpWidget(
  MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(body: page),
  ),
);

void main() {
  testWidgets("the Video page changes the three video settings", (
    tester,
  ) async {
    final settings = _Settings();
    await _show(tester, VideoPage(settings: settings));

    final switches = find.byType(Switch);
    expect(switches, findsNWidgets(3));
    await tester.tap(switches.at(0));
    await tester.tap(switches.at(1));
    await tester.tap(switches.at(2));
    await tester.pump();

    expect(settings.videoAutoOpen, isTrue);
    expect(settings.videoAutoClose, isTrue);
    expect(settings.videoStopOnClose, isFalse);
  });

  testWidgets("the Playback page changes whether playback resumes", (
    tester,
  ) async {
    final settings = _Settings();
    await _show(tester, PlaybackPage(settings: settings));

    await tester.tap(find.byType(Switch));
    await tester.pump();

    expect(settings.autoResume, isTrue);
  });

  test("each page is a spec under its own key", () {
    final settings = _Settings();

    expect(VideoPage.spec(settings: settings).page, videoPreferences);
    expect(PlaybackPage.spec(settings: settings).page, playbackPreferences);
  });
}
