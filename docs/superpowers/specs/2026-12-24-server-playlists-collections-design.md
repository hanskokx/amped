# Server music playlists and collections (Plex, Jellyfin, Subsonic)

## Intent

Someone who has arranged their media on a Plex, Jellyfin or
Subsonic/Navidrome server sees those playlists and
collections in Amped, plays them, and edits them there, without rebuilding them.

## Goals

- Plex, Jellyfin and Subsonic/Navidrome music playlists appear in the Playlists section, desktop and phone.
- Plex and Jellyfin collections (music, movie, TV) appear in a new Collections section.
- Playlists and collections that are not smart can be edited, and the edit is
  made on the server,
  as far as that server and the signed-in user allow.
- Smart and read-only playlists, and smart collections, cannot be edited.
- Playlists and collections can be copied between servers, and between a
  server and Amped's saved playlists, in either direction.

## Not in scope

- Video playlists stay as they are: a list filter in the Movies view.
- Creating an empty or new list on a server, other than by copying one.
- Keeping a copy in step with its original.
- Copying the server video playlists of the Movies view.
- Editing a smart list's rules.
- Offline copies or caching of server lists.
- Rating server playlists.
- Collections for Subsonic/Navidrome, which has none.

Anti-goal: an edit that looks done in Amped but never reached the server.

## Approaches

**Where collections appear**

- A. Their own sidebar section. One behavior on every layout and on phones.
  **Chosen.**
- B. A filter inside the Music, Movies and TV views. Closer to Plex, but the
  existing list filter covers only movies in the split and covers layouts.

**Who owns a server list**

- The server owns it: Amped reads it live and sends each edit to the server.
  **Chosen.** Nothing to reconcile.
- Mirror it into Amped's saved playlists and sync both ways. Works offline, but
  needs conflict handling.

## What the user sees

Server lists carry their server type's icon. With more than one server, each
also shows its server's name. A collection shows its kind: music, movies, TV,
or mixed (a Jellyfin collection can hold several; it lists all of them).

Picking a list shows its items in the server's order. They can be played, enqueued
and copied (see Copying). Smart and read-only lists can be copied too.

A movie collection lists movies. A TV collection lists the episodes of its
shows (or its seasons or episodes). A music collection lists the tracks of its
artists, albums or tracks.

## Editing

For lists that are not smart, using the controls saved playlists already have
(menus, drag and drop, keys, the touch bar):

| Edit | Playlist | Collection |
| --- | --- | --- |
| Rename | yes | yes |
| Delete | yes, after confirming | yes, after confirming |
| Add | tracks | items of the collection's own kind |
| Remove | entries | members |
| Reorder | entries | members |

- A collection's members are what the server holds: an artist collection holds
  artists. In one, removing or moving a track acts on its whole artist, and the
  menu says so ("Remove artist from collection"). The same goes for albums and
  TV shows. Adding a track to an artist collection adds its artist.
- Only items from the same server can be added, and for a Plex collection only
  from the same library. Other targets are not offered.
- Plex keeps a custom order in a collection only when its sort is "custom". The
  first reorder switches it.
- Deleting removes the list from the server, never the media in it.
- An edit shows at once. If the server rejects it, the list is read again and a
  message says what failed.
- A rejected edit (401/403) means "not allowed", and must not mark the source
  as signed out. A Plex Home or shared user, or a Jellyfin user without the right, may not be
  allowed.

### Where the servers differ

| | Plex | Jellyfin |
| --- | --- | --- |
| Smart lists | read-only | none built in |
| Collection reorder | yes | no, the API has none |
| Collection rename | yes | administrators only |
| Collection add, remove | if allowed | needs collection management |
| Playlist edits | own playlists | owner, or shared with edit rights |

Subsonic/Navidrome has playlists only:

- Rename, delete, add and remove work. Reorder works by sending the whole list
  back in its new order, so read it again just before, or a change made
  elsewhere is lost.
- Navidrome marks a playlist `readonly` when it is smart, belongs to someone
  else or has its tracks managed by the server. Those are read-only here.
- A server that sends no `readonly` gets editing offered, and reports "not
  allowed" if it refuses (error 50).

An edit the server type does not have is not offered. One the user may not be
allowed to make is offered, and reports "not allowed" if refused. Lists that a
Jellyfin plugin generates look ordinary, so the plugin may overwrite an edit.

## Copying

"Copy to..." is on the menu of every server list and saved playlist. It offers
Amped and every server that can hold the result.

| From | To Amped | To Plex or Jellyfin | To Subsonic/Navidrome |
| --- | --- | --- | --- |
| Playlist (server or saved) | saved playlist | playlist | playlist |
| Music collection | saved playlist | collection | playlist |
| Movie or TV collection | saved playlist | collection | not offered |

Amped has no collections of its own, so a collection copied to Amped becomes a
saved playlist of its items. A collection made on another server holds the same
kind of members (artists, albums, tracks, movies, shows).

A copy to Amped, or within one server, refers to the same items. A copy to
another server has to find each item in that server's library:

- Tracks: title and artist, ignoring case and punctuation; then prefer the same
  album, then the closest length. A length off by more than a few seconds is
  not a match.
- Movies: title and year. Episodes: show, season and episode number.
- Artists by name, albums by artist and title, shows by title and year.

