# amped_maki

MAKI, the scripting language of Wasabi modern skins: its class table and `makic`, a compiler from `.m` source to `.maki` binaries.

## Use

In another package of this repository:

```yaml
dependencies:
  amped_maki:
    path: ../amped_maki
```

## What it provides

Modern (`.wal`) skins carry their behavior as MAKI scripts. This pure Dart
package holds what is needed to work with them:

- The table of the language's classes, members and events
  (`maki_classes.g.dart`, `runtime_members.g.dart`), which
  [amped_wasabi](../amped_wasabi)'s virtual machine runs scripts against.
- `compileMaki`: a compiler from `.m` source to `.maki` binaries. The skin
  headers it compiles against are embedded, so it needs no files at run time.
- `makic`, the command line front end:

```sh
dart run amped_maki:makic [-I includedir]... [-o out.maki] script.m
```

## Headers

`headers/lib/*.mi` declare the script API for `makic`: class IDs, member
signatures and constants. See [`headers/README.md`](headers/README.md) for
what they leave out.

After changing anything in `headers/`, regenerate the embedded copy and the
class table:

```sh
dart run tool/embed_headers.dart
dart run tool/gen_maki_classes.dart headers/lib
dart run tool/gen_runtime_members.dart ../amped_wasabi/lib/src
```

## Tests

```sh
dart test
```

## License

No license has been chosen for this package yet, so all rights are reserved
for now.
