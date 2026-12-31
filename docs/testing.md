# Testing

## Where tests live

A test lives in the package whose code it exercises, so that package's own
`flutter test` covers it. The application's `test/` keeps what needs the app:
the shells and their pieces, the menus, windows and dialogs, the bundled
platform files. The test folder mirrors `lib/src`: `test/api/`, `test/bloc/`,
`test/screens/`; `test/ci/` mirrors `tool/ci/`, holding the checks' own tests.

The cursor previewer's Objective-C parser tests are the exception to the
first rule: they live with the code they test, in `macos/CursorPreviewTests/`,
and `tool/dev/test_cursor_preview.sh` builds and runs them. CI's
`cursor_preview` job runs them whenever Mac code changes.

No iOS tests run in CI; the `ios` job checks that the app builds. On a pull
request it runs only for changes to the Xcode project, a pubspec, `.metadata`,
native code or a build hook (the `ios` filter in `ci.yml`). `ios.yml` builds
`main` weekly, and by hand on any branch, for what those paths cannot show.

The `macos_app` job builds the macOS app as the Release workflow does, signed
ad hoc by `tool/release/sign_macos_ad_hoc.sh`, for the same kinds of change
(the `macos_app` filter in `ci.yml`). The release runner's Xcode can reject
Swift that a newer Xcode builds.

GitHub's macOS runners are sometimes all busy, and a job that waits too long
for one is cancelled unrun. `rerun-unstarted.yml` reruns such jobs of the
`Tests` and `Release` workflows, twice at most.

The `android` job reads what Gradle downloads from a cache and saves nothing
to it. `gradle-cache.yml` saves it, on `main`: when `android/` or a pubspec
changes, and weekly if GitHub has dropped it.

## What a test does

Tests describe the requirements of a package's public entry point and use the
real classes inside it. Only what lies outside the package is replaced: other
packages, the network, the platform.

- Core packages: unit tests of their public classes.
- Features: widget tests that run the real screens with the real Bloc and API.
  HTTP responses are fed in as JSON strings, so parsing is tested too.
- Clients are tested against a loopback `HttpServer` that the test owns.
- Fakes are written by hand. There is no mocking library.
- A fix to a bug comes with a test that fails without the fix.

## Taps that miss fail

The application's `test/` and every package with `flutter_test` carry a
`flutter_test_config.dart` that sets
`WidgetController.hitTestWarningShouldBeFatal`. A tap whose point does not
reach the widget its finder names fails the test instead of only warning, so
a widget hidden behind another, scrolled out of sight, or covered by an
overlay cannot pass silently.

When a tap misses, give it a target that owns the hit: the InkWell behind a
folding heading rather than the heading's text, a dropdown item's label
rather than the middle of the item. Or scroll the target into view with
`ensureVisible`, a pump, then the tap. A tap that means to tap through a
widget passes `warnIfMissed: false`; the few that do are deliberate.

## Generated code

Generated code (`*.mapper.dart`) is never committed; `.gitignore` lists it.
`dart run build_runner build --workspace` makes it for every package in the
pub workspace, after a checkout and after changing an event or state. CI and
the release workflow run it before anything is analyzed, tested or built. The
same step fetches the fallback fonts (about 5 MB, once) that
`packages/core/amped_fallback_fonts/lib/fonts.json` pins, so it needs a connection
the first time. A font GitHub refuses is taken from jsDelivr's copy of the same
commit and checked against the same pin. The native build hooks fetch miniaudio.h (pcm_decoder) and
stb_image.h (skin_preview) from their pins on the first build, so a build needs
a connection the first time too.

## Coverage

Pull requests must keep total test coverage at or above the floor in
`tool/ci/coverage_threshold.txt`; CI runs `dart run tool/ci/coverage.dart --check`.
Run `dart run tool/ci/coverage.dart --report 30` to see the files with the most
uncovered lines. The floor stays where it is; it does not rise when coverage
does. New code is written test-first, so its tests arrive with it and keep
coverage above the floor. The goal is 90%.

## The code rules check