An item with no match is dropped and the copy goes ahead with the rest, without
asking first. Afterwards Amped shows a list of what was dropped. Radio stations,
streams, files the server lacks and items the target list cannot hold (a video
in a music playlist) are dropped and listed the same way. If nothing matches,
no list is created and Amped says so.

A Plex collection belongs to one library, so with several the user picks it. A
name already taken gets a number. The target's library has to be loaded before
matching. If creating stops part way, Amped says what was and was not copied.

Creating, as each server takes it:

| Server | Playlist | Collection |
| --- | --- | --- |
| Plex | `POST /playlists?type=&title=&smart=0&uri=` | `POST /library/collections?type=&title=&smart=0&sectionId=&uri=` |
| Jellyfin | `POST /Playlists` | `POST /Collections?name=&ids=` |
| Subsonic | `createPlaylist?name=&songId=` | none |

The matching is plain logic over `TrackTags` with no server calls, so it lives
in `amped_library` and is tested on its own.

## How it fits the code

- `amped_media_source`: a capability interface beside `HasVideoPlaylists` for a
  source with server lists: name the lists, read one, and edit one.
- `amped_plex`, `amped_jellyfin` and `amped_subsonic`: each client and remote
  implement it, and say which edits a list has. Collections are a separate
  capability, which `amped_subsonic` does not have.
- `amped_library`: `LibrarySourceManager` holds the lists per source.
- `amped_library_browser`: the sidebar sections and the list body. A server
  list is not a `SavedPlaylist` and has no integer id, so what the views key on
  `playlistId` needs a form that covers both.
- The app and `lib/src/mobile/`: the menus and the phone's Playlists page.

A feature package does not depend on another feature. The layer rules in
`docs/architecture.md` apply.

## Loading

The names of the lists load with the source and with each refresh. A list's
items load when it is first picked, and are dropped on refresh. If loading
lists fails, the source's media still loads and the failure is logged. An
unreachable source shows no lists.

## Plex API

As `python-plexapi` uses it:

| Action | Request |
| --- | --- |
| List music playlists | `GET /playlists?playlistType=audio` |
| Playlist items | `GET /playlists/{id}/items` |
| Add | `PUT /playlists/{id}/items?uri=server://{machineId}/com.plexapp.plugins.library/library/metadata/{ratingKeys}` |
| Remove | `DELETE /playlists/{id}/items/{playlistItemID}` |
| Move | `PUT /playlists/{id}/items/{playlistItemID}/move?after={playlistItemID}` |
| Rename playlist | `PUT /playlists/{id}?title=` |
| Delete playlist | `DELETE /playlists/{id}` |
| List collections | `GET /library/sections/{section}/collections` |
| Add to collection | `PUT /library/collections/{id}/items?uri=` |
| Remove member | `DELETE /library/collections/{id}/items/{ratingKey}` |
| Move member | `PUT /library/collections/{id}/items/{ratingKey}/move?after={ratingKey}` |
| Delete collection | `DELETE /library/collections/{id}` |

`machineId` comes from `GET /identity`. A `smart` attribute marks smart lists.
Collection renaming goes through the section's field editing (`title.value`,
`title.locked`), and the custom sort through the collection's preferences.

To confirm against a real server while building: the collection rename and sort
requests, reading a collection's members, and what Plex does when the last item
is removed.

## Jellyfin API

As the server's controllers define it:

| Action | Request |
| --- | --- |
| List playlists, collections | `GET /Users/{userId}/Items?IncludeItemTypes=Playlist` or `BoxSet` |
| Playlist items | `GET /Playlists/{id}/Items?UserId=` |
| Add | `POST /Playlists/{id}/Items?ids=&userId=` |
| Remove | `DELETE /Playlists/{id}/Items?entryIds=` |
| Move | `POST /Playlists/{id}/Items/{entryId}/Move/{newIndex}` |
| Rename playlist | `POST /Playlists/{id}` with `Name` |
| Add to, remove from collection | `POST`, `DELETE /Collections/{id}/Items?ids=` |
| Rename collection | `POST /Items/{id}` with the whole item |
| Delete either | `DELETE /Items/{id}` |

Music playlists have `MediaType` `Audio`. Entry ids are each entry's
`PlaylistItemId`. Renaming a playlist this way needs a recent server (10.9 or
later, to confirm). The client turns 401 and 403 into `RemoteAuthException`, so
list edits have to handle that before it reaches the sign-in flow.

## Subsonic API

| Action | Request |
| --- | --- |
| List playlists | `getPlaylists` |
| Playlist entries | `getPlaylist?id=` |
| Rename | `updatePlaylist?playlistId=&name=` |
| Add | `updatePlaylist?playlistId=&songIdToAdd=` |
| Remove | `updatePlaylist?playlistId=&songIndexToRemove=` |
| Reorder | `createPlaylist?playlistId=&songId=` (every song, in order) |
| Delete | `deletePlaylist?id=` |

Remove is by position, so read the list again just before. The client's request
helper takes one value per parameter and will need repeated ones. A long list
may be too long for a URL, and Navidrome caps the songs in one request: confirm
how to reorder a large playlist.

## Testing and upkeep

Client requests are tested against a fake server, as `plex_video_test.dart`
does, including rejected edits and smart lists. Bloc and widget behavior is
tested per package. Also: localized strings, a changelog entry, the three
packages' READMEs, GLOSSARY.md ("collection",
"server playlist"), and the
coverage floor.

## Left to the builder

Class and method names, how the views key a server list, icons and wording.
