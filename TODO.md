# TODO (internal, not for commit)

## Debug-console messages from the local test suite (reported 2026-12-17)

All three reproduce identically at base `7ef09eb` — pre-existing, not caused
by the `architecture-alignment` branch. Tests pass locally and in CI; the
warnings are non-fatal (`hitTestWarningShouldBeFatal` defaults to false).

### 1. MAKI "Stack underflow" errors (benign noise)

```
scripts/visualizer.maki: MAKI error: Stack underflow (at 0xd7b, after guiobject.setxmlparam)
scripts/videoavs.maki: MAKI error: Stack underflow (at 0x2494, after layout.isvisible)
```

- Source: the built-in base skin's own script bytecode (`assets/skins` in
  `amped_classic_skin`, loaded by `loadBaseSkin()`), run by the wasabi maki VM
  during shell tests that load the classic skin.
- `MakiVM._run` (`packages/core/amped_wasabi/lib/src/maki/maki_vm.dart:300`)
  catches `MakiError`, logs it, restores the stack in `finally`, and continues.
  The VM tolerates the underflow; script callbacks that hit it abort safely.
- The `MAKI: drawer_hideVideo/drawer_hideVis` lines are the skin's drawer debug
  output, same origin.
- Decision needed: leave as-is (vendored skin content, like the vendored C
  headers), or quiet the log (e.g. log once per script+instruction). Do NOT
  edit the skin's scripts to silence it.

### 2. `test/shell_widgets_test.dart:117` — tap misses the notification

Test: "a click on the notification brings the player forward".

- Root cause: `shell.notifications.state.revealed` is false (default), so
  `_Slide` (`lib/src/app/notification_view.dart:88`) collapses the popup to
  width 0; the tap at the center of the full-screen `NotificationView`
  (400, 300) hits nothing. The test has no assertion after the tap, so it
  passes but verifies nothing beyond "does not throw".
- Proposed fix:
  1. `h.shell.notifications.add(const NotificationsPlaybackChanged(item: ...,
     playing: true))` — the production trigger for `_showPopup()`
     (`notifications_bloc.dart:203`); then `pump()` + pump `notifications.slide`.
  2. Tap the revealed content: everything inside the popup is under
     `IgnorePointer`, so use
     `tester.tapAt(tester.getRect(find.byType(NotificationDetails)).center)`
     (layout is unaffected by IgnorePointer; the opaque `GestureDetector`
     around the content still receives the tap).
  3. Assert: `SkinnedWindows.activate` (`lib/src/app/skinned_windows.dart:141`)
     calls `main.activate()` — observable via the harness's fake:
     `h.host.windows` / `shell.windowState.controllers[SkinWindow.main]` is a
     `FakeWindow` with an `activations` counter (`test/fake_windows.dart:78`).
     Verify the main controller exists in the harness before relying on it.
- Watch: `_showPopup` starts a `popupDuration` Timer; make sure it settles
  before the test ends (pump through expiry, or confirm `shell.dispose()` in
  `addTearDown` cancels it before the pending-timer check).

### 3. `test/mobile/mobile_library_view_test.dart:1229` — Import tap misses

Test: "the playlists page makes, saves and imports playlists".

- Root cause: the Import button sits at x=420 on the 390-wide phone surface —
  inside the horizontally scrolling `ButtonStrip`
  (`library_view_touch.dart:297`, `SingleChildScrollView(Axis.horizontal)`), so
  it is reachable but off-screen. The test taps `find.text("Import")` without
  `ensureVisible`, the tap misses, the file-picker path is never exercised, and
  the trailing `expect(tester.takeException(), isNull)` is vacuous. Not a
  layout bug.
- Proposed fix: `await tester.ensureVisible(find.text("Import"));` before the
  tap (same pattern as the `enqueue` helper at line ~237). Then verify the tap
  landing does not throw (the picker "cannot be chosen" in tests — the import
  path must handle that gracefully; the test already expects no exception).

### After fixing

Re-run `flutter test` locally, confirm the warnings are gone, then decide
whether these ride a follow-up PR or join #126 as a test-only commit (no
changelog entry needed for test-only changes).

## Status (updated 2026-12-17)

- Item 2 fixed: the test now reveals the popup via
  `NotificationsPlaybackChanged(item: "a track", playing: true)` in
  `runAsync` + `pumpEventQueue`, pumps through the slide, taps with
  `tapAt` at the revealed `NotificationDetails` centre, and asserts the
  main `FakeWindow.activations` counter rose. (The 5s popup timer is a real
  timer cancelled by `shell.dispose()` in the harness teardown; the pending
  check does not fire.)
- Item 3 fixed: `ensureVisible(find.text("Import"))` before the tap. The
  import path now actually runs: `openFile` throws `MissingPluginException`
  in tests, `MobileLibraryActions.importPlaylist` catches it and shows a
  message; `takeException` is now meaningful and passes.
- Both ride #126 as test-only commit `0b0922e` ("Make the notification and
  Import taps hit their mark"), pushed. Both warnings gone from the suite
  output; the MAKI underflow lines remain (item 1, benign).
- Item 1 decided (2026-12-17): leave the MAKI noise as-is — harmless,
  pre-existing, and from vendored skin content we don't edit. Closed.