`dart run tool/ci/check_code_rules.dart` checks the folders and files listed in
its `converted` set, which only grows, against the
[code rules](architecture.md#code-rules):

| Rule | Fails on |
| --- | --- |
| `file-length` | a file over 500 lines |
| `constant-message` | a log message that is not a constant, a log function passed on as a value, or `debugPrint`; `developer.log` and the label of `debugPrintStack` count as logs |
| `log-in-build` | a log in `build` or `paint`, builders inside them included; a callback given to an `on...` argument may log |
| `top-level` | a variable or function outside a class, other than `main` |
| `missing-doc` | a type, private ones included, or a public member with no `///` comment, of a public type or of a private one that a public type inherits from |
| `side-effect` | a platform folder, the injector, a singleton (`I`, `shared`, `instance`), `Platform` or `defaultTargetPlatform`, the app's version (`PackageInfo`), the device, `SharedPreferences`, the clock or an unseeded random source, looked up outside a composition root or `main` |
| `throw` | throwing anything but an `Error`, or giving an exception to `Future.error` or `completeError` |
| `catch` | a `catch`, `catchError`, `then(onError:)` or `handleError` that no `Result` comes of: the innermost function does not return one, nor does the handled future or stream hold one |
| `discarded-result` | a `Result` that nothing takes, `unawaited`, callbacks that return `void`, `final _ =` and a `then` whose callback does not read it included |
| `log-name` | a control with a handler and no `logName`, a menu shown without one, a name that is not a constant (or a `logName` passed on), or a bare `RadioGroup` in place of `PlatformRadioGroup` |
| `unused-declaration` | a declaration or member, private ones included, that nothing which runs refers to |
| `unused-file` | a file that nothing imports, exports or has as a part |
| `unused-dependency` | a dependency that nothing in the package imports, or a dev dependency that its tests don't either |

`// code-rules: allowed (<reason>)` on the line above lets one through. For a
file's length, or a file nothing imports, it is the file's first line. The
reason is required. A converted package's `bin/` and `hook/` are checked with
its `lib/`.

The composition roots are the files in the check's `compositionRoots`.
`amped_platform_ui` and `window_dock` may ask which platform it is, and
`log-name` does not apply inside `amped_platform_ui`.

For the `unused-` rules a use can be anywhere in the packages, the app, `tool/`
or `website/`, but not in a test:

- What only unused code uses is unused too, so a widget and its state that only
  name each other are both found. Code that is not converted always counts.
- An override is judged with what it overrides, and found there. One of
  Flutter's or another outside package's is used when its class is.
- A field that is only given its first value (`this.name`) is unused.
- `main`, `@pragma("vm:entry-point")` members, builders named in a
  `build.yaml`, `toJson`, the fields of FFI structs and what is marked
  `@visibleForTesting` are never found. Generated code is not found either, but
  it does not keep alive the class it is made for.
- A font or a native library that nothing imports, such as `cupertino_icons`,
  needs `# code-rules: allowed (<reason>)` above it in the pubspec. So does a
  federated plugin's implementation for one platform, which Flutter registers
  by itself, and a package that is only run, with `dart run <package>`. The
  app's pubspec is checked once all of `lib` is converted.
- A file of the workspace whose import, export or part is missing stops the
  check, as what it uses would look unused. Run build_runner first. The
  website's packages are exempt, as their dependencies are not fetched.

These rules read the whole workspace, which adds about half a minute as soon as
anything is converted.

The check has limits, which review covers:

- It does not see a `.value` read without a look at the `Result` first, a
  `Result` kept in a variable that nothing reads, or a function that can fail
  and does not say so.
- An error handler given to a stream's `listen(onError:)` is let through, as it
  is often the only way to be told of a stream's errors.
- A member called on a `dynamic` value, or in the website on a value whose
  package is not fetched, counts as a use of every member of that name.
- An enum value that is only reached by its number, as from native code, is
  found, and needs the allowance.
- Commented-out code, and a parameter that nothing reads, are not found.
- A log in a local function declared in `build` is found even when the function
  only runs on an event, as with `onTap: save`. Make it a method, or write the
  closure in the `on...` argument.

## Verify everything

Run everything the way CI does, from the repository root:

```bash
dart run build_runner build --workspace
dart run tool/ci/check_dependencies.dart
dart run tool/ci/check_localizations.dart
dart tool/ci/check_widget_methods.dart
dart run tool/ci/check_platform_widgets.dart
dart run tool/ci/check_code_rules.dart
dart tool/ci/check_changelog.dart
flutter analyze
flutter test
```

Then, in each `packages/<layer>/<name>/` that has a `test/` folder,
`flutter pub get && flutter analyze && flutter test`. Every package and the
application use the `arcane_analysis` lints.
