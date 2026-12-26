# Cast Picker With Volume In The Row Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A cast device list with an icon per device, where dragging across the selected row sets that device's volume.

**Architecture:** `VideoCastController` learns the device's level and kind. `PlayerState` follows that level while casting and restores its own afterwards, so the player slider, mute and Android's system volume stay in step. `CastDeviceList` is rebuilt from rows and reports drags to the player.

**Tech Stack:** Flutter, `dart_cast`, `flutter_svg`, `volume_controller`, `flutter gen-l10n`.

**Spec:** `docs/superpowers/specs/2026-12-26-cast-picker-volume-design.md`

## Global Constraints

- Android and desktop only; iOS keeps the AirPlay list. The desktop Cast submenu is unchanged.
- Connecting never sends Amped's volume to a device.
- The FCast logo is shown without its background, in the icon color, used in the device list only, never as an app icon; the README says Amped is not affiliated with FUTO.
- Every user-facing string is a catalog key in `packages/feature/amped_video_cast/lib/l10n/video_cast_en.arb`; run `flutter gen-l10n` in that package and commit the output.
- No method returns a widget. American English. Coverage never drops.
- Before the first commit: `git branch -m feat/cast-picker-volume`. No attribution lines in commits.
- Before testing, make sure this worktree resolves its own packages (`flutter pub get`), not the main checkout's.
- Before each commit, in the repo root: `dart format lib test tool packages && dart fix --apply && flutter analyze`, plus `flutter analyze` and `dart fix --apply` inside each package touched.
- "Run the package tests" means `cd packages/feature/amped_video_cast && flutter test`; "run the app tests" means `flutter test` at the root.

## Review Focus

- A device that never reports a level: the row has no fill and cannot be dragged; the player's volume stays as it was (Tasks 3, 5).
- Switching devices, then the new one fails or the user stops: the track comes back here (Task 2).
- Late reports from the device during a drag: the level does not jump back (Task 2).
- Android rounds the system volume to steps: the rounded value is not sent to the device (Task 4).
- The shell is disposed mid-cast: the earlier volume is restored (Task 3). A killed process cannot restore it; that is accepted.

---

### Task 1: What a device is

**Files:**
- Modify: `packages/feature/amped_video_cast/lib/src/services/video_cast.dart`
- Test: `packages/feature/amped_video_cast/test/video_cast_test.dart`

**Interfaces:**
- Produces: `enum CastDeviceKind { tv, speaker, group, receiver }`; `CastTarget({required String id, required String name, CastProtocol protocol = CastProtocol.chromecast, CastDeviceKind kind = CastDeviceKind.tv})`; `static CastDeviceKind VideoCastController.kindOf(CastDevice device)`. Export `CastDeviceKind` from `amped_video_cast.dart`.

- [ ] **Step 1: Write the failing test** (reuse `device` from `fake_cast.dart`, adding an optional `metadata` parameter to it)

```dart
test("a device's kind comes from what it says of itself", () {
  CastDeviceKind kind(Map<String, String> txt, [CastProtocol? protocol]) =>
      VideoCastController.kindOf(device("1", "d",
          protocol: protocol ?? CastProtocol.chromecast, metadata: txt));

  expect(kind({"md": "Chromecast", "ca": "4101"}), CastDeviceKind.tv);
  expect(kind({"md": "Google Home", "ca": "2052"}), CastDeviceKind.speaker);
  expect(kind({"md": "Google Cast Group", "ca": "2084"}), CastDeviceKind.group);
  expect(kind({}), CastDeviceKind.tv);
  expect(kind({}, CastProtocol.fcast), CastDeviceKind.receiver);
});
```

- [ ] **Step 2: Run the package tests.** Expected: FAIL, `kindOf` is not defined.
- [ ] **Step 3: Implement.** FCast → `receiver`. Else `md == "Google Cast Group"` or `ca & 32 != 0` → `group`; else `ca` parses and `ca & 1 == 0` → `speaker`; else `tv`. `discover()` fills `protocol` and `kind`.
- [ ] **Step 4: Run the package tests.** Expected: PASS.
- [ ] **Step 5: Commit** `feat: cast targets say what kind of device they are`

### Task 2: The controller follows the device's volume

