# Generate playlist in every music menu

## Intent

Generating a playlist is one action that behaves the same wherever music is
shown: right click or long press, one item or several. It exists only in some
of the Media Library's menus, so it is hard to find.

## Scope

Add the existing "Generate playlist" submenu (four criteria; Play, Enqueue,
New playlist) to:

- server items in the desktop Media Library, which also makes Plex's own
  similarity reachable there;
- items of the current playlist, desktop and phone;
- a saved playlist itself, desktop and phone, seeded by all of its tracks.

Not for radio stations or podcasts.

## Behavior

- Matches come from the library each selected item belongs to: the local
  Media Library, or that server's.
- A local file that is not in the library is matched against the local
  library, using its own tags.
- Enqueue from the current playlist adds only the new tracks.
- Play and New playlist keep the selection first, then the matches, 50 tracks
  at most. A selection of more than 25 still gets up to 25 matches, so a long
  saved playlist does not just generate a cut-off copy of itself.

## Approaches

1. Reuse `LibraryMenu.generateItem` and `PlaylistBackend` in the missing
   menus, with the seed and candidate lookup shared by both shells. Picked:
   one behavior, little new code.
2. A separate generator for the playlist window. Rejected: two behaviors to
   keep in step.
