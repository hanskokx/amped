# Contributing to Amped

## Contributor terms

These terms apply to anything you submit to be included in Amped, such as code,
documentation, translations and artwork, whether in a pull request, an issue or
another way (a "contribution"). By submitting a contribution, you agree to them.
"The maintainer" is Hans Kokx, and anyone Hans Kokx transfers the rights in
Amped to.

1. **License.** You license your contribution under the
   [PolyForm Noncommercial License 1.0.0](LICENSE).
2. **Rights for the maintainer.** You also grant the maintainer a perpetual,
   worldwide, non-exclusive, royalty-free, irrevocable license to use, copy,
   change, publicly display and perform, distribute and sublicense your
   contribution and works based on it, for any purpose, including commercial
   ones, and under any terms. This lets the maintainer, for example, sell Amped,
   publish it in app stores or change its license. The same applies to your
   patent claims that your contribution, alone or combined with Amped, would
   otherwise infringe: you license them to the maintainer, with the right to
   sublicense, to make, have made, use, sell, offer to sell, import and
   otherwise transfer your contribution and Amped with it.
3. **Staying under PolyForm.** If the maintainer includes your contribution in
   Amped's public repository, the version submitted and included there stays
   available under the PolyForm Noncommercial License 1.0.0, even if the
   maintainer also offers it under other terms.
4. **Your copyright.** You keep the copyright in your contribution.
5. **Your right to submit it.** You confirm that you wrote the contribution and
   have the right to agree to these terms. If your employer or anyone else has
   rights in it, you have their permission.
6. **Other people's work.** Don't submit work that isn't yours as if it were. If
   a contribution includes third-party material, say so when you submit it, and
   name its source and license. These terms don't change that material's
   license, and the maintainer may decline it.
7. **No warranty.** You provide your contribution as is, without any warranty,
   except for what you confirm above. You don't have to support it.

## Working on the code

How the code is laid out, and the rules it follows, are in
[docs/architecture.md](docs/architecture.md). In short: most of Amped is
packages in [`packages/`](packages), sorted into layer folders (`core/`,
`feature/`), a feature is a package with one entry point, and a package
depends only on packages of the layer below it. Run these
from the repository root; CI runs the same.

```shell
flutter pub get
dart run build_runner build --workspace  # the generated code; see below
dart run tool/ci/check_dependencies.dart  # the layer rules
dart tool/ci/check_widget_methods.dart  # no method returns a widget; under a second
dart run tool/ci/check_platform_widgets.dart  # controls come from amped_platform_ui
dart run tool/ci/check_code_rules.dart  # the code rules, in converted code
dart tool/ci/check_changelog.dart  # CHANGELOG.md follows its rules
dart format lib test tool && dart fix --apply  # before every commit
flutter analyze  # clean before every commit
flutter test
```

A widget comes from a widget class, never from a method: a `Widget _header()`
helper rebuilds with its caller every time, where a class is skipped when its
inputs haven't changed. `check_widget_methods.dart` fails on any method, getter
or function that returns one (`build` and `@override`s aside). Turn the hooks
in `.githooks` on with `git config core.hooksPath .githooks`: the pre-commit
hook then formats and fixes the staged Dart files, runs this check and blocks a
commit that does not analyze clean. Run the checks yourself before committing
anyway; the hook is a backstop.
The `commit-msg` and `pre-push` hooks there hand over to the ones in your global
hooks directory, when you have any, so turning this on doesn't switch those off.