**Files:**
- Modify: `packages/core/dart_cast/lib/src/core/cast_session.dart`
- Modify: `packages/feature/amped_video_cast/lib/src/services/video_cast.dart`
- Modify: `lib/src/app/cast_playback.dart` (drop the `volume:` argument)
- Test: `packages/feature/amped_video_cast/test/video_cast_session_test.dart`, `packages/core/dart_cast/test/core_basics_test.dart`; drop `volume:` from `cast(` calls in the package tests and from the fake's override in `test/cast_playback_test.dart`

**Interfaces:**
- Produces: `double? get CastSession.volume` (the last reported level); on `VideoCast`: `double? get volume => null;` and `bool get switching => false;`; `VideoCastController.cast(target, location, {required title, required from, required paused, picture})` with no `volume`.

- [ ] **Step 1: Write the failing tests.** In `core_basics_test.dart`: after `session.updateVolume(0.4)`, `session.volume` is `0.4`, and it is `null` before. In `video_cast_session_test.dart`, using its existing fake session and setup:
  - `"connecting takes the device's level and sends none"`: the session reports `0.3` during `connect`; after `cast(...)`, `cast.volume == 0.3` and `session.calls == ["load"]` (this replaces the `"volume 1.0"` expectations).
  - `"a level reported later is followed"`: `session.updateVolume(0.6)` → `cast.volume == 0.6` and listeners are told.
  - `"reports just after a change are ignored"` (`fakeAsync`): `setVolume(0.8)`, report `0.5` → still `0.8`; elapse 501 ms, report `0.5` → `0.5`.
  - `"before the device plays, no level is sent"`: `setVolume` while `connecting` adds no `volume` call.
  - `"switching devices keeps the track away"`: cast to A, then to B with B's load held open: `switching` is true. Let it throw: `onEnded` is called once with the position and `pauseWhenLost`, `switching` is false.
  - `"stopping while switching brings the track back"`: same, but `stop()` → `onEnded` is called once.
- [ ] **Step 2: Run both test files.** Expected: FAIL.
- [ ] **Step 3: Implement.**
  - `CastSession.updateVolume` stores the value behind `volume`.
  - After connecting (not when following): set the level from `session.volume` and listen to `session.volumeStream`. `_end` clears the level and the timer.
  - `setVolume` does nothing unless `active`; otherwise stores the clamped level, starts a 500 ms `Timer` during which reports are ignored, sends, and notifies.
  - A private `_away` is set where `onStarted` is called and cleared in `_stop` and on a failed load, not in `_end`. `switching => _connecting && _away`. `_stop` and the failure path call `onEnded` when `_away` was true, in addition to today's conditions.
  - Delete the `session.setVolume` call after `loadMedia`.
- [ ] **Step 4: Run the package tests, `cd packages/core/dart_cast && flutter test`, and the app tests.** Expected: PASS.
- [ ] **Step 5: Commit** `feat: take a cast device's volume instead of sending ours`

### Task 3: The player's volume is the device's while casting

**Files:**
- Modify: `lib/src/player/player_state.dart`
- Test: `test/cast_volume_test.dart`

**Interfaces:**
- Consumes: `VideoCast.volume`, `.active`, `.connecting`, `.switching`.
- Produces: `PlayerState.cast` as a getter and setter that adds and removes a listener; `casting` is `(cast?.active ?? false) || (cast?.switching ?? false)`.

- [ ] **Step 1: Write the failing tests.** Give `_Device` a settable `volume` and `switching`, and have the tests call `notifyListeners()` on it. Each starts with `player.setVolume(200)` before assigning `player.cast`, and records `player.onVolumeSet`.
  - Active device at `0.2`: `player.volume == 51`, `onVolumeSet` got `51/255`, `device.volumes` is empty.
  - Then `active = false`: `player.volume == 200`, `onVolumeSet` got `200/255`.
  - Connecting, not active, level `0.2`: `player.volume == 200`.
  - Active with a `null` level: `player.volume == 200`; then `setVolume(100)`, then `active = false`: back to `200`.
  - `player.cast = null` while casting: back to `200`.
  - `switching = true, connecting = true, active = false`: `casting` is true and the volume is not restored.
