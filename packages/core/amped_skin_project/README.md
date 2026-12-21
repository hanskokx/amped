# amped_skin_project

What the skin studio edits: a skin as a folder of files, classic or modern.
Pure Dart; only `amped_skin_project_io.dart` needs `dart:io`, so the rest runs
on the web.

- `SkinFiles`: the files in memory, matched without regard to case, with change
  notifications.
- `SkinProject`: a kind (`classic` or `modern`), a name and the files. Opened
  from a `.wsz` or `.wal` archive (`SkinProject.openArchive`, which returns a
  `SkinOpen` and never throws) or from a folder (`readSkinFolder`); packed with
  `exportArchive`, which gives the same bytes for the same project.
- `validate()`: `SkinIssue`s with a code, a file and a line, for the studio to
  word. A modern skin needs its `skin.xml`, and every file its XML names has to
  exist; a script source with no compiled file is a warning. A classic skin's
  bitmaps are checked by name.

Converting between kinds is not here yet; see
[docs/skin-studio.md](../../../docs/skin-studio.md).

## Tests

```sh
dart test
```
