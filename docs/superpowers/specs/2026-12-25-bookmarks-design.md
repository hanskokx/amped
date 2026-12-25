# Bookmarks

## Intent

A quick way to get back to something later, whatever it is and wherever it
comes from, and for long audio and video, back to a given spot in it. The
"Bookmark item" entry in the Media Library's menu and "Bookmark item(s)" in the
playlist's menu exist today and do nothing.

## Goals

- Bookmark any item: local songs and videos, server tracks, episodes and
  books, podcast feed episodes, share sources, discs, URLs and radio stations.
- Bookmark a position in what is playing.
- One list of bookmarks, on desktop and phone.

## Not in this version

- Changing a bookmark's address.
- Folders inside folders, or folders and notes on a server.

Radio favorites, ratings, saved playlists and resume stay as they are.

## Order of work

Three pull requests, each usable on its own:

1. Bookmarks, with folders and notes.
2. Export and import.
3. Sync with Audiobookshelf and Subsonic.

## A bookmark

A location (file path, URL or `amped-source://` address), a title, an artist and duration when known, an optional position,
an optional note, an optional folder, and when it was added.

A bookmark keeps no login in a URL: the user name and password are removed, so
a share signs in with its saved login or asks, and a plain `http` stream behind
basic authentication does not play again. A token in a query string is part of
the address and stays.

- Without a position it is an **item bookmark**: one per location.
- With a position it is a **position bookmark**: any number per location, one
  per second of it. Adding one that exists changes nothing.

## Approaches

1. **A table in the library's database** (picked), beside ratings and play
   counts, never trimmed. A `BookmarkStore` interface on the tag cache and a
   `Bookmarks` service in `amped_library`, shaped like `SavedPlaylists`.
2. A JSON list in the settings store, as radio favorites are kept. Less code,
   but every change rewrites the whole list and it grows without limit.
3. Saved on the server where it can be. Only two kinds of server could, so a
   local store is needed anyway.

## Adding

| Where | Entry | Adds |
|---|---|---|
| Media Library track menu, all sources | Bookmark item(s) | item bookmarks |
| Desktop saved playlist track rows | Bookmark item(s) | item bookmarks |
| Radio station rows and the Radio Explorer | Bookmark item | the station, under its name |
| Playlist menu | Bookmark item(s) | item bookmarks of the selection |
| Ctrl+Alt+B | | the playlist's selection, or with none the current track |
| Main menu > Bookmarks | Add current as bookmark | item bookmark |
| Main menu > Bookmarks | Bookmark this position | position bookmark |
| Phone item and playlist track menus | Bookmark item(s) | item bookmarks |
| Phone main menu | the two Main menu entries | |

"Bookmark this position" is disabled unless something is playing or paused and
its length is known, so a live stream has none. The phone's menus leave out
disabled entries.

## Finding and using

- A **Bookmarks** row in the Media Library's sidebar under each of these
  sections, listing title, artist, position, date added and note, newest last
  (a narrow list shows title and position, a phone two lines each). It is there whatever the skin, once that section has a bookmark, and hidden while it
  has none. Folders alone do not show it; they are kept.

| Section | Its Bookmarks row lists |
|---|---|
| Library | music |
| Videos | videos, movies and shows (no videos play on a phone) |
| Podcasts | episodes |
| Audiobooks | books |
| Radio | stations and streams |

- A bookmark is listed by what it is, not by where it comes from: a server
  song is under Library, a server book under Audiobooks. An item whose source
  was not read yet is guessed at, and moves once it is read. Remote, Discs,
  Playlists and Statistics have no row of their own.
- A file of no other kind is listed as music or video by its type. A web
  address that is no video is listed under Radio.
- Play (also double click) replaces the playlist, Enqueue appends.
- Playing a position bookmark starts there and does not ask about resuming.
  With several selected, the first starts at its position.
- Enqueue adds the item only; its position is not carried into the playlist.
- On a phone a bookmark plays from its own location, without asking which
  source to play from.
- Play, Enqueue, Move to folder and Remove on bookmarks; Rename and Edit note on
  one.
- Main menu > Bookmarks also has Edit bookmarks (Ctrl+Alt+I), which opens the
  row of the section on show, or the first section that has one, and is
  disabled when nothing is bookmarked. The newest 30 bookmarks are listed
  there too, to play one.

## Bookmarks of an item

Anything with a bookmark has a **Bookmarks** submenu in its menu, on a right
click or a long press: in the Media Library (saved playlist tracks and radio
stations included), the Radio Explorer, the playlist and the phone's menus. It lists the item's own bookmarks, the whole item first and then each
position in order, and picking one plays it. With several items selected there
is no submenu.

## Folders and notes

- A folder has a name and belongs to one section's Bookmarks row. A bookmark
  is in one folder of its section, or none.
- New folder, rename and delete in the Bookmarks view; "Move to folder" on a
  bookmark. Deleting a folder keeps its bookmarks, outside any folder. Neither
  that nor removing a bookmark asks for confirmation.