- [ ] **Step 2: Run `flutter test test/cast_volume_test.dart`.** Expected: FAIL.
- [ ] **Step 3: Implement.** One listener: if `active` and the level is not null, save the current volume once, then apply `(level * 255).round()` to `volume`, the engines and `onVolumeSet` without calling `cast.setVolume`; if neither `active` nor `connecting`, apply and clear the saved volume. `setVolume` saves the volume first when `casting` and none is saved. Removing the cast restores too.
- [ ] **Step 4: Run the app tests.** Expected: PASS.
- [ ] **Step 5: Commit** `feat: the volume slider shows the cast device's level`

### Task 4: Android's volume echo stays on the phone

**Files:**
- Modify: `lib/src/mobile/mobile_system_volume.dart`
- Test: create `test/mobile/mobile_system_volume_test.dart`

- [ ] **Step 1: Write the failing test.** A fake `implements VolumeController` (with `noSuchMethod`) that keeps the `addListener` callback, rounds `setVolume` to fifteenths and returns that from `getVolume`. With a cast device as in `test/cast_volume_test.dart`: after `player.setVolume(128)` and `pumpEventQueue()`, firing the listener with `8 / 15` leaves `device.volumes == [128 / 255]` and `player.volume == 128`; firing `9 / 15` sends `9 / 15` (closeTo 0.01).
- [ ] **Step 2: Run it.** Expected: FAIL, the rounded value is sent too.
- [ ] **Step 3: Implement.** Listen through a private method. It ignores events while a `setVolume` is in flight and events within `0.001` of the value `getVolume()` returned after the last set; anything else goes to `player.systemVolumeChanged` and forgets that value.
- [ ] **Step 4: Run the app tests.** Expected: PASS.
- [ ] **Step 5: Commit** `fix: don't send Android's rounded volume back to a cast device`

### Task 5: The device list

**Files:**
- Create: `packages/feature/amped_video_cast/lib/src/widgets/cast_device_row.dart`
- Create: `packages/feature/amped_video_cast/assets/fcast_logo.svg`
- Modify: `.../lib/src/widgets/cast_button.dart`, `.../lib/src/widgets/cast_sheet.dart`, `.../pubspec.yaml` (`flutter_svg: ^2.2.0`, the asset), `.../lib/l10n/video_cast_en.arb`
- Modify: `lib/src/app/video_cast_button.dart`, `lib/src/mobile/mobile_shell.dart` (pass `onVolume`), `README.md`
- Test: `.../test/cast_sheet_test.dart`, `.../test/video_cast_session_test.dart` (its `CastDeviceList` test)

**Interfaces:**
- Consumes: `CastTarget.protocol`, `.kind`; `VideoCast.volume`; `PlayerState.setVolume(int)`.
- Produces:
  - `CastDeviceRow({required Widget icon, required String name, String? detail, bool selected = false, double? level, ValueChanged<double>? onLevel, String? levelLabel, VoidCallback? onTap})`
  - `CastDeviceList` adds `required bool connecting`, `required double? volume`, `required ValueChanged<double> onVolume`, `required bool onPhone`, `VoidCallback? onActivity`
  - `CastSheet` and `CastButton` add `required ValueChanged<double> onVolume`
- New keys: `videoCastThisPhone` "This phone", `videoCastThisComputer` "This computer", `videoCastConnecting` "Connecting…", `videoCastVolume` "{device} volume", `videoCastChromecast` "Chromecast", `videoCastFcast` "FCast".

The app passes `onVolume: (level) => player.setVolume((level * 255).round())`.

- [ ] **Step 1: Get the logo.** With the user's approval, download `https://fcast.org/images/logo.svg` to the asset path. Open it and check that it is the FCast mark and that `flutter_svg` draws it. If it is not, stop and ask.
- [ ] **Step 2: Write the failing widget tests**, with a fake session that reports `0.5` on connect:
  - `"This phone is selected until something is cast"`.
  - `"dragging the selected row changes the level by the distance"`: drag the row by a quarter of its width from near its left edge; `onVolume` last got `closeTo(0.75, 0.05)`.
  - `"a tap or a vertical drag changes no level"`: `onVolume` is never called.
  - `"the arrow keys move it by 5%"`: `0.55` after right arrow.
  - `"a screen reader has a slider"`: semantics of the row has `isSlider: true`, `value: "50%"`.
  - `"no level, no fill and no drag"`; `"a connecting row says so and cannot be dragged"`.
  - `"other devices stay listed while casting"`; tapping one calls `onCast` with it.
  - `"choosing This phone stops the cast"` (replaces the "Stop casting" test).
  - `"an FCast receiver shows its logo, a speaker a speaker"`.
