# Network share media sources: design

## Intent

A Samba or WebDAV share can be added as a media source and shows up in the
Media Library like any other source. Adding it is guided: each step is tested
before the next one, and a failure says which step failed and why, so a wrong
host name or password is caught where it was typed.

Today Amped only plays `smb://` and `webdav://` addresses that are opened or
put in a playlist. They cannot be added as a source.

## Goals

- "Samba share" and "WebDAV" in "Add source", on desktop and phone.
- A step-by-step flow that tests the server, the sign-in, the folder and the
  contents.
- Tracks and videos on the share browsed and played from the Media Library.
- Editing and removing such a source.

## Not in this version

- Reading embedded tags or cover art while scanning (it would download each
  file). Names come from file and folder names.
- Downloading share items for offline use; the download actions are not
  offered for them.
- Casting from a share source. The Cast menu is disabled for its items and
  the video has no Cast button, except to end a cast that is on.
- SMB 3, or an SMB port other than 445: `smb_connect` supports neither.
- Watching the share for changes. It is read when opened and refreshed by the
  same settings as other sources.
- Changing how a typed or playlisted share address behaves.

## Approaches

1. **Shares as their own source types (picked).** Fits the remote source
   contract, reuses the existing protocol and credential code, works on
   phones.
2. **Local folders accept share addresses.** Folder watching and scanning
   work only on real disks, so much of it would be rewritten.
3. **Mount the share in the operating system.** Differs on each platform and
   does not exist on iOS.

## The flow

The flow is a full page in the add-source area, one step at a time, with Back
and Next. Next runs the step's test; it moves on only when the test passes.
While testing, the fields are disabled and a spinner shows what is being
tried. A failure stays on the step and shows the reason, with the system's own
message underneath. Changing a field clears the result of that step and of the
ones after it. Each test gives up after 15 seconds.

| Step | Samba fields | WebDAV fields | Test |
|---|---|---|---|
| Server | host | address (host and base path), HTTPS on by default, port | a TCP connection opens on 445, or the given port |
| Sign in | guest, or name, password, optional domain; version: Automatic (SMB 1 to 2.1) or SMB 1 only | guest, or name and password | the server accepts the login |
| Folder | browse shares, then folders; a path can also be typed | browse from the base path; a path can also be typed | the folder can be listed |
| Finish | source name (prefilled with the folder), folder kind | the same | at least one playable file of that kind is found |

- A Samba server that refuses to list its shares to a guest or a user still
  passes the sign-in step when the login itself was accepted; the folder step
  then asks for the path to be typed.
- WebDAV with a password and HTTPS off shows a warning that the password is
  sent unencrypted. It does not block.
- Finding no playable file warns and still allows adding, since the folder may
  be filled later. The search stops at the first match. When the time runs out,
  or a folder below cannot be listed and nothing was found, the step says it
  could not check, offers to try again and still allows adding.
- The folder step's button reads "Use this folder". The finish step's reads
  "Add" for a new source and "Save" for an edited one.
- Editing opens the same flow with the fields filled. An empty password keeps
  the saved one only while the scheme, host, port and HTTPS setting are those
  it was saved for; otherwise it has to be typed again, so it is never sent to
  another server or over a connection that lost its encryption.

## Parts

- **`ShareProbe`** (`amped_library`): the four tests, each returning success or
  a failure naming the step and the reason. It takes the socket connector and
  the `RemoteFileSystem` factories as parameters, so tests use fakes. The UI
  holds no protocol code.
- **`ShareSource`** (`amped_library`): a `RemoteLibrarySource` over a
  `RemoteFileSystem`. `check` lists the folder; `load` and `loadVideos` walk it
  (the same depth limit as `RemoteFiles`), adding tracks folder by folder; a
  folder below the root that cannot be read is skipped. Connecting and listing
  each folder may take 30 seconds; a server that stalls fails the read, which
  itself has no limit. `streamUrl` returns the
  share URL with the login in it. The item id is the path below the source's
  folder and ends in the file's extension.
- **SMB 1 listing** (`smb1_listing.dart`): Amped asks for the pages of a folder
  itself. `smb_connect`'s own loop never ends, and freezes the app, when the
  server refuses the folder or does not answer.
