import "package:amped_l10n/amped_l10n.dart";
import "package:amped_system_tray/amped_system_tray.dart";
import "package:amped_system_tray/src/classes/tray_mini_player.dart";
import "package:flutter/widgets.dart" show Locale;
import "package:flutter_test/flutter_test.dart";
import "package:window_dock/window_dock.dart";

void main() {
  final l10n = lookupAppLocalizations(const Locale("en"));

  List<NativeMenuItem> build({
    bool asCard = false,
    bool showProgress = true,
    String? title = "Resonance",
    bool playing = true,
    bool paused = false,
    bool hasTracks = true,
    int? durationSec = 212,
    String? subtitle = "Home · Odyssey",
  }) => trayMiniPlayerItems(
    localizations: l10n,
    title: title,
    subtitle: subtitle,
    artwork: null,
    playing: playing,
    paused: paused,
    hasTracks: hasTracks,
    shuffle: false,
    repeatMode: 0,
    elapsedSec: 84,
    durationSec: durationSec,
    showProgress: showProgress,
    showArtwork: true,
    asCard: asCard,
    onTogglePlay: () {},
    onPrevious: () {},
    onNext: () {},
    onShuffle: () {},
    onRepeat: () {},
  );

  test("clock formats minutes and hours", () {
    expect(trayClock(84), "1:24");
    expect(trayClock(3725), "1:02:05");
    expect(trayClock(-3), "0:00");
  });

  test("progress text fills the bar and handles unknown lengths", () {
    expect(trayProgressText(84, 212), "1:24 ▰▰▰▰▰▱▱▱▱▱▱▱ 3:32");
    expect(trayProgressText(0, 212), "0:00 ▱▱▱▱▱▱▱▱▱▱▱▱ 3:32");
    expect(trayProgressText(300, 212), "5:00 ▰▰▰▰▰▰▰▰▰▰▰▰ 3:32");
    expect(trayProgressText(84, null), "1:24");
  });

  test("shows the track, a live progress row and the controls", () {
    final items = build();
    final labels = [for (final item in items) item.label];
    expect(labels, [
      "Resonance",
      "Home · Odyssey",
      "1:24 ▰▰▰▰▰▱▱▱▱▱▱▱ 3:32",
      "",
      "Pause",
      "Previous",
      "Next",
      "Shuffle",
      "Repeat",
      "",
    ]);
    expect(items[2].live, isTrue);
    expect(items.last.separator, isTrue);
  });

  test("offers Play while paused and without a track", () {
    expect(build(playing: false, paused: true)[4].label, "Play");
    final idle = build(
      title: null,
      subtitle: null,
      playing: false,
      hasTracks: false,
    );
    expect(idle.first.label, "Nothing playing");
    expect(idle.where((item) => item.live), isEmpty);
    // Shuffle is a mode and stays available; the transport rows do not.
    final transport = idle.where(
      (item) => const ["Play", "Previous", "Next"].contains(item.label),
    );
    expect(transport, hasLength(3));
    expect(transport.every((item) => !item.enabled), isTrue);
  });

  test("shortens a very long title", () {
    final items = build(title: "x" * 100);
    expect(items.first.label.length, 48);
    expect(items.first.label.endsWith("…"), isTrue);
  });

  test("leaves out the progress row when asked to", () {
    final labels = [
      for (final item in build(showProgress: false)) item.label,
    ];
    expect(labels, isNot(contains(startsWith("1:24"))));
    expect(labels, contains("Pause"));
  });

  test("the preferences compare by value and default to all on", () {
    const defaults = TrayMiniPlayerPrefs();
    expect(defaults.enabled && defaults.artwork && defaults.progress, isTrue);
    expect(defaults.copyWith(artwork: false), isNot(defaults));
    expect(defaults.copyWith(), defaults);
  });

  test("on macOS the entries are one card and a separator", () {
    final items = build(asCard: true);
    expect(items, hasLength(2));
    final card = items.first.card!;
    expect(card.title, "Resonance");
    expect(card.subtitle, "Home · Odyssey");
    expect(card.playing, isTrue);
    expect(card.elapsedSec, 84);
    expect(card.durationSec, 212);
    expect(items.last.separator, isTrue);
  });

  test("the card says nothing is playing when there is no track", () {
    final card = build(
      asCard: true,
      title: null,
      subtitle: null,
      playing: false,
      hasTracks: false,
    ).first.card!;
    expect(card.title, "Nothing playing");
    expect(card.hasTracks, isFalse);
    expect(card.durationSec, isNull);
    expect(card.elapsedSec, 0);
  });
}
