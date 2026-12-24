# Plex music playlists and collections

## Intent

Someone who has arranged their media on a Plex server sees those playlists and
collections in Amped, plays them, and edits them there, without rebuilding them.

## Goals

- Plex music playlists appear in the Playlists section, desktop and phone.
- Plex collections (music, movie, TV) appear in a new Collections section.
- Playlists and collections that are not smart can be edited, and the edit is
  made on the Plex server.
- Smart playlists and smart collections are read-only.

## Not in scope

- Video playlists stay as they are: a list filter in the Movies view.
- Creating a new playlist or collection on the server.
- Editing a smart list's rules.
- Offline copies or caching of server lists.
- Rating server playlists.
- Jellyfin and Subsonic/Navidrome.

Anti-goal: an edit that looks done in Amped but never reached Plex.

## Approaches

**Where collections appear**

- A. Their own sidebar section. One behavior on every layout and on phones.
  **Chosen.**
- B. A filter inside the Music, Movies and TV views. Closer to Plex, but the
  existing list filter covers only movies in the split and covers layouts.

**Who owns a server list**

- Plex owns it: Amped reads it live and sends each edit to the server.
  **Chosen.** Nothing to reconcile.
- Mirror it into Amped's saved playlists and sync both ways. Works offline, but
  needs conflict handling.

## What the user sees

Server lists carry the Plex icon. With more than one Plex server, each also
shows its server's name. A collection shows its kind: music, movies or TV.

Picking a list shows its items in Plex's order. They can be played, enqueued
and copied into an ordinary Amped playlist ("Save a copy").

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

- A collection's members are what Plex holds: an artist collection holds
  artists. In one, removing or moving a track acts on its whole artist, and the
  menu says so ("Remove artist from collection"). The same goes for albums and
  TV shows. Adding a track to an artist collection adds its artist.
- Only items from the same server, and for a collection the same library, can
  be added. Other targets are not offered.
- Plex keeps a custom order in a collection only when its sort is "custom". The
  first reorder switches it.
- Deleting removes the list from Plex, never the media in it.
- An edit shows at once. If the server rejects it, the list is read again and a
  message says what failed.
- A rejected edit (401/403) means "not allowed", and must not mark the source
  as signed out. A Home or shared user may not be allowed to edit collections.

## How it fits the code

- `amped_media_source`: a capability interface beside `HasVideoPlaylists` for a
  source with server lists: name the lists, read one, and edit one.
- `amped_plex`: `PlexClient` and `PlexRemote` implement it.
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

## Testing and upkeep

Client requests are tested against a fake server, as `plex_video_test.dart`
does, including rejected edits and smart lists. Bloc and widget behavior is
tested per package. Also: localized strings, a changelog entry, the
`amped_plex` README, GLOSSARY.md ("collection", "server playlist"), and the
coverage floor.

## Left to the builder

Class and method names, how the views key a server list, icons and wording.
