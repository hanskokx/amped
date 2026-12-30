# amped_logging

Amped's logging: Arcane's logger with a console that masks tokens and secrets.

## Use

This package is part of the Amped app repository, in `packages/core/amped_logging`, and the
app depends on it by path:

```yaml
dependencies:
  amped_logging:
    path: packages/core/amped_logging
```

It depends on other Amped packages:

- [amped_core](../amped_core)

## What it provides

Amped logs with `Arcane.log` from
[arcane_framework](https://pub.dev/packages/arcane_framework). This package
only decides where the messages go:

```dart
import "package:amped_logging/amped_logging.dart";

await AppLogging.init();

Arcane.log(
  "Signed in",
  metadata: {"server": "https://music.example.com"},
  level: Level.info,
  module: "Example",
);
```

- `ConsoleInterface` prints to the console.
- `MemoryInterface` keeps the latest events for a bug report.
- `FileLog` writes events to a capped log file that outlives a crash;
  `AppLogging.openFile` registers it. `AppLogging.report` builds a bug report
  from it and from memory.
- `RedactingInterceptor` masks tokens, passwords and secret URLs in every event
  before any interface sees it. `Redaction.redact` and `Redaction.redactError`,
  which do the masking, are exported for anything else that shows a URL or an
  error.
- `AppLogging.init` registers the console and memory, and routes `debugPrint`,
  framework errors and unhandled errors through `Arcane.log`. What
  `debugPrint` is given goes in the metadata, under `text`.

Messages are fixed text; the values they are about go in `metadata`, so logs
can be searched and secrets masked.

```sh
flutter test
```

## License

This package is covered by the license of the Amped repository it is part of.
