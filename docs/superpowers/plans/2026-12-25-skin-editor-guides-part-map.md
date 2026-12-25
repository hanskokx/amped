# Rulers, guides and part map Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Rulers, snapping guides and a named part map in the skin studio's drawing editor.

**Architecture:** Data in `amped_skin_project` (`classicSpots`, `SkinMarks` in the project file), the controller keeps marks as it keeps layers, and the drawing editor paints and edits them.

**Tech Stack:** Flutter, `CustomPaint`; no new dependencies.

**Spec:** docs/superpowers/specs/2026-12-25-skin-editor-guides-part-map-design.md

## Global Constraints

- Every user-facing string is a catalog key; American English.
- Exported `.wsz` / `.wal` files do not change.
- Old `.ampskin` files still open (`marks` is optional, format version stays 1).

## Review Focus

- A `.cur` named like a sheet (`titlebar.cur`): no classic boxes on it.
- A bitmap smaller than a part: the part is left out, nothing throws.
- A rename, copy, delete or revert of a file: its guides follow as its layers do.
- A click (no drag) near a guide with the snap key: no inverted or two-pixel box.
- A guide dropped back on a ruler: removed, not clamped to the picture's edge.

---

### Task 1: Part map

**Files:** `packages/core/amped_skin_project/lib/src/classic_part_map.dart` (new, exported); `packages/feature/amped_skin_studio/lib/src/graphics/part_map.dart` (new), `bitmap_editor.dart`, `bitmap_painter.dart`, `lib/l10n/skin_studio_en.arb`; tests `test/part_map_test.dart` in both packages.

**Produces:** `List<ClassicSprite> classicSpots(String sheet)`; `class MapPart { ClassicSprite area; String name; bool spot; }`.

- [ ] Failing tests: `classicSpots("main")` holds `main.time` at (36,26,63,13), `main.title` at (111,27,154,6), `main.Play` at (39,88,23,18); every `windowParts` position of main and eq lies in a spot or title bar; other sheets are empty.
- [ ] Implement, replace "Sprite outlines" with "Part map", run tests, commit.

### Task 2: Rulers, guides, snapping

**Files:** `graphics/guides.dart`, `graphics/rulers.dart` (new), `bitmap_editor.dart`, `bitmap_painter.dart`, `cursor_editor.dart`; `skin_studio_file.dart`; test `test/guides_test.dart`.

**Produces:** `class SkinMarks { List<int> columns; List<int> rows; bool map; }`; `BitmapEditor.marks`, `BitmapEditor.onMarks`; `int? guideNear(double at, List<int> guides, double reach)`; `(int, int) guideSpan(double from, double to, List<int> guides, double reach)`.

- [ ] Failing tests: drag from the top ruler adds a row; drag it back removes it; move tool moves it; with Ctrl a rectangle's ends land on the guide's edges; without it they do not; `guideSpan` of a click is one pixel.
- [ ] Implement, run tests, commit.

### Task 3: Kept per file

**Files:** `skin_studio_file.dart`, `skin_studio_controller.dart`, `skin_studio_view.dart`; docs `skin-studio.md`, `GLOSSARY.md`, `CHANGELOG.md`; tests.

**Produces:** `SkinStudioFile.marks: Map<String, SkinMarks>`; `SkinMarks marksOf(String path)`, `void setMarks(String path, SkinMarks marks)`.

- [ ] Failing tests: encode/decode round trip; `setMarks` marks the file unsaved and setting it back clears that; marks follow rename, delete, revert.
- [ ] Implement, docs, run all checks, commit.
