# skin_preview

Pictures of skins, drawn by the native renderer the file manager previews use.

## Use

This package is part of the Amped app repository, in `packages/core/skin_preview`, and the
app depends on it by path:

```yaml
dependencies:
  skin_preview:
    path: packages/core/skin_preview
```

## What it provides

Renders a picture of a skin (classic, Audacious or Bamp, or a modern `.wal`),
without drawing it through Flutter: it is the same C renderer that makes the
previews in Quick Look, Explorer and freedesktop thumbnails. It is compiled by
a native-assets build hook (`hook/build.dart`), so a C compiler is needed.

```dart
import "package:skin_preview/skin_preview.dart";

// The skin extracted in a folder (null: the built-in base skin).
final picture = await renderSkinPicture(
  Directory("path/to/skin"),
  title: "Song title",
  size: 600,
  layout: SkinPictureLayout.stack, // or .main: the main window alone
);
// picture?.rgba: straight RGBA, 4 bytes a pixel, rows top-down; null when
// the skin cannot be drawn. The work is done in another isolate.
```

`skinCreator` reads who made a skin from its archive: a modern skin's
`<author>`, or the `By:` or `Author:` line of a classic skin's readme. The
file managers' details show it: on macOS through the Spotlight importer in
`macos/SkinImporter`, which the app carries in `Contents/Library/Spotlight`. On
Windows the same reader fills `System.Author` in Explorer's details pane, for
an install for all users (the property system reads only the machine's
registry, which `windows/installer/amped.iss` writes).

## The native source

This package is not a repository of its own: it lives in the Amped app's
`packages/` folder, because the renderer it compiles is the app's
`native/skin_preview`, which the Quick Look, Explorer and thumbnailer targets
build too. stb_image.h, which the renderer includes, is not committed: the
build hook fetches it as `native/skin_preview/stb_image.json` pins it.

## License

It is part of the app and follows its license.
