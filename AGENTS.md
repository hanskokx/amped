# AGENTS.md

Amped is a Flutter music player for desktop and phone, built as a pub
workspace: the app in `lib/`, most of the code in packages under
`packages/`, one folder per layer (`core/`, `feature/`).
Features here are packages, not `lib/features/` folders.

## The rulebook and the map

[docs/architecture.md](docs/architecture.md) holds the layer rules and the
package map. A change that needs a rule to bend changes the rule in the same
pull request. Before touching an area, read its document:

- adding or changing a feature, its preferences or its menus:
  [docs/features.md](docs/features.md)
- the shells, windows, navigation or dialogs:
  [docs/app-layer.md](docs/app-layer.md)
- an API, an error or a log line:
  [docs/errors-and-logging.md](docs/errors-and-logging.md)
- stored settings: [docs/storage.md](docs/storage.md)
- app stores, store builds and the updater's limits:
  [docs/stores.md](docs/stores.md)
- tests and the checks: [docs/testing.md](docs/testing.md)
- a word the code uses: [GLOSSARY.md](GLOSSARY.md)

## Commands

```shell
flutter pub get
dart run build_runner build --workspace  # after checkout, and after every @MappableClass change
dart run tool/ci/check_dependencies.dart    # the layer rules
dart run tool/ci/check_localizations.dart   # every key used, no hardcoded string
dart tool/ci/check_widget_methods.dart      # no method returns a widget
dart run tool/ci/check_platform_widgets.dart  # controls come from amped_platform_ui
dart run tool/ci/check_code_rules.dart      # the code rules, in converted code
dart tool/ci/check_changelog.dart           # CHANGELOG.md follows its rules
dart format lib test tool && dart fix --apply   # before every commit
flutter analyze                          # the app; must be clean before every commit
for p in packages/*/*/; do (cd "$p" && flutter analyze) || echo "FAILED $p"; done
flutter test                             # the app's tests only
dart run tool/ci/coverage.dart --check   # the app's and every package's, as CI runs them
```

CI analyzes and tests each package on its own, so a clean `flutter analyze` and
a passing `flutter test` at the root don't cover `packages/`: neither does the
pre-commit hook. A change that touches a package runs the loop above, or
`flutter analyze` and `flutter test` inside each package it touched, and then
`dart fix --apply` there.

Run `dart format`, `dart fix --apply` and `flutter analyze` yourself before
committing; do not wait for the hooks to fail. The `.githooks` pre-commit hook
(on with `git config core.hooksPath .githooks`) formats and fixes staged Dart
files and blocks a commit that does not analyze clean — a backstop, not the
workflow.

## Rules the tools enforce

- `*.mapper.dart` files are generated and not committed. Run build_runner;
  edit the event or state, never the generated file.
- A feature never depends on another feature, and a new package fails the
  check until it is given a layer in `tool/ci/check_dependencies.dart`.
- The known-violations list in that tool only shrinks.
- A design library's control outside amped_platform_ui fails
  `tool/ci/check_platform_widgets.dart`. One the package lacks
  is added to it. `tool/ci/platform_widgets_baseline.txt` only shrinks.
- Code listed in `converted` in `tool/ci/check_code_rules.dart` keeps the code
  rules: file length, constant log messages, no logging in `build`, nothing at
  the top level of a file, dartdoc, no lookups outside a composition root, no
  thrown exceptions, stray catches or discarded `Result`s, and a `logName` on
  every control. That list only grows.
- The localization gate (`tool/ci/check_localizations.dart`) fails on a catalog
  key nothing reads and on a user-facing string that is a literal; its
  `allowedStrings` and `unlocalizedPackages` lists only shrink.
- Every changelog entry starts with the platforms it affects, and the
  Unreleased entries sit in their platform's group; `tool/ci/check_changelog.dart`
  fails otherwise (see the Changelog section of CONTRIBUTING.md).
- Test coverage never drops below `tool/ci/coverage_threshold.txt`, which does
  not rise as coverage grows; new code is written test-first, so its tests keep
  coverage above the floor.
- Every package uses `arcane_analysis`: a dev dependency plus an
  `analysis_options.yaml` that includes
  `package:arcane_analysis/analysis_options.yaml`. A new package adopts it in
  the same pull request, and its analysis issues get resolved, not ignored.

## Conventions

- `dart format` is the source of truth for whitespace; write American English
  in the app, the docs and the comments.
- Comments and docs say what the code does now, not what it used to do.

## Keep the docs alive

- When a change alters behaviour, structure or vocabulary, update the document
  that owns it in the same pull request: the rulebook, the area document, or
  GLOSSARY.md.
- A new term gets one definition in GLOSSARY.md; a stale line gets deleted,
  not kept beside the truth.
- Docs describe the code as it is. When a doc disagrees with the code, fix the
  one that is wrong and say which in the pull request.