`tool/` is sorted by who runs it: `ci/` on every pull request, `release/` from
the release and website workflows, and `dev/` by hand — `android_icons.py`
(the Android icons, from the macOS artwork), `test_cursor_preview.sh` (the
cursor previewer's parser tests; CI runs them when Mac code changes) and
`update_emoji_font.dart` (the emoji font pin, monthly too).

Each package has its own analysis and tests too:

```shell
for package in packages/*/*/; do
  (cd "$package" && flutter analyze && \
    { [ -d test ] && flutter test || true; })
done
```

- A test goes in the package whose code it tests. The app's `test/` is for what
  needs the app: its player, shells, menus, windows and dialogs, and its bundled
  assets and platform files.
- The `*.mapper.dart` files next to the Bloc events and states are generated and
  not committed. Run `dart run build_runner build --workspace` after a checkout and after
  changing an event, a state or another `@MappableClass`. The same step fetches the
  fallback fonts (about 5 MB, once) that `packages/core/amped_fallback_fonts/lib/fonts.json`
  pins, so it needs a connection the first time. A font GitHub refuses is taken from
  jsDelivr's copy of the same commit and checked against the same pin. `dart run tool/dev/update_emoji_font.dart`
  moves the emoji pin to the latest upstream; a monthly workflow does that too.
- The native sources Amped has not changed are fetched the same way and not
  committed: the build hooks pull miniaudio.h (`packages/core/pcm_decoder`) and
  stb_image.h (`native/skin_preview`) through `amped_native_fetch`, as their
  `miniaudio.json` and `stb_image.json` pins say, so the first build needs a
  connection too.
- Format with `dart format`, and use American English in the app, the docs and
  comments.

## Changelog

Every entry in [CHANGELOG.md](CHANGELOG.md) starts with the platforms it
affects, such as `- [mobile] ...` or `- [macos] [linux] ...`. This applies to
every new or edited entry. The table at the top of the changelog lists the tags
and is the one place they are defined.

- Tag what the change affects, going by the code, not only the entry's wording.
  Code shared between the phone and desktop apps usually means `[all]`.
- Use the one tag that covers exactly those platforms. When none does, list
  each one.
- When one change differs enough between platforms to need separate
  explanations, write separate entries, each with its own tags.

Place a new entry:

1. Under `## Unreleased`. A release renames the section to a version
   heading, so right after one it is gone: add it back below the header and
   above the first released version.
2. In the group of its first tag, under that `### [tag]` heading. A platform
   without a group yet gets one; the groups sit in alphabetical order.
3. At the end of the group. The newest entry sits at the bottom, so the new
   entry goes below the ones already there.

A change that is built but that nobody can use yet, such as one behind a flag,
has its entry under `## Future`, above Unreleased, so release notes only list
what people can use. The entry moves to Unreleased, into the group of its first
tag, in the pull request that makes it usable. Entries under Future carry
platform tags like any other.

Two things depend on the tags:

- [tool/ci/check_changelog.dart](tool/ci/check_changelog.dart), which CI runs
  on every pull request, fails on a missing, unknown or repeated tag, on tags
  that a single one could replace, and on an Unreleased entry that is not in its
  platform's group or on an empty group. It also fails on a repeated heading, on
  a group out of alphabetical order and on a section out of place: Future,
  Unreleased, then the versions, newest first. It can't tell whether a tag is
  the right one.
- [tool/release/play_notes.py](tool/release/play_notes.py) writes Google Play's release notes
  from the entries tagged `[android]`, `[mobile]` or `[all]`, and removes the
  tags. The first sentence of each should make sense on its own to an Android
  user. A version with no such entry needs notes written by hand in
  `distribution/whatsnew/<version>/`, or it can't be published to Google Play.
  The notes cover every version since the one Google Play already has on the
  track being published to, so a version that never went to Google Play is
  rolled into the next one that does.

To add or change a tag, update the changelog's table, the check and, if it
affects Android, `play_notes.py` together.

## Test coverage

Pull requests must keep total test coverage at or above the floor in
`tool/ci/coverage_threshold.txt`; CI runs `dart run tool/ci/coverage.dart --check`.
Run `dart run tool/ci/coverage.dart --report 30` to see the files with the most
uncovered lines. The floor stays where it is; it does not rise when coverage
does. New code is written test-first, so its tests arrive with it and keep
coverage above the floor. The goal is 90%.
