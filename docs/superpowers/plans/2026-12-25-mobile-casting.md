# Casting from the Phone Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** The phone's main menu sends what is playing elsewhere: AirPlay on iOS, Chromecast and FCast on Android, both while locked.

**Architecture:** iOS only opens the system's route picker; the player is unaware. Android reuses `VideoCastController`, `CastPlayback` and `CastDeviceList`, finds devices with the system's NSD, and holds Wi-Fi and wake locks while casting.

**Tech Stack:** Flutter pub workspace, `dart_cast` (vendored), `nsd` ^5.0.1, Kotlin and Swift in the `amped/device` channel.

**Spec:** [docs/superpowers/specs/2026-12-25-mobile-casting-design.md](../specs/2026-12-25-mobile-casting-design.md)

## Global Constraints

- No silent audio; nothing keeps an iPhone awake while it plays nothing.
- A device that disconnects or stops by itself leaves the phone paused at that position. Stop casting goes on playing on the phone.
- Desktop behavior stays as it is, except where a task says otherwise.
- Every user-facing string is a catalog key; American English; comments say what the code does now.
- A feature never depends on another feature. No method returns a widget.
- Coverage never drops below `tool/ci/coverage_threshold.txt`.
- Before every commit: `dart format lib test tool && dart fix --apply`, `flutter analyze` clean; for a touched package also `flutter analyze`, `flutter test` and `dart fix --apply` inside it.
- Commit messages carry no attribution lines. Branch: `feat/mobile-casting`.

Setup, once: `flutter pub get && dart run build_runner build --workspace`. In a worktree, try plain `pub get` first; never hand-write `pubspec_overrides.yaml`.

## Review Focus

1. The queue reaches a track that cannot be cast (a share) while the phone is locked: the phone ends the cast paused, not aloud (Task 1).
2. The phone leaves the Wi-Fi mid-cast: paused at the position, locks released (Tasks 1 and 5).
3. The device's own remote paused it, then the cast ends: the player shows paused, not "playing" in silence (Task 2).
4. The sheet is closed before discovery has started: the system search is still stopped (Task 4).
5. Search fails to start (Wi-Fi off): the sheet says no devices were found (Task 4).

---

### Task 1: The controller knows a dropped cast

**Files:**
- Modify: `packages/feature/amped_video_cast/lib/src/services/video_cast.dart`, `lib/src/app/cast_playback.dart`
- Test: `packages/feature/amped_video_cast/test/video_cast_session_test.dart`, `test/cast_playback_test.dart`

**Interfaces:**
- Produces: `VideoCastController({CastService? service, MdnsLookup? lookup, bool pauseWhenLost = false, onStarted, onEnded, onFinished})`; `Future<void> drop()`, which ends a cast that was not asked to stop.

`onEnded` gets `wasPaused: true` when `pauseWhenLost` and the cast ends by: `SessionState.disconnected`, the device dropping the track (the `idle` branch), a following track failing to load, or `drop()`. `stop()` is unchanged. `lookup` is passed as `mdnsLookup` to both default providers. `CastPlayback.castTo` calls `drop()` where it now calls `stop()` for a track that cannot be cast.