- [ ] **Step 3: Run the package tests.** Expected: FAIL.
- [ ] **Step 4: Implement.**
  - Row: `GestureDetector.onHorizontalDragUpdate` adds `delta.dx / width`, clamped; keep the dragged value locally until the drag ends. Fill is `colorScheme.inverseSurface`, with a second copy of the content in `onInverseSurface` clipped to the fill, so both sides stay readable. With `onLevel` set, wrap in `Focus` (left and right arrows) and `Semantics(slider: true)` with increase and decrease.
  - List: the here row, then one row per target (the cast one first if discovery no longer lists it), then today's failure, searching, none and Search again entries. Icons: `Icons.smartphone`, `Icons.computer`, `Icons.tv`, `Icons.speaker`, `Icons.speaker_group`; `receiver` is `SvgPicture.asset("assets/fcast_logo.svg", package: "amped_video_cast")` filtered to the icon color.
  - A drag calls `onActivity`, so the video's controls stay shown.
  - The drop-down wraps the list in a dark `Theme`; the sheet uses the app's.
  - README, under License: "Amped is an independent implementation of the FCast protocol. It is not affiliated with FUTO. FCast is a registered trademark of FUTO."
- [ ] **Step 5: Run `flutter gen-l10n`, the package tests, the app tests and `dart run tool/ci/check_localizations.dart`.** Expected: PASS.
- [ ] **Step 6: Commit** `feat: device icons and drag-to-set volume in the cast list`

### Task 6: The phone sheet's header and search

**Files:**
- Create: `lib/src/mobile/cast_sheet_header.dart`
- Modify: `.../lib/src/widgets/cast_sheet.dart`, `lib/src/mobile/mobile_shell.dart`
- Test: `.../test/cast_sheet_test.dart`, `test/mobile/mobile_cast_test.dart`

**Interfaces:**
- Produces: `CastSheet(..., Widget? header)`; `CastSheetHeader({required PlayerState player, required NowPlayingArt art})`, fed `shell.albumArt`.

- [ ] **Step 1: Write the failing tests.** In `mobile_cast_test.dart`, `"the sheet says what plays"`: with `a.mp3` playing, open Cast and find a `CastSheetHeader` showing the entry's `trackTitle ?? playingTitle`. In `cast_sheet_test.dart`, opening during a cast now expects `discovery.scans == 2`; opening while connecting expects no new scan.
- [ ] **Step 2: Run both.** Expected: FAIL.
- [ ] **Step 3: Implement.** The header listens to the player and the art, and shows the cover (`RawImage`, or a music note), the title, and the artist when known. `CastSheet.initState` searches unless `cast.connecting`.
- [ ] **Step 4: Run the package and app tests.** Expected: PASS.
- [ ] **Step 5: Commit** `feat: show what plays at the top of the phone's cast list`

### Task 7: Documents

**Files:**
- Modify: `GLOSSARY.md`, `docs/app-layer.md`, `CHANGELOG.md`

- [ ] **Step 1:** In `GLOSSARY.md`, after **FCast**, define **Cast device kind** (TV, speaker, group or FCast receiver). In the casting section of `docs/app-layer.md`, say how the list works and that the player's volume is the device's while casting.
- [ ] **Step 2:** In `CHANGELOG.md`, add `## Unreleased` above the newest version and `### [android]` under it: `- [android] [desktop] The cast list shows an icon for each device, and you can drag across the one in use to set its volume. Connecting keeps the device's own volume.`
- [ ] **Step 3: Run `flutter test test/changelog_test.dart` and `dart run tool/ci/coverage.dart --check`.** Expected: PASS.
- [ ] **Step 4: Commit** `docs: describe the cast list and its volume`

After Task 7, try the drag and the reported levels on a real Chromecast and FCast receiver.
