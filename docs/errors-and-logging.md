# Errors and logging

## Results

Every API call returns a `Result<T, E>` and never throws. Errors are values:
each API has a sealed error type, and exceptions from the network or the
platform are mapped to it at the API boundary. Nothing above the API catches
exceptions to learn what went wrong.

`AppError` (`amped_core`) covers what every API can run into: a server that
could not be reached or timed out (`NetworkError`), refused the sign-in or the
token (`AuthError`), did not have what was asked for (`NotFoundError`), work
the caller stopped (`CancelledError`), and anything else
(`UnexpectedError`). An API that needs more declares its own sealed error
type. `guard` runs a body and returns its value or an `AppError`; it is the
boundary where exceptions end, and it classifies sockets, TLS failures, HTTP
errors and timeouts as `NetworkError`. Errors (bugs) are not caught.

## Server messages

When a server says why it refused, the user sees that, unchanged.
`serverMessage` and `readServerMessage` (`amped_media_source`) read a message
from a JSON body or short plain text; when there is none, the client says what
it knows. A server's message is never wrapped in a localized sentence.

## What our own code has to say

What our own code has to say about a source is never English text in an
exception. A source type throws a `SourceException` (every type's own
exception extends it, as do `RemoteAuthException` and
`BrowserSignInException`): `SourceException(message)` for words that were
someone else's, `SourceException.problem(SourceProblem.notAServer, subject:
"Plex")` for what the app found out. Its `failure` is a `SourceFailure`, which
the library keeps as a source's error and the form keeps in its state. A
screen words it with `failure.describe(localizations)` (`amped_shared_ui`), so
every problem has one wording, in the user's language, in `app_en.arb`.
`message` is the English for the log. A new problem is a new `SourceProblem`
and a new pair of strings, not a sentence in a client. The network-share file
systems (`RemoteFileException`) follow the same rule. Tags follow it with
`TagFailure`: `TagWriteException.problem(TagProblem.flacPictureTooLarge)`,
`FileTags.error` and `FilePictures.error` are `TagFailure`s, and
`failure.describe(localizations)` words them.

## Logging

All logging goes through `Arcane.log`. Log what the user did, what the Bloc
started and what the API returned, at an honest severity. The message is a
constant: values go in `metadata:`, never into the string
(`test/log_messages_test.dart` fails otherwise). Tokens and secrets are masked
by the redacting interceptor before any interface sees them. The resolved URL
of a share source's item holds the password: it is never saved, and it and any
error that may quote it are logged only through `redact` and `redactError`.
### Where events go

`AppLogging.init` sends events to the console and keeps the latest in memory
for a bug report. A release build's console takes warnings and errors only,
which on Android is logcat. Framework errors and unhandled errors are events
like any other.

The phone and tablet app also writes events from info up to `logs/amped.log`,
with one older `amped.1.log` beside it, so a stuck app's log can still be
copied off. On Android that is its folder on shared storage:

```shell
adb pull /sdcard/Android/data/com.ampedplayer.amped/files/logs
```

On iOS it is in Application Support, inside the app's container. Every sink
gets the events masked.

On webOS, what the app prints is its only log.