- **`RemoteSourceType.smb` and `.webdav`**, built by `createRemote`. The config
  keeps the share URL without credentials in `server`
  (`smb://nas/Media/Music`), the name (`DOMAIN;name`) in `user`, and "SMB 1
  only" as a query parameter of the URL. The password goes to the credential
  store; a guest has an empty one.
- **Playback** (`PlayerState` and the phone's equivalent): a source location
  that resolves to a share URL goes through `RemoteFiles`, which copies audio
  to a temporary file and streams video. A resolved URL with a password in it
  is never logged or saved to a playlist.
- **Sign-in at playback** (`LibrarySourceManager.signInToShare`, called by the
  player through `SourceLocation.shareSignIn`): see below.
- **UI** (`amped_remote_sources`): a `ShareSetupBloc` (step, field values, test
  state) and the setup page, separate from `SourceForm`. The type picker offers
  the two types. Strings go in the feature's catalog.

## Sign-in at playback

When an item the user plays is refused for want of a login (the password was
changed on the server, none is saved, or the server no longer lets guests in),
the sign-in dialog opens. It names the media source and the server, and starts
with the saved name and password.

- What is entered is checked and saved to that source only, as an edit of it,
  and the source is read again in the background. The logins kept by server for
  typed addresses are neither read nor changed.
- A login that is refused again is asked for again, with the server's reason.
  Any other failure ends the attempt: the item is skipped like any that cannot
  be opened.
- Signed in, the same item plays. After a Cancel playback stops and does not
  move on, since the next item may want the same login; playing again asks
  again. An item refused even after signing in is skipped, not asked about
  again.
- One question is open at a time, typed addresses' included
  (`RemoteLoginQueue`): the next waits for the answer. Requests for the same
  source share one question. A track chosen while the dialog is open wins, and
  a question for a track that is no longer to be played is not asked, or gives
  way to the next. That is not a Cancel, and does not stop what plays now.
- Over WebDAV without HTTPS the dialog warns that the password is sent
  unencrypted, for a typed address too.
- While a login is tried on the server, the player says it is buffering.
- Samba answers for a share closed to the account as if the file were missing,
  so a missing or forbidden file has the source's folder checked with the saved
  login first; only when that is refused is the user asked.
- Loading, refreshing, subtitles and casting never ask. A phone in the
  background has nobody to ask, and skips the item.

## Folder kind

A share source holds a `FolderKind`, as a local folder does (from
`feat/local-source-types`, which this branch is built on). It is chosen on the
finish step with the same dialog (`pickFolderKind`), saved in the source's
config, and changeable when editing, which reads the share again.

The kind decides which files are taken and where the source is listed: music
and mixed under remote sources (mixed videos under videos), movies and TV shows
under videos, audiobooks under audiobooks, podcasts under podcasts. Books,
episodes and movies are named with `folderTags`; music and mixed take the
artist and album from the two folders above a file. A phone or tablet offers
mixed and the audio kinds.

## Errors

| Step | Said to the user |
|---|---|
| Server | host not found; nothing answering on the port; timed out; certificate not accepted |
| Sign in | name or password refused; guests not allowed; no common SMB version (the server may require SMB 3) |
| Folder | no such folder; not allowed to read it (also a Samba share closed to the account, which answers as if missing) |
| Finish | nothing playable found (a warning) |

A Samba server that names no shares, or refuses to, does not fail the sign-in:
the share's name is typed instead. A lost connection or a refused login while
the shares are listed does fail it.

## Tests

- `ShareProbe`: each step's success and each failure in the table, with fakes.
- `ShareSource`: walking, filtering by kind, names, item ids, `streamUrl`.
- `LibrarySourceManager`: add, restore, edit, remove.
- `ShareSetupBloc`: moving between steps, clearing results after an edit.
- The setup page: a widget test through all four steps, for each protocol.
- Playback of a source location that resolves to a share URL.
- Sign-in at playback: what is asked and saved, asking again, Cancel, one
  question for several requests, and a track chosen meanwhile.
- A manual run of the macOS build, under a temporary bundle ID with
  `amped.migratedBundleId` set before first launch, against a real share.

## Docs

README ("Network shares"), GLOSSARY.md, the changelog, and docs/features.md or
docs/architecture.md where they list the source types.

## Left to the builder

Widget layout within the flow, the wording of strings, and batch sizes.