- [ ] **Step 1: Write the failing tests** (extend the file's `start` helper and `events` list)

```dart
for (final lost in [SessionState.disconnected, SessionState.idle]) {
  test("a cast lost as $lost comes back paused where asked", () async {
    // cast built with pauseWhenLost: true
    await start();
    sessions.single.updatePosition(const Duration(seconds: 20));
    await pumpEventQueue();
    sessions.single.stateMachine.forceState(lost);
    await pumpEventQueue();
    expect(events.last, "ended 20 true");
  });
}
test("a stop asked for keeps playing", () async { /* pauseWhenLost: true, await cast.stop() */ expect(events.last, "ended 10 false"); });
test("drop comes back paused", () async { /* await cast.drop() */ expect(events.last, "ended 10 true"); });
test("without pauseWhenLost a disconnect keeps playing", () async { expect(events.last, "ended 10 false"); });
```

Add one for a following load that throws (`events.last` ends in `true`). In `test/cast_playback_test.dart`, change the held, uncastable case to expect `"drop"` and give `_Cast` a `drop()` recording it.

- [ ] **Step 2:** `cd packages/feature/amped_video_cast && flutter test` and `flutter test test/cast_playback_test.dart`. Expected: FAIL, `pauseWhenLost` and `drop` undefined.
- [ ] **Step 3: Implement** with a private `Future<void> _stop({bool silent = false, bool lost = false})` behind `stop` and `drop`.
- [ ] **Step 4:** Run both again. Expected: PASS.
- [ ] **Step 5: Commit** `feat: bring a dropped cast back paused`

### Task 2: The player on a phone

**Files:**
- Modify: `lib/src/player/player_state.dart` (`castEnded`, `systemVolumeChanged`), `lib/src/mobile/mobile_audio_focus.dart`
- Test: `test/cast_volume_test.dart` (create), `test/mobile/mobile_audio_focus_test.dart`

**Interfaces:**
- Produces: `systemVolumeChanged` also calls `cast?.setVolume(volume / 255)`. `castEnded(at, true)` while `playing` leaves `playing == false`, `paused == true`, `playIcon == 1`, ticker stopped. `MobileAudioFocus` leaves a casting player alone.

- [ ] **Step 1: Write the failing tests**

```dart
// cast_volume_test.dart, with a VideoCast fake recording setVolume
test("the phone's volume buttons set the device's volume", () {
  player.cast = device;
  player.systemVolumeChanged(0.5);
  expect(device.volumes, [closeTo(0.5, 0.01)]);
});
// same file: start a track, then castEnded(Duration.zero, true)
expect((player.playing, player.paused, player.playIcon), (false, true, 1));

// mobile_audio_focus_test.dart: _Player gains `bool casting = false;`
test("a call, another sound or unplugging leaves a cast playing", () {
  player..playing = true..casting = true;
  focus.interrupted(AudioInterruptionEvent(true, AudioInterruptionType.pause));
  focus.unplugged();
  expect(player.playing, isTrue);
});
test("a refused audio session does not pause a cast", ...); // session.grants = false, casting; playing stays true
```

- [ ] **Step 2:** `flutter test test/cast_volume_test.dart test/mobile/mobile_audio_focus_test.dart`. Expected: FAIL.
- [ ] **Step 3: Implement.** `interrupted`, `unplugged` and the refusal in `_take` return early on `player.casting`.
- [ ] **Step 4:** Run again, then `flutter test`. Expected: PASS.
- [ ] **Step 5: Commit** `feat: let a cast outlast the phone's interruptions`

### Task 3: The device list in a sheet

**Files:**
- Create: `packages/feature/amped_video_cast/lib/src/widgets/cast_sheet.dart`
- Modify: `.../lib/src/widgets/cast_button.dart` (`CastDeviceList` gains `this.width = 260`, type `double`), `.../lib/amped_video_cast.dart`, `.../lib/l10n/video_cast_en.arb`
- Test: `packages/feature/amped_video_cast/test/cast_sheet_test.dart`

**Interfaces:**
- Produces: `CastSheet({required VideoCastController cast, required Future<void> Function(CastTarget) onCast})`, exported; `String castFailureText(Locale locale, CastFailure failure)`, exported.

`CastSheet` follows the controller, shows `CastDeviceList` at `double.infinity` width under its own `Localizations.override`, and calls `cast.discover()` once when opened unless `active || connecting`. It stays open after a choice. `videoCastUnsupported` becomes `"This kind of file can't be cast"` (the desktop casts sound too); run `flutter gen-l10n` in the package.

- [ ] **Step 1: Write the failing tests** with `FakeDiscovery` from `fake_cast.dart`

```dart
testWidgets("opening searches once and lists what is found", (t) async {
  // one device "Living room"; pump CastSheet in a MaterialApp; pumpAndSettle
  expect(find.text("Living room"), findsOneWidget);
  expect(discovery.scans, 1);
});
testWidgets("with nothing found it says so and does not search again", ...); // find.text("No devices found"), scans == 1
testWidgets("tapping a device casts to it", ...); // onCast received the target
testWidgets("opening during a cast offers Stop casting and does not search", ...); // scans unchanged
```

- [ ] **Step 2:** `flutter test test/cast_sheet_test.dart`. Expected: FAIL, `CastSheet` undefined.
- [ ] **Step 3: Implement.**
- [ ] **Step 4:** `flutter test` in the package. Expected: PASS.
- [ ] **Step 5: Commit** `feat: add a sheet of cast devices`

### Task 4: Finding devices with the system

**Files:**
- Create: `lib/src/mobile/nsd_lookup.dart`
- Modify: `pubspec.yaml` (`nsd: ^5.0.1`, `dart_cast` is already there), `android/app/src/main/AndroidManifest.xml` (add `android.permission.CHANGE_WIFI_MULTICAST_STATE`)
- Test: `test/mobile/nsd_lookup_test.dart`

**Interfaces:**
- Produces: `MdnsLookup nsdLookup({Future<nsd.Discovery> Function(String type) start, Future<void> Function(nsd.Discovery) stop, Duration window = const Duration(seconds: 5)})`. The defaults call `nsd.startDiscovery(type, ipLookupType: nsd.IpLookupType.any)` and `nsd.stopDiscovery`.

The type loses its `.local` suffix. A found `Service` becomes `MdnsServiceInfo(name:, host: <first IPv4 address>, port:, txtRecords: <UTF-8 decoded, null as "">)`; one without name, port or IPv4 address is skipped. The stream ends after `window`. Cancel and end both stop the discovery, also one that finishes starting after the cancel. A start that throws is logged with `Arcane.log` and ends the stream empty.

- [ ] **Step 1: Write the failing tests** with a fake `start` returning a `nsd.Discovery("1")` the test `add`s services to

```dart
expect(asked, ["_googlecast._tcp"]);   // from "_googlecast._tcp.local"
expect(info.host, "192.168.1.20");     // IPv4 chosen over an IPv6 listed first
expect(info.txtRecords, {"fn": "Kitchen", "fp": ""});
test("a service without an IPv4 address is skipped", ...);
test("a failed start ends empty", ...);                   // emitsDone, no error
test("cancelled before it started, it is still stopped", ...); // stopped == 1
```

- [ ] **Step 2:** `flutter pub get && flutter test test/mobile/nsd_lookup_test.dart`. Expected: FAIL, `nsdLookup` undefined. If `Discovery`'s API differs from the above, follow the installed package.
- [ ] **Step 3: Implement** with a `StreamController` and `addServiceListener`, handling `ServiceStatus.found`.
- [ ] **Step 4:** Run again, then `dart run tool/ci/check_dependencies.dart`. Expected: PASS.
- [ ] **Step 5: Commit** `feat: find cast devices with Android's service discovery`

### Task 5: Staying awake while casting

**Files:**
- Create: `lib/src/mobile/cast_keep_awake.dart`
- Modify: `lib/src/mobile/device_bridge.dart`, `packages/core/amped_device/android/src/main/kotlin/com/ampedplayer/amped_device/AmpedDevicePlugin.kt`
- Test: `test/mobile/cast_keep_awake_test.dart`, `test/mobile/device_bridge_test.dart`

**Interfaces:**
- Produces: `Future<void> DeviceBridge.setCastAwake(bool awake)` → method `"castAwake"`, argument `{"awake": bool}`; `class CastKeepAwake { CastKeepAwake(VideoCastController cast, DeviceBridge bridge); void dispose(); }`.

It holds while `cast.active || cast.connecting`, calls the bridge only on a change, and releases on `dispose`. Channel errors are logged, not thrown. Kotlin holds a `WifiManager.WifiLock` (`WIFI_MODE_FULL_HIGH_PERF`, deprecation suppressed) and a `PowerManager.PARTIAL_WAKE_LOCK`, not reference counted, released on `false` and in `onDetachedFromEngine`.

- [ ] **Step 1: Write the failing tests**

```dart
test("awake from connecting to the end, told once each way", () async {
  cast..connecting = true..changed();
  cast..connecting = false..active = true..changed();
  cast..changed();            // a position tick
  cast..active = false..changed();
  await pumpEventQueue();
  expect(calls, [true, false]);
});
test("disposing during a cast releases", ...); // calls == [true, false]
// device_bridge_test: method "castAwake", arguments {"awake": true}
```

- [ ] **Step 2:** `flutter test test/mobile/cast_keep_awake_test.dart test/mobile/device_bridge_test.dart`. Expected: FAIL.
- [ ] **Step 3: Implement** both sides.
- [ ] **Step 4:** Run again; `flutter build apk --debug`. Expected: PASS, APK built.
- [ ] **Step 5: Commit** `feat: keep Android awake during a cast`

### Task 6: AirPlay's list on iOS

**Files:**
- Modify: `lib/src/mobile/device_bridge.dart`, `ios/Runner/AmpedDevicePlugin.swift`
- Test: `test/mobile/device_bridge_test.dart`

**Interfaces:**
- Produces: `Future<void> DeviceBridge.showRoutePicker()` → method `"showRoutePicker"`, no arguments.

Swift adds an `AVRoutePickerView` to the key window, sends `.touchUpInside` to its `UIButton` subview, and removes the view when the picker's delegate reports `routePickerViewDidEndPresentingRoutes` (import `AVKit`).

- [ ] **Step 1: Write the failing test:** `expect(calls.single.method, "showRoutePicker");`
- [ ] **Step 2:** `flutter test test/mobile/device_bridge_test.dart`. Expected: FAIL.
- [ ] **Step 3: Implement** both sides.
- [ ] **Step 4:** Run again; `flutter build ios --debug --no-codesign`. Expected: PASS, build succeeds.
- [ ] **Step 5: Commit** `feat: open the AirPlay list from Dart`

### Task 7: The menu entries, the wiring and the docs

**Files:**
- Modify: `lib/src/mobile/mobile_menus.dart`, `lib/src/mobile/mobile_shell.dart`, `packages/core/amped_l10n/lib/l10n/app_en.arb`, `docs/app-layer.md`, `GLOSSARY.md`, `CHANGELOG.md`, the spec
- Test: `test/mobile/mobile_menus_test.dart`, `test/mobile/mobile_shell_test.dart`

**Interfaces:**
- Consumes: everything Tasks 1 to 6 produce.
- Produces: `MobileShell({..., bool? airPlay, VideoCastController? cast})`, `airPlay` defaulting to `Platform.isIOS`. `MobileMenus` gains `required bool airPlay`, `required bool Function() offersCast`, `required VoidCallback showCast`, `required VoidCallback showAirPlay`. Catalog keys `mobileCast` = "Cast", `mobileAirPlay` = "AirPlay".

After the bookmarks entry: AirPlay (icon `Icons.airplay`) always when `airPlay`; otherwise Cast (icon `Icons.cast`) when `offersCast()`, which is `cast.active || cast.connecting || ((player.playing || player.paused) && VideoCastController.canCast(<current location>))`. A phone menu hides what it cannot do, so there is no disabled entry.

Without `airPlay`, the shell owns a `VideoCastController(lookup: nsdLookup(), pauseWhenLost: true, onStarted: player.castStarted, onEnded: player.castEnded, onFinished: player.castFinished)`, a `CastPlayback(readCover: readCover)` and a `CastKeepAwake`; sets `player.cast` and `player.castFollow` as `AmpedShell` does; and disposes them. `showCast` opens `CastSheet` in `showModalBottomSheet`. A `failure` that appears while the sheet is closed goes to `showMessage(castFailureText(...))`. With `airPlay`, none of these objects exist.

- [ ] **Step 1: Write the failing tests**

```dart
test("an iPhone's main menu offers AirPlay and no Cast", ...);   // labels contain "AirPlay", not "Cast"
test("Android offers Cast only with something to cast", ...);    // nothing playing: no "Cast"; playing: "Cast"
test("Cast stays while a cast is on", ...);
testWidgets("Cast opens the device list", ...);                 // find.byType(CastSheet)
testWidgets("AirPlay asks the phone for its list", ...);        // channel saw "showRoutePicker"
test("the player follows the shell's cast on Android", ...);    // identical(player.cast, cast)
testWidgets("a failure with the sheet closed shows a message", ...); // cast.failed(); find.text("Couldn't cast to the device")
```

- [ ] **Step 2:** `flutter test test/mobile/mobile_menus_test.dart test/mobile/mobile_shell_test.dart`. Expected: FAIL.
- [ ] **Step 3: Implement**, then `flutter gen-l10n` in `packages/core/amped_l10n`.
- [ ] **Step 4: Docs.** `docs/app-layer.md`: a short paragraph on the phone's AirPlay and Cast. GLOSSARY.md: define **AirPlay** beside **FCast**. CHANGELOG under Unreleased, in new `### [android]` and `### [ios]` groups in alphabetical order:
  `- [android] Cast what is playing to a Chromecast or FCast device from the main menu.`
  `- [ios] Pick an AirPlay speaker from the main menu.`
  Spec: the Android menu section says the sheet is `CastSheet`, built on `CastDeviceList`, and that the entry is hidden, not disabled.
- [ ] **Step 5: Full checks.** `dart run tool/ci/check_dependencies.dart`, `dart run tool/ci/check_localizations.dart`, `dart tool/ci/check_widget_methods.dart`, `flutter analyze`, the package analyze loop from AGENTS.md, `dart run tool/ci/coverage.dart --check`. Expected: all pass.
- [ ] **Step 6: Commit** `feat: cast from the phone's main menu`

### Task 8: On real hardware (the user's)

Nothing here can be proven on a simulator.

- [ ] iPhone and an AirPlay speaker: the list opens; sound follows the choice; locked, the next track plays there; lock screen controls work. If the sound stays on the phone, set the session's route sharing policy to long form audio in `MobileAudioFocus.start` and retest.
- [ ] Android and a Chromecast: found; a phone file, a server track and a station play; locked for ten minutes, the queue advances; volume buttons, locked and unlocked; Wi-Fi off mid-cast leaves the phone paused.
- [ ] Android and an FCast receiver: it is found (its `fp` TXT record must survive NSD).