- Adding a bookmark never asks for a folder or a note.
- A note is one line of free text, edited from the bookmark's menu, and shown
  in the list.

## Export and import

- **Export** writes all bookmarks, one section's, or one folder, to a JSON file.
- A server item's address names a source of this device, so the file also
  says each source's type and server address.
- The file holds no user name, password or token: they are removed from every
  address in it, titles, artists, notes and folder names included, by the names
  of the parameters that carry them. `t`, `s` and `p` are only removed beside a
  `u`, as Subsonic signs, so `?p=101` and `?p=102` stay two addresses. A token
  that is part of a URL's path, as some private podcast feeds have, cannot be
  recognized and is in the file.
- Import is also in Main menu > Bookmarks, and on the phone's menu, so it can
  be reached before there is a first bookmark.
- **Import** adds what is not there yet and changes nothing that is. It matches
  a source by type and server address. Bookmarks with no matching source are
  imported anyway and play once that source is added. If the item is bookmarked
  there by then, that bookmark stays and takes the title, note and folder it
  lacks from the imported one.
- Where several sources match only because their secrets were removed, as two
  private feeds of one server can, the bookmark waits until one of them is left.

## Server sync

Only position bookmarks sync; neither server has item bookmarks.

| | Audiobookshelf | Subsonic |
|---|---|---|
| What syncs | books (podcast episodes have no bookmarks there) | songs |
| Per item | many | one per user |
| Name | the title | not stored |
| Note | not stored | the comment |

- Several positions on one Subsonic song: the newest goes to the server, the
  others stay on this device, also once the newest is removed. If the server had
  one that this device had not seen, it is kept here first, and nothing is sent
  when it can't be.
- Another position of a Subsonic song on the server is another bookmark, not the
  one here moved: it is added, and the one here stays on this device.
- What a server does not keep, or has left empty, never replaces a title or
  note here. So clearing a note on a server does not clear it here.
- An Audiobookshelf time counts from the start of the book, and is converted to
  and from the position in the file. To be confirmed against a server.
- Sync runs when a source is refreshed and after each change. A change made
  offline is sent at the next refresh.
- Sync goes both ways, deletions included: removing a synced bookmark on either
  side removes it on the other. This needs a record of what was synced and of
  removals not yet sent. Nothing is removed when a server can't be read.
- Where both sides changed, this device wins. So a bookmark that was edited
  here and removed there is sent again.
- A bookmark that both sides have but that was never synced takes the server's
  title or note, unless it was edited here; an empty one takes it even then.
- Two bookmarks in one second of an item on a server are one here. Removing it
  removes one of them there, and the other then appears.
- What was synced is kept with the server and user it was synced with, and
  counts for no other: no bookmark is removed because another server or user
  lacks it, and those here are sent to that one. Editing a source to another
  server or user also forgets what was synced and the removals not yet sent.
  Audiobookshelf says itself whose a token is, so a new token of the same user
  changes nothing.
- Folders stay on this device.
- A bookmark that another player made on the server appears here. Some players
  use Subsonic bookmarks to remember where a song was left.

### Limits, chosen so that nothing is lost

None of this was tried against a real server, so a doubt never removes a
bookmark.

- An answer that is an error, or not understood, ends the run with nothing
  changed.
- An empty list is a doubt too, as a server that lost its data also gives one.
  It removes nothing, here or there, and the linked bookmarks stay on this
  device from then on: they are not sent again, and no later list removes them.
  So removing the _last_ bookmark on a server does not remove it here, and a
  removal made here waits for a list that is not empty. They are linked again if
  the server has them again.
- The same goes for a list that has none of several linked bookmarks. So
  removing all of them elsewhere, between two runs, does not remove them here.
- A bookmark that is gone from the list is removed here only after the server
  said that it still has the item. If the item is gone or has another id, or the
  server can't say, the bookmark stays on this device. That a server says no for
  an item the user may no longer open is not verified.
- Two devices that bookmark one Subsonic song each keep both, but the server has
  the last one sent. A device that replaces one learns of it when it reads the
  list; one put there between that and the sending is lost on the server, and
  is left only on the device that made it.
- Bookmarks that a build from before the owner was kept had synced count as
  never synced: one that was removed on the server meanwhile is sent again.
- A bookmark the server has but can't place (past the end of its book, or in an
  item that can't be read) is neither removed nor sent again. Removing it here
  does remove it there.
- A removal goes by the server's key, which holds the position. One that was
  moved on the server since is not removed, and appears here at its new place.
- A removal or an edit made by an Amped from before sync, on the same database,
  leaves no record: the server's bookmark comes back, or its title or note is
  taken.
- A bookmark that the server refuses is tried again at every run.

## When an item is gone

A bookmark stays when its file is missing, its server is unreachable or its
source was removed. Playing it fails as any such track does; the user removes
it.

## Code and docs

- Strings in the ARBs of the packages that show them.
- Tests for the store, the service, each menu and starting at a position.
- A GLOSSARY.md entry and a changelog line.

## Left to the builder

The layout of the list on each platform, how the player is handed the start
position, and the size limit of the main menu's list.
