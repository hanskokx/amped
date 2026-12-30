# Errors and logging

## Results

Anything that can fail returns a `Result`. "Can fail" means it does input or
output, calls a platform channel or FFI, parses data from outside the app, or
would otherwise throw or return a stand-in (`null`, `false`, `[]`) for failure.
This is the target for code as it is converted (see
[Code rules](architecture.md#code-rules)).

- Sync: `Result<T, E>`. Async: `FutureResult<T, E>`. No value: `Result<void, E>`.
- `E` is `AppError`, or the API's own sealed type where callers need to tell
  failures apart.
- `null` still means "none" (the user cancelled, nothing found). It does not
  mean "failed".
- Exceptions end at the boundary that meets them. `Guard` (`amped_core`) is the
  way to do that. It takes a required `module` and `method`, logs what it
  catches, and has a companion for custom error types.
- `throw` is left for bugs (`ArgumentError`, `StateError`, asserts).
- A caller handles both cases (`fold` or `match`). It does not discard a
  `Result` or read `.value` unchecked.
- Exempt: getters and helpers that cannot fail, `build`, painters, and
  overrides of signatures owned by Flutter or a third party. Those handle the
  `Result` inside.

Converted media sources and tag writing return a `Result` whose error carries
the `SourceFailure` or `TagFailure`, so screens word problems as described
below.

`AppError` (`amped_core`) covers what every API can run into: a server that
could not be reached or timed out (`NetworkError`), refused the sign-in or the
token (`AuthError`), did not have what was asked for (`NotFoundError`), work
the caller stopped (`CancelledError`), and anything else
(`UnexpectedError`). An API that needs more declares its own sealed error
type.

`Guard.run` runs a body and returns its value or an `AppError`, classifying
sockets, TLS failures, HTTP errors and timeouts as `NetworkError`. `Guard.sync`
does the same for a body that returns at once, and `Guard.typed` takes a `map`
that turns every exception into the API's own error type. Errors (bugs) are not
caught.

Guard logs each exception it catches, with its stack trace, as a warning, or as
debug for a `CancelledError`. The message is constant; `module` and `method` say
who called, and the exception is in the metadata. A caller does not log the
failure again: what it knows that is needed to diagnose it goes to Guard as
`metadata`, under the keys that
[What a bug report leaves out](#what-a-bug-report-leaves-out) lists. A URL goes
through `Redaction.redact` first.

## Server messages

When a server says why it refused, the user sees that, unchanged.
`serverMessage` and `readServerMessage` (`amped_media_source`) read a message
from a JSON body or short plain text; when there is none, the client says what
it knows. A server's message is never wrapped in a localized sentence.

## What our own code has to say

What our own code has to say about a source is never English text in an
exception. In code not yet converted, a source type throws a `SourceException`
(every type's own exception extends it, as do `RemoteAuthException` and
`BrowserSignInException`): `SourceException(message)` for words that were
someone else's,
`SourceException.problem(SourceProblem.notAServer, subject: "Plex")` for what
the app found out. Its `failure` is a `SourceFailure`, which the library keeps
as a source's error and the form keeps in its state. A screen words it with
`failure.describe(localizations)` (`amped_shared_ui`), so every problem has
one wording, in the user's language, in `app_en.arb`. `message` is the English
for the log. A new problem is a new `SourceProblem` and a new pair of strings,
not a sentence in a client. The network-share file systems
(`RemoteFileException`) follow the same rule. Tags follow it with
`TagFailure`: `TagWriteException.problem(TagProblem.flacPictureTooLarge)`,
`FileTags.error` and `FilePictures.error` are `TagFailure`s, and
`failure.describe(localizations)` words them.

## Logging

All logging goes through `Arcane.log`. Log enough that someone reading the log
can say what the user did and what the app did about it. The rules here are the
target for code as it is converted (see
[Code rules](architecture.md#code-rules)).

**The message is a constant**, so one message can be followed over time whatever
data set it off. Everything that varies goes in `metadata`: names, counts, ids,
and errors. An error's text is never the message or part of it. `module` and
`method` say where. This holds for wrappers too: a helper that takes a message
and passes it on may only be given constants. It marks that parameter
`@mustBeConst` (`package:meta`, also in Flutter's `foundation.dart`), so that
`flutter analyze` reports a caller that gives it anything else.
`tool/ci/check_code_rules.dart` checks messages in converted code, and
`test/log_messages_test.dart` fails when a value is interpolated into a message
in `lib/`.

| Where | What | Level |
| --- | --- | --- |
| a control, menu item, shortcut or drop | what the user did, by stable name | `info` |
| a Bloc | the event received; state changes; errors | `info` / `debug` / `error` |
| a handler or service method | what it started, and which branch it took when that changes the outcome | `debug` |
| an API or platform boundary | the request, a summary of the answer | `debug` |
| a failure | what failed and why, once, where the `Result` is created | `warning` |
| a `Result` handled | only what the app does instead | `debug` |
| an unexpected error | with its stack trace | `error` |

- Nothing per frame, per tick or per drag update, and nothing in `build`. Log
  the start and the end.
- A file with nothing that acts or fails logs nothing.
- Secrets go through `Redaction.redact`. Tokens and secrets are masked by the
  redacting interceptor before any interface sees them. The resolved URL of a
  share source's item holds the password: it is never saved, and it and any
  error that may quote it are logged only through `Redaction.redact` and
  `Redaction.redactError`.

Shared places do much of the work:

- A `BlocObserver`, set by `AppLogging.init`, logs every event's **type**, state
  changes (only which flags and enums changed, and whether a nullable field
  became set or unset) and errors. It does not print event or state contents,
  which may hold passwords. Handlers log the values that matter. An event that
  arrives many times a second implements `ContinuousEvent` and is not logged.
- `amped_platform_ui` controls take a `logName` and log their own use. The name
  is a fixed identifier such as `playlist.save`, never the visible label. The
  value chosen goes with it only when it is a boolean, a number or an enum, so
  typed text is never logged. A slider logs once, when the drag ends. Radio
  buttons are named on their `PlatformRadioGroup`. The name is optional in the
  signature so packages can move one at a time; converted packages must pass it.
  `amped_platform_ui` depends on `amped_logging` for it.
- Skin windows and menus log where they dispatch actions, not per button.

### What a bug report leaves out

A bug report is posted in public. `ReportRedactor` (`amped_logging`) takes
paths, file names, addresses and credentials out of text by their shape. A name
on its own looks like any other word, so the metadata key has to say what it is.
These keys, their plurals and longer names that end in one (`sourcePath`) have
their value replaced whole:

| Keys | Why |
| --- | --- |
| `path`, `file`, `folder`, `directory`, `location` | where the user keeps things, and what they are called |
| `url`, `uri`, `link`, `host`, `address`, `server` | whose server it is, and how to reach it |
| `title`, `album`, `artist`, `podcast`, `episode`, `station`, `playlist` | what the user listens to |
| `disc`, `release` | identifiers that name an album to anyone who looks them up |
| `name`, `user`, `username`, `filename`, `hostname`, `device`, `source`, `preset` | names that the user, their files or their devices were given |
| `password`, `token`, `secret`, `cookie`, `authorization`, `api_key`, `session_id`, `auth`, `login` and their like, in any case | credentials, numbers included |
| `message` | text from elsewhere, such as the cast library's, which names devices |

- `skin` and `script` keep their value, without the folder it is in, as a
  skin's error cannot be fixed without it. Log a skin's or a script's name under those, never under `name`.
- A track's title is not logged at all, under any key.
- Numbers stay under every key but a credential's, `true` and `false` under all.
- The lines a `FormatException` quotes from its source are replaced. The log on
  disk keeps them, so code that parses a stored credential logs the exception's
  type, not its text.
- The values a `SqliteException` lists after its statement are replaced, up to
  the next stack frame.
- A name never goes in a log message or in the text of an exception, where
  nothing marks it. A `SourceFailure` keeps the name of a source as its
  `subject`, for the screen, and leaves it out of its English. So a screen shows
  `failure.describe(localizations)`, never the exception's text.
- What a skin's script passes on, such as an action's `param`, is not logged: it
  can hold the playing title.

### What a bug report holds

**Report a bug** puts a report on the clipboard and opens the issue form with
the environment and the last log lines that fit in its address. `LogReport`
(`amped_logging`) builds the report from the log entries:

- The environment, not redacted, then the log in a code block: the run before,
  when there is one, and this run. The run before is always labelled, "did not
  end cleanly (crashed or was killed)" or "ended, or stopped in the background".
  On a phone, a crash in the background is labelled as the second.
- One line for each entry, `time LEVEL [module][method] message key=value`,
  with the stack trace indented below it. An entry gets up to 4,000 characters.
- Entries in a row that say the same are one line with a count. One that keeps
  coming back between others is shown 20 times for a run, and the older ones are
  counted.
- At most 58,000 characters. GitHub takes 65,536 in an issue, and the user
  pastes the report into a form that is already filled in. When there is more,
  the last 100 lines of a run that crashed are kept first, then everything above
  debug, then debug lines, the newest first. A run before that ended cleanly
  gets at most 15,000 characters, and one that crashed leaves this run 10,000 if
  it can use them. The report says how many entries were left out.

Each entry goes through `ReportRedactor` on its own, its metadata before the
line is put together, and one redactor does the whole report, so that a file
keeps its number. The skin's link is in the issue form only, where the user sees
it before submitting. The log of a background refresh is not in the report; it
is only in the log folder.

### Where events go

`AppLogging.init` sends events to the console and keeps the latest in memory
for a bug report. A release build's console takes warnings and errors only,
which on Android is logcat. Framework errors and unhandled errors are events
like any other.

`AppLogging.openFile` also writes every event, debug ones included, to a log
file that outlives a crash, from those already in memory on. The app goes on
without it when it can't be opened. A folder holds the current run and the one
before, up to 2 MB each, for two writers: `app`, and `background` for the
refresh that a phone's system starts. Only one process at a time has
a writer's file open, so on Windows and Linux it is opened once the app knows it
is the first copy (`SingleInstance`). Of several engines in one process, the one
that opened the file last writes to it (`LogClaim`).

`AppLogging.markClean` notes that a run may end where it is: `QuitSequence`
calls it before the exit, and a phone's app when it goes out of sight, where the
system may end it. Any other code that ends the app calls it first. A quit whose
save throws an `Error` logs it and exits without the mark.
`markRunning` takes it back when the phone's app is resumed.

Some ordinary ends still read as "did not end cleanly":

- Windows or Linux ends the app at logoff or shutdown, or something sends it
  `SIGTERM`.
- Quitting on macOS takes over 3 seconds to save, and the runner ends the app
  without waiting any longer.
- A phone's system starts the app only for playback, and ends it before it was
  ever on screen.

The files are in `amped/logs` in the support folder on the desktop, in `logs` in
Application Support on iOS, and on Android in the app's folder on shared
storage, so a stuck app's log can still be copied off:

```shell
adb pull /sdcard/Android/data/com.ampedplayer.amped/files/logs
```

Every sink gets the events masked.
