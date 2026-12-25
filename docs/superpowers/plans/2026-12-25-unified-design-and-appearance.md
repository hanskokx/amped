# One design and an Appearance setting: implementation plan

> Executed natively (superpowers:executing-plans).

**Goal:** One design library used by the studios and Preferences, themed light,
dark or system with a chosen tint.

**Spec:** ../specs/2026-12-25-unified-design-and-appearance-design.md

## Global constraints

- American English; no literal user-facing strings; changelog entries start
  with platforms.
- Dark + violet equals today's `AmpedColors` values exactly.
- Settings keys: `amped.themeMode` (`system`, `light`, `dark`),
  `amped.themeTint` (a swatch name or `skin`).
- The web studio must still build.

## Review focus

- A saved Light or Dark survives startup (ArcaneApp starts by following the system).
- System brightness changes while running reach every window.
- A skin with a gray or near-black accent under Match skin gives violet.
- A light tint such as amber stays readable in light mode.
- Unknown saved values fall back to system and violet.

## Tasks

1. **Palette and theme** (`amped_theme`): `AmpedPalette extends
   ThemeExtension<AmpedPalette>` with every `AmpedColors` name as a field;
   `AmpedPalette.of(context)` (dark violet when absent);
   `AmpedPalette.tinted(Brightness, Color tint)`;
   `ampedThemeData({Brightness brightness, Color tint})`; `AmpedText` styles
   inherit their color. Tests: dark violet equals `AmpedColors`; text contrast
   4.5 and accent contrast 3 for every swatch in both brightnesses.
2. **Appearance** (`amped_theme`): `enum AmpedTint`; `AppearanceService`
   (`mode`, `tint`, `setMode`, `setTint`, `setSkinAccent(Color?)`, feeds
   `Arcane.theme`); `ArcaneThemed` builder widget for a `MaterialApp`'s
   `theme`, `darkTheme`, `themeMode`. Tests: persistence, unknown values, gray
   skin accent, saved mode after `ArcaneApp` starts.
3. **Merge the libraries**: `git mv` `amped_studio_ui` into
   `amped_shared_ui/lib/src/design/` with `design.dart` (web-safe barrel); move
   the Preferences look widgets (`preferences_widgets`, page header, studio
   button, column and list) alongside; update imports, pubspecs,
   `check_dependencies.dart`, tests.
4. **Follow the palette**: replace `AmpedColors.x` with the context palette in
   shared_ui, code editor and both studios; `StudioTheme` only adds the dockable
   toolbar theme (and dark violet when the app has no palette).
5. **General page**: `PreferenceSwatches` item and both renderers; new feature
   `amped_general_preferences` (`generalPageSpec`, `generalPreferences`), first
   in the tree on desktop and phone.
6. **Wire the app**: dialog windows (not skinned ones) and the phone app take
   the Arcane themes; the shells report the skin accent; phone library view
   keeps a skin-based base.
7. **Docs and checks**: architecture, features, GLOSSARY, CHANGELOG; full check
   loop; web studio build; run the macOS app and look.
