# Changelog

Each entry starts with the platforms it affects, as one or more tags:

| Tag                               | Platforms                                 |
| --------------------------------- | ----------------------------------------- |
| `[all]`                           | Every version of the app                  |
| `[mobile]`                        | Android, iPhone and iPad                  |
| `[desktop]`                       | macOS, Windows and Linux                  |
| `[android]`, `[ios]`              | One phone system; `[ios]` covers iPad too |
| `[macos]`, `[windows]`, `[linux]` | One computer system                       |
| `[web]`                           | The website                               |

Use the one tag that covers exactly the platforms affected. When none does,
list each, such as `[macos] [linux]`.

Under `## Unreleased`, entries sit in the group of their platform, under a
`### [tag]` heading: the groups in alphabetical order, the newest entry at
the bottom of its group, so a new entry goes at the end of its group. An
entry with several tags goes under the group of its first tag.

## Future

Changes that are built but behind a feature flag (`AmpedFeature` in
`lib/src/app/feature_flags.dart`) are listed here, with their platform tags, and
not under a version: nobody can use them yet, so they stay out of the release
notes. When a flag is removed, its entry moves to Unreleased.

- [desktop] In the Skin Studio, Ctrl or Cmd click a file name or an id in a
  skin's XML to go to it. Links, in XML and scripts, are underlined while the
  key is held over them.
- [desktop] The Skin Studio's hover cards are colored as code and say more: your
  own comments, what a class or a member is for, and, in a skin's XML, what a
  link leads to.
- [desktop] The Skin Studio's code editor has a line at column 80 and a button
  that wraps long lines.
- [desktop] The Skin Studio's pencil, eraser and line brushes have a hardness,
  from a hard edge to a soft one, and the pointer outlines the brush.
- [desktop] The Skin Studio's reference follows the kind of skin you are
  making. For classic skins it has new guides to every window, bitmap and text
  file, with each bitmap shown and its pieces outlined. Click a piece in the
  picture or its row in the list to mark it in both.
- [desktop] The Skin Studio gains layer groups and layer masks, and its
  project files keep them along with editable shapes and gradients.
- [desktop] Shapes in the Skin Studio stay editable on layers of their own:
  move and resize them, drag single corners, round corners and draw from the
  middle. A new gradient tool stays editable too.
- [desktop] The Skin Studio gains a brush size and shape, a fill tolerance,
  elliptical, lasso and magic wand selections with marching ants, and tool
  flyouts you can press, drag over and release.
- [desktop] The Skin Studio's color picker keeps your own swatches, has a
  number to type beside every slider, copies and pastes colors, and picks
  transparent.
- [desktop] In the Skin Studio a mouse's wheel and a trackpad pinch zoom a
  picture, the pointer shows the tool, and the preview window names the part
  under the pointer and shows the skin's cursor there.
- [desktop] The Skin Studio's panels can be stacked as tabs and pulled apart,
  and resized by dragging the line between them. A short panel scrolls instead
  of cutting anything off, and a docked toolbar's grip shows when pointed at.
- [desktop] The Skin Studio looks like the Visualizer Studio: the same
  colors, tabs, buttons, fields, sliders, menus and code colors.
- [desktop] In the Skin Studio the command palette floats and opens with Ctrl
  or Cmd+P, the file list can be hidden, a drawing has no problems panel, the
  drawing editor has a View menu, zoom controls at the right and quieter panels,
  an animated cursor's frames are under the picture, and a cursor's hotspot can
  be dragged.
- [desktop] The Skin Studio's preview shows a classic skin with a song loaded
  and stopped at 0:00 and a playlist of example songs, opens compressed bitmaps,
  draws the playlist's right side correctly, and its button closes it again.
- [desktop] Bitmaps saved by the Skin Studio load in the player.
- [desktop] The Skin Studio has a new layout: one dock at the right, a
  Problems and console panel that collapses, buttons for the shown file under
  the tabs, a code editor that fills its pane, and a drawing editor with its
  tools beside a centered picture and a Fit button for the zoom.
- [desktop] The Skin Studio's file list makes new scripts, XML and other files,
  and duplicates, renames, copies, pastes and deletes them.
- [desktop] The Window menu has a Studio submenu for the Skin Studio and the
  Visualizer Studio, and the Skins pages of Preferences have a button for the
  Skin Studio.
- [desktop] The Skin Studio's docked toolbars fill the edge they are on.
- [desktop] The Skin Studio's drawing editor draws rounded rectangles,
  ellipses, triangles and hexagons, outlined or filled; has foreground and
  background colors; reorders layers by dragging; and has a preview that fits
  its panel and moves the canvas.
- [desktop] The Skin Studio's drawing editor has toolbars and Color, Layers,
  Preview and window panels that dock to its edges or float, and stay where
  they are left.
- [desktop] The Skin Studio has a color picker with a wheel, swatches, RGB, HSL
  and HSV sliders, a hex field and recently used colors.
- [desktop] The Skin Studio names the parts of a classic skin's `eq_ex`, `gen`
  and `video` bitmaps, and a skin turned into a modern one has its equalizer's
  sliders.
- [desktop] The Skin Studio's tabs are dragged to reorder them, mark files with
  errors and reuse one tab for files that are only looked at. The preview, the
  console and the reference can each be opened in a tab and split like a file.
- [desktop] The Skin Studio shows a classic skin's bitmap beside the window it
  builds, goes from a part of a modern skin's picture to the XML that cuts it
  and back, and keeps the layers of each cursor frame.
- [desktop] The Skin Studio colors a modern skin's XML, completes its elements,
  attributes, ids and file names, and marks a file it names that is not
  there.
- [desktop] The Skin Studio's editor shows the parameters of the function being
  called, lists every use of a name, has an outline of the open script and a
  command palette, and can go to any name declared in the skin's scripts.
- [desktop] The Skin Studio's reference has how-to guides (a script's parts,
  events, attaching a script, animation, drawers, classic bitmaps and cursors)
  and says what many of the language's functions and events are for. Links in a
  studio's reference now open when tapped.
- [desktop] A Skin Studio opens from the Skins menu. It opens a skin
  (a `.wsz` or `.wal` file, or a folder) or starts a new modern one, shows its
  files in tabs, and edits Maki scripts with colors, problems underlined as you
  type, completion, a formatter and a reference of the language. Two files can
  be shown at once, side by side or one above the other, with a bar to resize
  them. Compile writes the script's `.maki`, Preview puts the skin on in the
  player without choosing it, and Save and Export write the skin back as an
  archive. Closing the studio, or opening another skin, asks about changes that
  are not saved. A Console beside the problems lists what the studio did:
  compile results, and the preview starting and stopping. A skin's `.bmp` and
  `.png` images can be drawn on, pixel by pixel, with fill, selection, copy and
  paste, undo, and the named parts of a classic skin's images to jump to. A
  classic skin can be turned into a modern one, and a modern skin that only
  redraws the classic windows into a classic one. Cursors, still and animated,
  can be drawn: the hotspot, the frames and their timing, PNG import and a
  moving preview, with a list of every cursor a classic skin can change.
  A debugger stops the previewed skin's scripts at breakpoints set on line
  numbers, steps through them and shows the call stack, variables and watches.
- [desktop] The Skin Studio's New asks for a classic or a modern skin, and a
  new classic skin starts with plain pictures of its own for every part of the
  player, ready to be drawn over. Export first checks the skin (files its XML
  names, scripts that do not compile or were changed since they were compiled,
  classic pictures that are too small, a missing name) and lists what it finds
  under Problems; errors stop the export, warnings do not.
- [desktop] The Skin Studio's editor finds and replaces, pairs brackets and
  quotes and marks the matching one, comments and indents lines with a key,
  says what a name is when pointed at, goes to where it is declared (F12, or a
  Ctrl or Cmd click), and opens a file by typing some of its name (Ctrl or Cmd
  and P).
- [desktop] The Skin Studio opens a skin dropped on its window, and Open asks
  for a skin file or a folder. A split is of two tabs: drag one off the tab bar
  onto a half of the editor, and drag it back to end the split.
- [desktop] The Skin Studio saves its work as a project (`.ampskin`, with the
  skull icon), which keeps the skin, the layers of its pictures, the open tabs
  and the breakpoints; Export makes the `.wsz` or `.wal`. A skin that was
  opened is no longer written over by Save. Pictures can have layers, to add,
  remove, reorder, hide and set the opacity of.
- [desktop] In the Skin Studio layers and groups are renamed by double-clicking,
  several are picked with Shift or Ctrl or Cmd and grouped with Ctrl or Cmd+G,
  layers can be locked, a mask shows as a thumbnail and dims what it hides while
  it is drawn on, and a shape's layer is named for its shape.
- [desktop] The Skin Studio has a selection arrow and a direct selection arrow,
  and a selected shape can be turned by the handles around it.
- [desktop] The Skin Studio's tools are ordered and grouped as Photoshop's are,
  with clearer icons and Photoshop's keys (V, A, M, L, W, I, B, E, G and U, with
  Shift for the next of a group), and a selection's marching ants march.
- [desktop] In the Skin Studio a cursor opens as large as it fits, its frames sit
  under the picture alone, the code editor marks the caret's line and has no box
  around it, the cursors a skin has are listed first, and the button that
  switched between graphics and code is gone.
- [desktop] The Skin Studio's drawing editors have a Properties panel: the
  selected shape's place, size, turn, stroke, fill and the rounding of each
  corner, or a gradient's ends and colors, all to be typed over.
- [desktop] The Skin Studio's move tool drags picked pixels, Ctrl or Cmd and T
  stretches and turns them, Ctrl or Cmd with A, D, Shift I and X selects all,
  none or the rest and cuts, and a drag with Space held moves the view.
- [desktop] Skin Studio layers can be duplicated (Ctrl or Cmd and J), merged
  down (E) and flattened (Shift and E), by key or from the layer menu.
- [desktop] The Skin Studio's code editor folds blocks, draws indentation
  guides, goes to a line, moves, copies and deletes lines, and picks the next
  occurrence of a word.
- [desktop] Animated cursors in the Skin Studio play and step on the canvas,
  their frames drag to reorder, reverse, run forward and back and share a
  time, and the onion skin shows frames before and after.
- [desktop] The Skin Studio searches and replaces across every file of a skin
  (Ctrl or Cmd, Shift and H), and F2 renames a script's name everywhere.
- [desktop] The Skin Studio's picture editor shifts hue, saturation and
  lightness (Ctrl or Cmd and U) and replaces a color, with a live preview.
- [desktop] Skin Studio layers have blend modes, strokes can be mirrored across
  the middle, and a text tool draws words on a layer of their own.
- [desktop] A long script in the Skin Studio has a minimap, in the code's colors
  with its errors and warnings marked, and a command compares a file with its
  saved text.
- [desktop] The Skin Studio's view menu keeps checks in a column of their own
  under headings, bars and the side rail are grouped, tool flyouts show their
  keys, the color wheel is smaller, and importing frames is in the toolbar.
- [desktop] The Skin Studio's code editors take Visual Studio Code's keys,
  several carets and block selection. Format is now Shift+Alt+F,
  Ctrl or Cmd+Shift+F searches every file, and go to line is Ctrl+G.
- [desktop] The Skin Studio opens on a start page: start a classic or a modern skin, or reopen a recent one.
- [desktop] The Skin Studio reports broken XML, such as a `skin.xml` pasted twice
  or a tag that is never closed, as you type and when you export.
- [desktop] A script in the Skin Studio has a Run button, which runs it even where
  the skin doesn't load it yet and shows its output in the Console. Output also
  shows there while the skin is previewed.
- [desktop] Code and function signatures in the studios' reference are colored as
  in the editor.
- [desktop] The Skin Studio's menus have icons, and Delete is set apart and
  colored as something that destroys.
- [desktop] A new skin in the Skin Studio asks for its name and place first, and
  Ctrl or Cmd+S then saves the file shown there without asking.
- [desktop] The Skin Studio asks before closing a tab or quitting Amped would
  lose changes.
- [desktop] The Skin Studio's search across files takes regular expressions.
- [desktop] Rename a script's name or a skin's id everywhere it is written,
  from the right-click menu, Ctrl or Cmd+. or F2.
- [desktop] A new modern skin in the Skin Studio starts as a copy of Amped
  Modern, to build on.

## Unreleased

### [all]

- [all] When a refresh finds new podcast episodes but no notification is shown,
  the log now says why (notifications off, a skin notifier set to never show, or
  the source set not to notify). Added tests for refreshing Audiobookshelf
  podcasts in the background.
- [all] When a track's stream fails to play — the server drops the
  connection, the network stumbles — the player falls back to the track's
  downloaded copy when one exists, instead of skipping the track. A copy
  that will not play either moves on to the next track.
- [all] Adding a podcast asks where the subscription goes when a connected
  server can hold it: with an Audiobookshelf source saved, the form offers
  this device or that server, each by its name and icon, and the podcast
  goes where the answer points — the server keeping the episodes when it is
  picked. Without a server that can subscribe, the podcast is added to this
  device as before.
- [all] A server in the Media Library's list of sources has a menu, on a right
  click or a long press: Refresh loads it again, Edit opens its settings and
  Remove asks first, then takes it out. It is the same for every kind of
  server, audiobook lists included. The phone's menu had Edit and Remove and
  gains Refresh; the desktop had no menu there.
- [all] Right-clicking (or long-pressing, on a phone) the empty space of a
  Media Library view opens a menu with Refresh, which reads the view anew
  from its server: in the podcast list it refreshes the podcasts shown and
  fetches new episodes, and in one podcast's episodes it refreshes that
  podcast. Music, video, podcast and audiobook sources of a server have it;
  playlists, statistics and the desktop's local library do not. An item's own
  menu still opens on an item.
- [all] Podcasts are easier to add and remove in the Media Library. A
  right-click (a long press on a phone) on a podcast offers Check for new
  episodes, which was called Refresh podcast, and Unsubscribe, which removes
  a podcast kept on this device, after asking. A search that matches nothing in the
  library looks for podcasts too, and lists the matches under the search
  field with a Subscribe button each. A plus button beside the search field
  opens a dialog for searching podcasts and subscribing to them. Both ask
  where the subscription goes when a connected server can hold it.
- [all] The About window and the update dialog have a Buy Me a Coffee button,
  the official artwork, that opens the developer's page in the browser. It
  looks the same on a light and a dark theme, and screen readers read it as
  a button labeled "Buy me a coffee".
- [all] A podcast subscribed on an Audiobookshelf server shows in the Media
  Library at once: the source is loaded again when the server has taken the
  subscription, and the server is asked to download the latest episodes, as a
  new podcast has none and showed nowhere until its next check of the feed.
- [all] The Media Library has a Radio section, on the phone as well, with
  the radio stations of the Radio Browser directory to browse and search by
  genre, and the stations you kept as favorites. Play a station, add it to
  the playlist, or keep it from the list, from its buttons or from its menu,
  on a right click or a long press. A radio stream in the playlist has the
  same choice in its menu, so a station you opened some other way can be kept
  too.
- [all] The radio explorer's search box filters as you type: the directory is
  asked once the typing pauses, and Enter still searches at once. Picking a
  list clears the box, so the typing never searches over the pick.
- [all] A radio stream in the playlist shows the name of the station that
  plays it, not its stream address. The name comes from the Radio Browser
  directory — the one the Media Library's Radio section uses — or from a
  station the app already knows, and is kept when the playlist is saved. A
  stream the directory knows nothing about keeps showing its address.
- [all] A podcast search no longer lists podcasts the device is already
  subscribed to: the add-podcast dialog and the library's own search both
  leave out a result whose feed matches a subscription.
- [all] The plus button beside the Media Library's search field, and the
  podcast search below it, only show where podcasts are browsed: a music or
  video section no longer offers them.
- [all] The Media Library can hide guest-only artists: with Parse
  collaborators on, a new option leaves artists who only appear as a guest on
  someone else's track out of the artist lists.
- [all] The Media Library has one Cover size button, beside the layout
  buttons, in place of the arrows on the two cover layouts. It shows whenever
  something in the view is a grid of covers, in any layout, and is gone
  otherwise. On a phone the View menu follows the same rule, and the slider
  works with the arrow keys and screen readers.
- [all] "All videos" in the Media Library is now two lists, "All movies" and
  "All TV shows", each browsed the way a server's own movies and shows are.
  Before, it was drawn as music, with artist and album columns.
- [all] The local videos list shows each video's title and length, without the
  music columns and layouts.
- [all] An "x" no longer splits an artist's name unless it has a space on both
  sides, so names such as "Lil Nas X" and "X Ambassadors" stay whole.
- [all] A podcast's menu no longer has View podcast information, which opened
  a window saying what the library's details panel already does.
- [all] A podcast held by an Audiobookshelf server can be unsubscribed from its
  menu. It asks first, and can also delete the episode files on the server and
  the episodes downloaded to this device; both are kept unless ticked.
- [all] A podcast search with no match in your library now fills the library
  with what the directory found, each show with its cover, publisher, genre
  and episode count. An info button shows its description and newest episodes.
- [all] The Media Library's radio pages look and work like its other views: a
  table that can be sorted, or a grid of station logos, with the genres in a
  pane. On desktop a click now picks a station and a double-click plays it.
- [all] Skipping and jumping to a time lands exactly there on long tracks: on an
  audiobook many hours long, a 5 second skip could do nothing, and a jump could
  miss by minutes.
- [all] File Info shows the tags and embedded covers of M4A, M4B and MP4 files.
  They can't be edited yet.
- [all] Add a Samba or WebDAV share as a media source, with a step-by-step
  setup that tests the connection as you go. When its password was changed on
  the server, playing one of its tracks asks for the new one.
- [all] A media source that can't be reached, such as a server at home while you
  are on another network, says it is unavailable and has a Retry button. Amped
  keeps trying to reconnect and shows the source once it is back.
- [all] File Info can add, replace and remove the cover of M4A and M4B files,
  so an audiobook's cover is embedded in the file itself. Chapters and tags
  stay as they are, and a file that can't be rewritten safely is left
  unchanged.
- [all] File Info shows an audiobook as a book: author, narrator, series,
  description, cover and a list of chapters, in place of the music fields and
  the tag lookup. It reads the file's tags and an Audiobookshelf
  `metadata.json` beside the file, and Download Artwork searches audiobook
  covers.
- [all] File Info shows a movie or an episode with its plot, cast, director,
  chapters and poster, read from the `.nfo` beside it or its MP4 tags.

### [android]

- [android] Fixed opening files from other apps not working when the app
  starts through the playback service instead of its window: the channel to
  the phone's system is now registered with every engine, so the opened
  files arrive and the audio-access question no longer fails there.
- [android] A folder can be said to hold music, audiobooks or podcasts; books
  and podcasts are listed in their own sections and continue where they were
  left.

### [desktop]

- [desktop] The Modern skin's EQ drawer slider shows playback speed instead of
  balance: its ticks, speed labels, tooltip and the ticker text while dragging
  all say speed, matching what the slider sets, and like the Classic skin's the
  thumb now rests on the speed ticks instead of between them.
- [desktop] The list of podcasts or books beside the episodes in the Media
  Library shows a small picture before each name when "Show podcast artwork in
  lists" or "Show audiobook artwork in lists" is on. It showed none before.
- [desktop] The song title says "Buffering..." while a track that is not on
  this machine loads — a URL downloading, a live stream connecting — where it
  showed nothing before. A network share copy's detailed progress takes the
  title's place while it runs, as before.
- [desktop] Double-clicking the Modern skin's Previous or Next button now
  skips 15 seconds back or forward, like a double tap does in the Classic skin
  on a phone, instead of changing the track. A single click waits a moment to
  tell the two apart before changing the track.
- [desktop] The color theme generated from a modern skin reads well
  throughout: its highlight color now reads on both the list's
  background and the selected row's background, the selection's
  background giving way to make room. On a skin like "Amped Modern" the
  highlight color was darkened to near-black to read on the pale
  selection, and checked toggles' checkmarks then drew near-black on the
  dark list background.
- [desktop] The collapsed details pane of the Media Library is outlined at its
  top like the open one: the clear line the open pane's divider draws, where a
  faint thin one was before.
- [desktop] Fixed the Media Library squeezing a podcast's picture when the
  details pane is dragged taller than it can grow: the picture keeps its size
  at the top of the pane, and the pane grows upward around it. The picture was
  squeezed to the pane's leftover room before.
- [desktop] The message of an empty library names a way to add folders that is
  there: the Add media... button when the command bar shows it, and File →
  Add media to Library... when the skin hides the command bar. It named the
  button before, which a skin that hides the command bar does not show.
- [desktop] The Media Library's Clear Library entry asks before clearing: the
  question says every track goes while the files on disk stay, and, when the
  library watches folders, that tracks in watched folders come back when those
  folders are next scanned. It cleared without asking before.
- [desktop] The update dialog's release notes list only the entries of this
  computer: entries tagged for phones, tablets or the website are left out,
  and the platform tags are stripped from the entries that stay. Untagged
  notes, such as the ones GitHub generates, stay. The dialog listed every
  entry of every platform, tags and all, before.
- [desktop] The Media Library can show covers panel by panel. A new Covers
  in panels group in the Media Library preferences sets, for movies, TV
  shows, seasons, episodes and the artists and albums of music, whether the
  panel is a plain list, a list with a cover before each row, or a grid of
  covers. Movies can now be only a grid of covers with no panels above, and
  in the three-panel TV view the show panel can be covers while the season
  panel stays a list, or both can be covers. A missing picture shows a
  placeholder, and the arrow keys and selection work in the grids as in the
  lists. Every panel stays a list until chosen.
- [desktop] Play > Radio Explorer... opens a window that browses internet
  radio stations: search, pick a genre or the top stations, see each
  station's genre, format and bitrate and picture, then play it, add it to
  the playlist or keep it as a favorite. It opens on the Radio Browser
  directory, which needs no key.
- [desktop] Classic skins can now have animated cursors. A skin that ships an
  `.ani` file named like a cursor it replaces, such as `normal.ani` in place of
  `normal.cur`, shows the animation; when it has both, the animated one is
  used.
- [desktop] An audio CD in the drive appears in the Media Library, in a Discs
  section with a disc icon. Its album, artist, track names and cover are
  found on MusicBrainz and the Cover Art Archive; a disc they don't know
  keeps its own title, then "Track 1…". The tracks play from the disc, and
  "Rip…" copies the disc to tagged MP3 files in a folder you pick, with
  progress, a Stop button and a note on any track a scratch made unreadable.
  Preferences > Disc ripping sets the file format (MP3, FLAC or WAV), the MP3
  quality (variable or constant bitrate), whether the cover goes into the files, and whether the ripped album is
  added to the Media Library. A Rip Disc button beside the search field rips
  with those settings, and its arrow changes them for just that rip.
  While a disc is ripped, each of its tracks shows its step (ripping and
  encoding, tagging, done) with a progress bar, the disc in the sidebar shows how far
  the rip is, and a notification says how it ended.
  Right-clicking a disc rips it, looks its metadata up again, or edits it; right-clicking
  tracks rips or edits just those. What a disc is known as, including what you
  typed, is kept, so it is recognized when you put it back. A disc that carries
  its own track names (CD-TEXT) shows them when MusicBrainz doesn't know the disc.
- [desktop] Audio CD tracks start playing within a second instead of after the
  whole track has been read from the disc.
- [desktop] Videos cast to FCast receivers as well as Chromecasts: FCast is
  FUTO's open casting protocol. Its devices are found on the network like
  Chromecasts, join the same list, and play the same controls; the connection
  is encrypted with TLS and pins the receiver's key from its network
  announcement. Matroska videos cast to an FCast receiver, which plays them
  as they are, while a Chromecast still cannot. The list's empty message now
  reads "No devices found" instead of "No Chromecast found", as the list holds
  both kinds of device.
- [desktop] The Media Library's movies have a new layout, Movie covers only:
  the grid of covers on its own, with none of the category and playlist
  panels the Covers layout shows above them. The layout buttons offer it
  among the movie layouts, and the choice is kept like the others.
- [desktop] Fixed windows ending up off the bottom of the screen: a window
  that would hang off the screen at the new scale — the playlist editor near
  the bottom of one, or one grown by toggling double-size mode — is moved
  back onto it, instead of staying out of reach.
- [desktop] Fixed a crash when switching view modes in the Media Library: a
  tooltip's window is now destroyed once the frame is over, instead of
  mid-frame, where destroying it re-entered the engine's frame machinery.
- [desktop] Fixed podcast pictures disappearing when the Media Library
  switches between its episodes-only and podcast-and-episodes layouts: the
  pictures are worked out from every episode of the source, so picking one
  podcast leaves the others' in place.
- [desktop] A track from a server that is not a podcast or an audiobook —
  music, a movie, a show — has Refresh in its menu, which loads its source
  from its server again, as podcasts and books already had.
- [desktop] Right-clicking tracks in the Media Library offers Show or Hide
  artwork for the kind of content the view shows — music, audiobooks or
  podcasts — the same switch the Media Library preferences hold.
- [desktop] The Clear Library and Remove source dialogs have an emblem above
  their question — a broom sweeping for clearing, a broken link for
  removing — and center it, so the questions read as questions and not as
  walls of text. Clear Library's button wears the error colour too, as
  Remove source's already did.
- [desktop] The Item information window of a podcast the device is subscribed
  to has an Unsubscribe button below the item: it removes the subscription
  after asking, as the Media Library's menu on the podcast does, and closes
  the window once the podcast is gone.
- [desktop] The Covers in panels group reaches the podcasts and audiobooks
  too: the podcast list, and the audiobooks' author, series and book panels,
  can each be a plain list, a list with a cover before each row, or a grid of
  covers. Until a choice is made the podcast list follows "Show podcast
  artwork in lists" and the book panels follow "Show audiobook artwork in
  lists", as before.
- [desktop] Paragraphs in the Visualizer Studio's reference flow to the width of
  the panel instead of breaking partway.
- [desktop] Plays `.m4a`, `.m4b` and `.aac` files from your folders and file
  dialogs, so audiobooks can be added. Songs keep the equalizer and
  visualizations; `.m4b` books and other large AAC files play without them.
- [desktop] A local folder can be said to hold music, movies, TV shows,
  audiobooks or podcasts, when it is added or later in its settings. Books,
  episodes and movies are then listed as such, named from their folders and
  files where the tags say nothing, and local audiobooks and podcasts continue
  where they were left.
- [desktop] A video on a network share that lost its connection while playing can
  be sought in again once the share is back.
- [desktop] Ripping a CD can go to a default folder, set in Preferences > Disc
  ripping, with folders and files named your way. The default is now
  `{artist}/{album} ({year})/{track} - {title}.{type}`, and `{track artist}` and
  `{quality}` are there to use too. Click a token's chip to add it, or drag it
  into the name, and drag the tokens already there to move them. A token is
  stepped over and deleted as one piece. The rip window
  shows where each track will go, and you can change the names there for just
  that rip.
- [desktop] [web] The Visualizer Studio's editor takes Visual Studio Code's
  keys, several carets (Alt or Option click) and block selection (Alt or Option
  drag), and gains find and replace, go to line, folding, indent guides and a
  map of the code.
- [desktop] [web] The Visualizer Studio's editor suggests names as you type a
  preset, says what a name is when you point at it, shows a function's
  parameters and goes to where a name is declared (F12).
- [desktop] [web] The Visualizer Studio's language reference is a list of
  topics you can search, in place of one long page.
- [desktop] In the Media Library, Hide artwork from a panel's menu hides the
  artwork in that panel, including the grids of the covers layout, and
  right-clicking a panel's empty space brings it back.
- [desktop] In the Media Library, drag a box with the mouse to select tracks,
  covers, artists or albums (with Ctrl or Cmd to add to them), and click empty
  space in a list to clear its selection.
- [desktop] In the Media Library, the album panel stays when an artist has only
  one album.

### [ios]

- [ios] Music goes on after a call or a notification ends: the player resumes
  it when iOS says the interruption is over. The music stayed paused after it
  before: the player looked for the go-ahead at the start of the interruption,
  and iOS only gives it at the end.

### [linux]

- [linux] Fixed an error when the app closed while a track's cover was still
  being published to the media session that GNOME, KDE and the media keys
  use: the session now stays quiet once disposed, instead of signaling on a
  connection it has closed.
- [linux] [windows] Amped is offered when you put in an audio CD: Windows lists
  it in AutoPlay, and Linux desktops list it among the programs for the disc.
  Picking it plays the CD. macOS has no such setting for a program to join; a
  disc there still appears in the library.

### [macos]

- [macos] The icon of a cursor file in Finder is sharp and shows the cursor
  itself, not a blurry copy on a white card, and an animated preview plays on
  a transparent background instead of a white one.
- [macos] The icon of a cursor file shows the cursor's content in Finder, not
  the empty margins of its canvas, so the cursor fills the icon.
- [macos] Quick Look previews of cursor files are sharp: a still cursor is
  cropped from the empty margins of its canvas and grown pixel for pixel, an
  animation is grown too, and the grid of a `.crs` scheme is drawn at full
  resolution, instead of one small image smoothed over the preview.
- [macos] The grid of a `.crs` cursor scheme shows the cursors it names: the
  preview and the icon could not read the cursor files beside the scheme and
  showed the scheme's text instead.
- [macos] An Xcursor file that holds more than one image of a size, like the
  animated cursors of some games, plays its images as an animation instead of
  only one.
- [macos] Quick Look previews more cursor files: an animated `.ani` plays as
  an animation instead of only its first frame, a `.crs` cursor scheme shows
  the cursors it names, and an Xcursor file without an extension previews
  like the others. Cursor files that used to preview blank or with wrong
  colors now render correctly.
- [macos] The player logs its output device and the system's media commands,
  and watches the device while a track plays, so an unexpected pause or a
  silence can be traced back to its source. The "output device stopped while
  playing" watch no longer reports a deliberate pause as a problem: the device
  stops by design while paused, and the watch called that stop a fault before.
- [macos] An animated Xcursor file previews at the speed its images name:
  each image's own delay sets how long it shows, and a tenth of a second
  stays for an image that names none. Every image showed for a tenth of a
  second before.
- [macos] The About panel has a Buy Me a Coffee button too: it opens the
  developer's page in the browser, as the About window's and the update
  dialog's button does.

### [mobile]

- [mobile] When a Samba or WebDAV share no longer accepts its password while
  Amped plays in the background, playback stops at that track and a notification
  asks you to sign in. Open Amped, sign in, and the track plays. Stop gives the
  question up, and a server that can't be reached then is said so.

### [web]

- [web] The Visualizer Studio's **Open in Amped** button no longer draws an
  overflow warning across its picture.

## 0.5.1

- [desktop] The artist and album panes of the Media Library show a small picture
  before each name when "Show music artwork in lists" is on, as the phone does.
  They showed none before.
- [desktop] Fixed a crash when the main window was trying to scroll the song
  title after another window closes.
- [desktop] The Media Library shows the small picture before each row when "Show
  music artwork in lists", "Show audiobook artwork in lists" or "Show podcast
  artwork in lists" is on, as the phone does. It did not show any before.
- [all] Podcasts have their own "Show podcast artwork in lists" option in
  Preferences > Media Library, next to the one for audiobooks and the one for
  music, and all three are listed before the sort options. Episodes and parts
  no longer show a picture on a phone unless their option is on.
- [all] Right-clicking a podcast, an audiobook or a TV show offers "View
  podcast information", "View audiobook information" or "View show
  information", and shows the whole podcast, book or show instead of one
  episode. A movie's menu says "View movie information".
- [all] The information window of a podcast, show, book, movie or episode
  shows its artwork instead of a cloud.
- [all] A download that is running shows a ring with its progress beside the
  item in the Media Library, and tapping it pauses the download or continues
  it. Paused downloads are kept, and continue after a restart.
- [all] A download that failed shows a warning icon. Tapping it says why and
  asks whether to try again; saying no removes it from the downloads.
- [mobile] The information sheet of a podcast or item looks like the app's other
  sheets, in its theme, instead of the skin's colors.
- [mobile] The menu of a podcast episode has icons for Download and View episode
  information.

## 0.5.0

- [all] A Plex source that presents as a Home user shows their name on its card
  in Media sources.
- [all] A podcast feed with no saved login loads instead of asking to sign in
  again: feeds have no sign-in.
- [all] A podcast's own cover shows next to its name in its source settings and
  in the list of sources.
- [all] A source that failed to load offers "Fix...", which opens its settings,
  instead of a Retry that changed nothing visible when the server was still
  unreachable.
- [all] A source that is being contacted says "Connecting..." in the Media
  Library instead of showing an empty list, and saving a source that had failed
  (a new password or address) reads it again at once. Before, it stayed empty,
  with no status, until the library was left and opened again. The status and
  any error are centered in the whole pane, and a source that failed for any
  reason but a refused login is tried again every 15 seconds.
- [all] Artists whose names differ only by capitalization, such as The xx and
  The XX, are now one artist in the Media Library, shown with the spelling that
  has the most tracks.
- [all] Classic skins show runic, CJK, Arabic, Hebrew, Thai and Indic text in
  the song ticker and other text, in the skin's own text colors, instead of
  blanks.
- [all] Each podcast has a switch for notifying about its new episodes.
- [all] Email addresses in podcast descriptions are links that open your mail
  app.
- [all] File Info shows where an item comes from: a local file, a media source
  such as Plex, an RSS feed or an internet stream.
- [all] Generate playlist is in the Media Library menu of tracks, albums and
  artists, on a long press, right click and with several selected. The result
  can be played, enqueued or saved as a playlist, and generated playlists now
  count featured artists, nearby years and your play history. On Plex, similar
  playlists use the server's own sonic similarity when it has analyzed the
  music.
- [all] In the Media Library, panes that sit side by side (artists and albums,
  authors and series) are stacked on a narrow screen.
- [all] Long-pressing or right-clicking podcast episodes, tracks of a media
  source and playlist items offers *View episode information* or *View item
  information*, which lists their details and source.
- [all] New Media Library preference **Ignore leading articles when sorting**
  (off by default): "The", "A" and "An" are skipped when sorting artists, albums
  and titles, so The xx sorts under X. With **Show articles at the end** on,
  artist, album and title names are listed as "XX, The" in the panels, track
  lists and covers.
- [all] Podcasts added by RSS or iTunes can delete an episode's download once it
  counts as listened to, once it has stopped playing: every deleted download
  waits in a queue if its file is playing, and the queue also runs at the next
  start. It is off unless you turn it on in the podcast's source settings. The
  source settings fade at the top and bottom instead of cutting off against the
  header.
- [all] Podcasts can download new episodes automatically and keep only the
  newest ones you choose. The setting is in the podcast's source settings,
  including when you add the podcast. There you can also delete a podcast's
  downloaded episodes, with how many there are and the space they use, and
  removing a podcast says what goes with it. It no longer talks about a saved
  sign-in, which podcasts don't have.
- [all] Skins show text in more scripts and black-and-white emoji, from bundled
  Noto fonts, when neither the skin nor the system has the character.
- [all] Songs and podcast episodes from remote sources can be downloaded for
  offline listening, one at a time or several at once, from the Media Library
  menu (right-click or long press). Downloaded items show a mark and play from
  the saved copy. Preferences > Media Library > Downloads lists them with the
  space they use and deletes them.
- [all] The Download entry of the Media Library menu says how many items it
  downloads and, when the source knows their sizes, how much space they take.
  The downloaded mark in a phone's rows sits above the length.
- [all] The Downloads screen shows the space the downloads use next to the space
  left, with a bar. Songs and episodes are listed apart, with cover art and, for
  episodes, how much was listened to (green once finished); a long list is
  grouped by podcast or album. Swipe an item away to delete it, or long-press to
  pick several (all, or only the listened ones) and delete the selection. On a
  phone, Preferences links to it with one row instead of two.
- [all] The empty panes of the Media Library (no sources, nothing in a source,
  nothing played) say so centered in the pane, in the panes' own text.
- [all] The item information screen is a card with the title, artist, album and
  length up top, and the source, server and address below, each with a copy
  button. Several items are pages to swipe through.
- [all] The Media Library can split featured collaborators in artist tags into
  their own artist entries.
- [all] The Media Library's sort preferences pick ascending or descending with a
  segmented control, in place of an "Ascending" checkbox.
- [all] The skin browser loads more skins as you scroll again, and stops the
  spinner at the end of the results or on an error.
- [all] With more than one source, the Media Library has an "All" source for
  music, podcasts and audiobooks that lists items several sources have once.
- [all] You can change the Plex Home user of a saved source from its edit
  screen, without removing the source and adding it again.
- [android] File Info can save tags and artwork in shared storage. The first
  save asks you to choose the folder containing the audio file.
- [desktop] Improves the preferences screen by adding clearer grouping. Every
  page now has the same header and the same layout as System Tray: options in
  one card, each with a short explanation, and dependent options set in.
- [desktop] Preferences pages are no wider than a readable column in a big
  window.
- [desktop] The **Skins** preferences page now shows the skin that is on, with a
  preview, its author, version and comments, and, for a modern skin, its options
  and color themes. Pick another skin under Installed.
- [desktop] The Playback preferences page is now **Audio**. It groups resuming
  podcasts and audiobooks (**Audiobooks and Podcasts**) with crossfade and the
  time display (**Playback**). Podcast and audiobook sorting stays in Media
  Library.
- [desktop] The star ratings in the Media Library's track list shrink to fit
  their column instead of being cut off at the right at a large text size.
- [desktop] Videos have their own **Resume videos automatically** setting, on by
  default. Before, videos followed the podcast and audiobook setting, so if you
  had turned that off, videos will now continue where you left off without
  asking until you turn the new setting off.
- [ios] "Allow access to your music" sits under the empty Library message
  instead of among the tabs. On Android, Add folder stays among the tabs.
- [ios] File Info is read-only: tags and embedded artwork can be viewed but not
  changed.
- [macos] Mouse cursor files (`.cur`, `.ani` and Xcursor) show a picture of the
  cursor as their icon in Finder.
- [macos] Quick Look previews mouse cursors: Windows `.cur` and `.ani` files and
  Xcursor files.
- [macos] Remote media sources no longer forget saved logins after you quit and
  reopen the app.
- [mobile] **All**, while selecting on the page of artists or albums, selects
  every artist or album.
- [mobile] *Show feature guide* moved from About to the main menu, above *About
  Amped*.
- [mobile] A saved playlist's tracks show the title with the artist under it,
  and have Add (the player's playlist) and Remove (the selected tracks) buttons
  in place of Enqueue All and Play All, which are on the list of playlists. Save
  is called Save queue, and says why when there is nothing to save. A rating
  shows above the length of a track. Add tracks opens a picker of the library's
  tracks (with search and sources) to tick and add, or the player's queue.
- [mobile] In the Media Library, the *All* button becomes *None* once every
  track listed is selected, and clears the selection.
- [mobile] Long-pressing an album shows its cover, title and artist at the top
  of the menu; the menus of the Media Library have icons.
- [mobile] Media Sources lists local and remote sources under their own
  headings, with **Add source** as a button floating at the bottom. The kinds to
  add are grouped the same way. Removing a folder asks first, and **Manage
  sources** opens straight on adding when there are no sources yet.
- [mobile] New playlist is named in a row at the top of the list instead of in a
  dialog: type over the usual name, press Done, or tap the cross to drop it.
- [mobile] On a wide screen, such as an unfolded foldable, Preferences shows the
  same sidebar as the desktop. Media Sources then holds the sources themselves,
  and **Add source** picks the kind in a sheet. Folding the device swaps that
  sheet for the add-source page, and unfolding swaps it back.
- [mobile] Playing or adding an item that more than one source has asks which
  source to use. A sheet lists each copy with its source's logo, its bitrate,
  sample rate and channels, and marks the best quality; it can keep your choice
  for the rest of that action.
- [mobile] Playlists can be rated: each row ends in five stars. Tap one to
  choose it (tap the rating again to clear it) or drag across them. Rate
  playlist is also in the long-press menu.
- [mobile] Preferences is one scrolling list of **Audio**, **Media Sources** and
  **Media Library**. A header at the top names the section you are in and hands
  over to the next as you scroll; tapping it lists the other sections to jump
  to. The longer groups (Music, Audiobooks and Podcasts) fold up, and content
  stays inside the safe area on folding phones.
- [mobile] Removing an RSS feed no longer says its saved sign-in is forgotten.
- [mobile] Renaming a playlist happens in its own row too, not in a dialog.
- [mobile] Saving a source that fails shows the reason in a message that can be
  dismissed, and the Save button is no longer pushed away from the edge.
- [mobile] The buttons under the Media Library's lists (Select, Enqueue All,
  Play All, and a playlist's Add tracks and Remove) are outlined with an icon
  and a name, as the playlist actions are, and sit to the left on one line that
  scrolls sideways when they do not fit, instead of being squeezed.
- [mobile] The Media Library fits a small window: the artists and albums panes
  stay side by side over the tracks, each a few rows tall, and in a short window
  the status and its buttons share one line. With Show album artwork in lists
  on, the artists pane shows an image before each artist and the albums pane a
  cover before each album.
- [mobile] The Media Library preferences explain Parse collaborators and Split
  on &, and the sort option that follows the Media Library's own order is now
  worded that way.
- [mobile] The Media Library's artist and album panes leave out their last count
  (tracks) on a touch screen, which stopped the text from overflowing.
- [mobile] The Media Library's lists can show album and audiobook artwork before
  each row; turn it on in the Media Library preferences.
- [mobile] The Media Library's menus have icons, and its Playlists tab works
  like the music: the playlists and the tracks of the one picked are two tabs,
  or side by side where there is room. Playlist tracks show their album cover
  and the logo of the server they are from.
- [mobile] The Media Library's status text has a line of its own above the
  buttons, which no longer crowd it out on a narrow screen.
- [mobile] The menu of a source in the Media Library is drawn like the main
  menu, and its heading shows the server's logo, name, kind, address, user and
  the reason it failed.
- [mobile] The most played lists show the artwork, with the track and artist on
  separate lines.
- [mobile] The Playlists page of the Media Library keeps New, Save queue and
  Import as labeled buttons under the list of playlists. Enqueue and Play moved
  to the tracks of the picked playlist, in one row with Add tracks and Remove,
  under a line of their own for the track count, so picking a playlist no longer
  sends you back to the list to play it.
- [mobile] With several tracks selected, the Details sheet pages through them,
  one after another, and the selection bar counts the artists or albums picked
  on their pages, not only tracks.

## 0.4.1

- [macos] The downloadable build opens again. It was signed without a team yet
  asked for the keychain entitlement, so macOS refused to launch it. Saved
  logins use the login keychain when the Data Protection one isn't available.

## 0.4.0

- [linux] On GNOME, where a click on the tray icon opens the menu, the
  mini-player is in the tray menu: the track, play or pause, previous, next,
  shuffle and repeat.
- [desktop] Preferences shows a picture beside each page in its list, and the
  Media Sources page lays out the kinds of source in even rows, with the local
  folder looking like the others and no line about "no remote sources" when
  there are none.
- [linux] The Preferences window and the other windows can be maximized again,
  the tray menu's Windows list shows which windows are open, and the windows
  other than the main one are grouped with it in the dock instead of getting an
  icon of their own.
- [all] When a media server refuses a request without saying why, Amped now says
  which request it was and what usually causes it, such as a wrong address or a
  reverse proxy, instead of a bare "HTTP 400". A server's own error page is read
  for its words too.
- [macos] The About window has a Report a bug button again.
- [all] A source whose sign-in was refused now has a "Sign in again" button in the
  Media Library on the desktop too, and it opens the same form on both: a Plex
  source signs in again in the browser and can present as a Plex Home user, with
  their PIN. The form now shows the server's own message when it cannot connect,
  not the same message behind a prefix, and Plex, Jellyfin, Navidrome,
  Audiobookshelf and podcast servers' own explanations of a refusal or failure
  are shown instead of a bare "HTTP 500".
- [desktop] Opening Preferences no longer keeps a processor core busy while Amped
  plays, and the playlist time that a modern skin shows no longer slows Amped
  down on a long playlist.
- [desktop] Preferences has a new System Tray page. With the tray on, closing the
  main window hides Amped to the tray and keeps playing, and the tray menu or a
  click on its icon brings it back. With the tray off, closing the main window
  quits. On macOS you can also hide the Dock icon. Turning the tray off shows
  the windows again.
- [desktop] The Notifications, Video, Playback, Updates and Media Library pages in
  Preferences have a new look: icons for each page and section, and options
  that sit in outlined boxes with a short explanation under each.
- [desktop] The tray menu now starts with a mini-player: the track that is
  playing, how far along it is, and Pause, Previous, Next, Shuffle and Repeat.
  On macOS it is a card in the menu with the cover, a progress bar and one row
  of buttons; on Windows and Linux, clicking the tray icon opens it in a small
  window beside the icon, and right-clicking opens the menu. Each part can be
  turned off in the preferences.
- [mobile] Remote sources can now refresh automatically in the background, even
  when Amped isn't open, about every 15 minutes by default. (The system decides
  the exact time, and iPhones often wait longer.)
- [all] Each remote source now has separate switches to refresh at startup and
  while Amped is running; the interval, which can now also be 12 hours or a day,
  shows when refreshing while running is on.
- [mobile] The equalizer presets menu is now sorted by name, with the presets
  that come with the app first and the ones you saved under their own Custom
  heading. Each preset also shows a small picture of its curve.
- [mobile] Skins now has tabs you can swipe between.
- [mobile] The skin browser has a search bar and a sort button floating at the
  bottom, a Download and use button on each skin's preview, and tapping the
  preview picture opens it full screen.
- [all] The online skin browser now gets its skins from the Internet Archive's
  collection and has a Sort button: most downloaded, newest or random. The
  collection has no details about what a skin includes, so there are no
  filters yet.
- [all] The skin browser's source line links to archive.org and now says the
  skins are third-party content, provided as is.

## 0.3.0

- [desktop] The Help menu now has Report a bug, which opens a new issue with
  the latest log lines filled in and tells you the whole log is on your
  clipboard.
- [all] Skins now show accented letters, Greek, Cyrillic and more punctuation
  in titles instead of blanks, in the colors of the skin's own text. Modern
  skins also show Chinese, Japanese, Korean, Arabic, Hebrew, Thai and Indic
  text in their bitmap-font displays, in the system's font and, for Arabic and
  Hebrew, joined and read right to left.
- [all] The balance slider is now a playback speed slider, with speeds of 0.5x,
  1x, 1.2x, 1.5x, 1.7x, 2x and 3x. It starts at 1x, snaps to those speeds as
  you drag, and double-tapping it goes back to 1x. The pitch stays the same at
  any speed. In the Equalizer window, the left and right arrow keys step through
  the speeds.
- [mobile] The feature guide has a new last step that points out the speed
  slider. If you have already been through the guide, you are shown only that
  step.
- [mobile] The feature guide now remembers which steps you have seen, so after
  an update it shows only the steps that are new. Skipping it counts the
  steps still to come as seen.
- [mobile] The About screen has a new "Show feature guide" entry that plays the
  whole guide again.
- [all] Podcast episodes and audiobooks now continue where you left off without
  asking. A new **Resume podcasts and audiobooks automatically** setting in
  Preferences turns it off, which brings the question back.
- [all] Right-click the headings of the Media Library to hide or
  show its columns. The choice is remembered.
- [all] Podcasts and audiobooks have an **Episodes only** / **Parts only**
  layout: one list, each row with the picture of its podcast or book, rounded
  at the corners. A phone starts with it, as the panels of the audiobook
  layout were no use on a small screen.
- [desktop] In Preferences, **Media Sources** is now under **Media Library**.
  It lists your folders too: add one with **Local Folder**. A source is removed
  with the red button in its settings, which asks first, and no longer from its
  row in the list (on a phone or tablet too).
- [desktop] **Preferences > Media Library** sets how the library sorts and
  filters movies, shows, music, podcasts and audiobooks, and the library
  follows at once.
- [desktop] The Media Library's rows are taller, and its sources are spaced
  like those on a tablet, with their icons in line.
- [all] The Media Library's top bar is taller, with the layout
  buttons before the search bar, which now has a magnifier and a clear button,
  and sort and filter are icon buttons that open a menu. Buttons have slightly
  rounded corners.
- [all] The Media Library's **Enqueue** and **Play** buttons say what they act
  on: **All**, or **Selected** once tracks are selected. On a computer
  they are larger too.
- [desktop] The Media Library's sources are wider to begin with, and have
  icons: a logo for each remote source, and an icon for each section.
- [all] Dates in the Media Library follow the device's language and format, and
  a podcast episode's published date includes the time.
- [mobile] A podcast episode's row shows when it was published, with the time,
  and its length at the right; the percentage played is gone, as the shading
  shows it.
- [mobile] In the Media Library, each podcast episode and audiobook part is shaded
  from the left as far as it was played.
- [mobile] In the Media Library's View sheet, **Hide listened to** is now a row
  with a switch, and an arrow across from **Sort by** reverses the sort.
- [mobile] Pull the Media Library down to refresh any source; the Refresh button
  is gone. A bar (and a spinner, while the list is empty) shows a source being
  loaded.
- [all] The back and forward skip buttons now jump 10 seconds instead of 15.
- [all] The Equalizer has a new **Spoken Word** preset for audiobooks and
  podcasts: it softens rumble and hiss and lifts the range that makes speech
  clear. AUTO picks it for tracks tagged Audiobook, Podcast or Speech.
- [android] Amped now asks for permission to read your music again when a track
  won't play because it was refused or taken back, and when it starts with
  folders already in the Media Library, instead of failing with "permission
  denied". If you refuse, it tells you where to change it.
- [macos] When a track won't play because macOS refused Amped access to its
  folder, Amped now says so and where to allow it, instead of skipping through
  the playlist.

## 0.2.1

- [all] The Equalizer's AUTO now picks a preset by genre for the tracks of
  remote sources, as it does for files.
- [mobile] The Equalizer's AUTO now picks a preset by genre for the songs of the
  phone's music library, as it does for files.
- [mobile] The Equalizer's preset list now shows a checkmark by the preset in
  use.
- [mobile] MISC > File info now opens the info page at once instead of a
  sheet with one item. With several tracks picked, the title shows which one
  you are on ("2 of 5"), and Next goes on to the following track. A stream or
  library track's details are a page too, now with its album artwork.
- [mobile] Tapping the fullscreen visualizer now fades in playback controls:
  previous and next track, back and forward 15 seconds, play/pause and exit
  fullscreen. They fade out again after a few seconds or another tap.
- [mobile] The volume slider now matches the phone's volume: it moves with the
  volume buttons, and dragging it changes the phone's volume.
- [mobile] When a remote source can't load because its login was lost or
  refused, the Media Library now offers Sign in again instead of a Retry that
  could not work. Plex and SoundCloud sign in again in the browser; the others
  ask for the password, token or client secret.
- [mobile] It is now easier to tap to close windows, and to open the main
  menu and shade the main window from its title bar.

## 0.2.0

- [mobile] On tablets, the playlist, Media Library and visualizer can be
  widened across the column beside them without pushing it away, as long as
  that column has nothing at the same height.
- [mobile] The Media Library is easier to use on phones and tablets.
- [mobile] Adding or editing a media source no longer shows two back buttons;
  the page's own steps back from a form to the kinds, and from there out.
- [all] The Media Library has a new layout, now the default for music: pick an
  artist to list their albums, then an album to list its tracks. An artist with
  one album goes straight to the tracks. Layouts you chose before are kept.
- [all] Fixed a track sometimes playing on, out of reach of Stop, when another
  track was started or the track was stopped while it was still loading.
- [mobile] Tapping Previous or Next twice in quick succession in the main
  window now skips 15 seconds back or forward instead of changing the track.
  A single tap waits a moment to be sure it isn't the first of two.
- [macos] Switched to the Data Protection keychain on macOS to resolve issues
  with re-authentication prompts on repeated app launches. This requires the
  `keychain-access-groups` entitlement to be present in the application's
  entitlements files.
- [macos] When hiding the application in macOS, the application would
  immediately re-activate.
- [web] The website's Visualizer Studio is rebuilt with the same code as the
  app's.
- [desktop] The Visualizer Studio is now part of the app. **Launch
  Visualization Studio**, in the Visualizer settings, opens it in a window of
  its own, with a tab for each preset you're editing.
- [desktop] Preferences and the app's other windows now share the website's
  look, with colors taken from the skin.
- [web] The studio's new **Open in Amped** button opens the preset in the app's
  studio. When Amped doesn't answer, it says so and points to the download.

## 0.1.7

- [mobile] On phones and tablets, you can now drag the bottom edge of the
  Visualizer to resize it. Until you do, it fills the space left below it when
  the playlist editor is shaded or closed.
- [all] With the visualizer's **Random** button on, it now picks another
  visualization each time the track changes.
- [all] Choosing another visualization no longer leaves fullscreen.
- [mobile] On phones and tablets, you can now import visualizer preset files
  (`.ampvis`, `.avz` and `.aviz`) from the visualizer's **Options** menu, and
  share the ones you've added.
- [mobile] On phones and tablets, opening one of those files from another app
  can now add it to Amped. On iPhone and iPad those files have the waveform
  icon, as on computers. On Android, which can't always tell what such a file
  is, Amped may also be offered for other files of unknown types.
- [mobile] On phones and tablets, opening an `.m3u`, `.m3u8` or `.pls` playlist
  from another app now imports it into Amped and plays it. On iPhone and iPad,
  playlist files use the same icon as on computers where the system lets an app
  choose it. A playlist opened this way can play web addresses and files Amped
  already has, not files that were stored beside it.
- [all] Playlists now keep the titles of entries with no known length, such as
  radio stations, when you save or export them, and after you restart Amped.
- [all] Preset settings that read "Colour" now read "Color".
- [mobile] On phones and tablets, the list of visualizers is now sorted by
  name, with the built-in ones first. Once you've added one of your own, it's
  split into **Built-in** and **Custom** categories, which you can fold away.
- [all] The visualizer's **Previous** and **Next** buttons now go through the
  visualizers with the built-in ones first, each group by name.
- [mobile] On phones and tablets, every menu that slides up now has a handle at
  the top. Drag it down or tap it to close the menu, even one that fills the
  screen.
- [mobile] On phones and tablets, **Fullscreen** and **Random** in that menu
  now have icons.
- [mobile] On phones and tablets, the list of visualizers now shows each one's
  author and description, where its preset gives them, and has a cog for each,
  and a share button for the ones you've added.
- [mobile] On phones and tablets, that cog opens a page with the visualizer's
  author and description, and its settings, which you can now change there.
  **Show song title** is now among them, instead of in the **Options** menu.
- [mobile] On phones and tablets, you can now remove a visualizer you've added,
  with **Remove preset...** at the bottom of its page. Amped asks first. If it
  was the one showing, the next in the list takes its place.
- [mobile] In split screen, and other views about as wide as they are tall, the
  windows now fill the width in one column, which scrolls. Before, they could
  stand in two columns at half the size.
- [mobile] On tablets, and on phones held sideways, you can now widen resizable
  windows to two columns.
- [mobile] On phones and tablets, the first-run guide now has its own step on
  resizing windows, which shows where to touch and drag.
- [desktop] On computers, **Preferences > Visualization** is now **Preferences >
  Visualizers**: the visualizers on the left, by name, and beside them the
  selected one running, its name, author and description, and its settings. Once
  you have visualizers of your own, they're listed under **Custom**, after
  Amped's under **Built-in**, and you can collapse either group. A check mark
  shows which one is in use. Selecting another, or changing settings, only
  changes the preview until you press **Apply**, which takes the place of the
  **Start** button.
- [desktop] The separate **Configure Visualization** window is gone, now that
  settings are in Preferences. <kbd>Alt+K</kbd> opens them there, and the
  **Select plug-in...** menu item is now **Visualizers...**.
- [desktop] **Copy** makes your own version of a built-in visualizer, and
  **Edit...** opens it in the new **Visualizer Studio** window: its code beside
  the running picture, with errors shown at the line to fix, formatting, the
  settings and the language reference. Presets you've imported can be edited
  too.

## 0.1.6

- [desktop] On macOS, Windows and Linux, Amped can now download a new version
  to your Downloads folder and open it. It picks the file that suits your
  computer and how you installed Amped, and checks the download before opening
  it. You still finish installing it yourself.
- [desktop] On computers, **Preferences > Updates** lets you choose to **Update
  automatically**, **Only notify me** (the default) or **Don't check for
  updates**.
- [desktop] On computers, the window that announces a new version now formats
  its release notes, with lists, bold text and links, instead of showing the
  Markdown they're written in.
- [desktop] On computers, Amped now sends you to its website to download a new
  version yourself.
- [desktop] With the Amped Modern skin, **Playback Notifications** can be
  turned on again when the skin's own option is on **Never show**, as it is
  until you pick another.
- [macos] On macOS, your settings, skins and presets from 0.1.4 and earlier are
  now copied over. 0.1.5 left them behind. Anything you've set up since is
  kept.

## 0.1.5

- [web] You can write presets in your browser with the new **Visualizer
  Studio** on Amped's website: the code beside the running picture, with errors
  shown at the line to fix, formatting, and Amped's own presets to start from.
  It runs the same engine as the app, and nothing you open there is uploaded.
- [macos] [linux] Amped's app ID is now `com.ampedplayer.amped`. On macOS and
  Linux, your settings, skins and presets are copied over the first time you
  start this version. On Linux, sign in to your network shares and servers
  again. The Linux Flatpak installs as a new app, so remove the old one once
  you've started the new one.
- [mobile] On phones and tablets, the playlist editor's **MISC > FILE INF**
  button and a double tap on the song title now open File Info for files on the
  device, and show what is known of streams and library tracks. The File Info
  box fits a narrow screen. **Misc > Rebuild titles** rebuilds every title when
  no track is picked.
- [all] The playlist editor's small eject button now opens files.
- [mobile] On phones and tablets, each choice in the playlist editor's **Sort
  list** menu has an icon.
- [all] YouTube support has been removed, and with it the copy of yt-dlp that
  came with Amped. YouTube links in saved playlists stay in the list, but no
  longer play: Amped skips them, as it now does any link that answers with a
  web page.
- [desktop] You can now make and share visualizations as **presets**: short
  text files that run on every system Amped does. In the desktop app,
  **Preferences > Visualization** has **Import preset...**, **Export
  preset...** and **Remove preset...**, and you can drop a `.ampvis`, `.avz` or
  `.aviz` file onto Amped. A preset with a mistake isn't added, and Amped shows
  the line to fix. Export saves `.ampvis` unless you give the file one of the
  other two names.
- [desktop] On macOS, Windows and Linux, `.ampvis`, `.avz` and `.aviz` files
  each have their own file type, with a waveform icon, and open in Amped.
- [all] When a song starts, visualizations show its name near the bottom for a
  couple of seconds, without the playlist number or time, then melt the letters
  into the picture. A preset chooses the title's place, size and color.
- [all] Every visualization's options now have **Show song title**, which Amped
  remembers for each one. On phones and tablets it's in the visualizer's menu.
- [desktop] Changing the visualization while its options are open now updates
  the window, so changes are no longer lost.
- [all] Amped's visualizations are now all presets, with four new ones:
  **Shapeshifter**, a wave that keeps changing shape on moving currents;
  **Harbor Lights**, a spectrum analyzer as a waterfront at night, under an
  oscilloscope; **Sediment**, an analyzer whose past sinks beneath it; and
  **Long Exposure**, a rolling voiceprint in one or two channels. Each has its
  own settings, and these four show the song title. **Waveform**, a port of
  MilkDrop's classic warp motion and waves, and a few simpler ones come too.
- [all] The Tiny Fullscreen visualizations have been removed. If you had one
  selected, Amped shows **Shapeshifter** instead. If you had **Waveform**
  selected, it stays selected.
- [all] Visualizations now draw at 1080p at most. On a larger window or screen,
  the picture is scaled up, which keeps the heavier ones running smoothly.
- [all] Each release now includes its full source code as a `.tar.gz` file.
- [mobile] Releases now include an Android APK, and an unsigned IPA to sideload
  on iPhone and iPad. The website shows how to install each.
- [mobile] First version of Amped for iPhone, iPad and Android: the main
  window, equalizer and playlist editor, worked by touch. The main window's
  top-left menu button leads to everything else. Files, folders, URLs and
  playlist files are added, saved and opened from the playlist's own buttons.
- [mobile] On phones and tablets, a short guide on the first start points out
  that menu button, then shows how to move windows, resize the playlist and
  shade windows. It waits for any open dialog, can be skipped, and once
  finished or skipped doesn't come back. Screen readers can find the button and
  the guide.
- [mobile] On phones and tablets, the main window and equalizer take the shape
  the skin gives them (`region.txt`), so its see-through parts show what is
  behind.
- [mobile] On phones and tablets, the Media Library works like the desktop's:
  the same panels, layouts, columns, sorting, search, saved playlists and
  statistics, in the skin's library window. Tap to select, double-tap to play,
  press and hold for the menu, and use Select to pick several. On a phone each
  section of the library is a tab above it, with an icon, and the open tab's
  sources are below the tabs, each with its server's logo or an icon. A list of
  servers ends in "Add source...", and a press and hold on a server edits or
  removes it. On Android the list of folders ends in "Add folder...", and a
  press and hold on a folder removes it, leaving its files. Preferences has a
  "Media sources" section, where the device's music and the servers are
  managed.
- [mobile] On tablets, and phones on their side, pages, dialogs and messages
  stay a readable width in the middle of the screen.
- [mobile] A phone held upright stacks the windows in one column, which
  scrolls. Turned, or on a tablet, the windows stand in columns that scroll
  sideways; what a column has no room for moves on to the next. On tablets the
  windows stop at double size, over the glow of the app's icon.
- [mobile] On phones and tablets, touch and hold a window's title bar to drag
  the window somewhere else. The others spring out of its way, and a line shows
  where it would go.
- [mobile] On phones and tablets, drag the bottom-right corner of the playlist
  or Media Library to resize it: downward on a phone, down and to the right on
  a tablet. The playlist stays at least as tall as the main window, the Media
  Library at least twice as tall. The order, sizes and open windows are kept.
- [mobile] On phones and tablets, double-tap a title bar or use its button to
  shade a window. The equalizer and playlist can be closed too, and the
  playlist takes the free height. The main window has no minimize or close
  button.
- [mobile] On phones and tablets, the menu opens and closes the Album Art,
  visualizer and Media Library windows, as it does the equalizer and playlist.
  The visualizer can also run full screen, and its options button picks the
  preset. Adding presets and changing their settings needs the desktop app.
- [mobile] On phones and tablets, long-press a playlist track to start
  selecting, and tap more to add them. A second long press on a selected track
  opens its menu. To deselect them all, use Android's Back gesture or the
  **SEL** button.
- [mobile] On phones and tablets, add files, whole folders or addresses to the
  playlist, and save and open playlists.
- [mobile] On phones and tablets, the Media Library takes remote sources (Plex,
  Jellyfin, Subsonic/Navidrome, SoundCloud, Audiobookshelf and podcasts) and
  music on the device. iPhone and iPad list the Music library once you allow
  it. On Android, you add folders as sources. Both are kept up to date as they
  change.
- [mobile] On phones and tablets, you can rate tracks from one to five stars:
  long-press one in the Media Library, or a selected one in the playlist. The
  Media Library shows the stars and can list the best rated first. As on
  desktop, Navidrome (and other Subsonic servers), Plex and Jellyfin keep their
  own ratings.
- [mobile] On phones and tablets, music plays in the background, with the
  system's media controls and the cover.
- [mobile] On phones and tablets, Amped's own screens, such as Preferences,
  take their colors from the skin as the desktop app's own windows do.
- [mobile] On phones and tablets, skins can be classic or Bamp ones, from a
  file or from the online skin browser. Modern and Audacious skins need the
  desktop app. There is no video there.

## 0.1.4

- [desktop] Adding an archive full of skins, such as a download of one skin in
  several colors, now installs every skin in it and switches to the first. This
  works with the Add skins dialog and by dropping the file onto Amped, also
  when the archive holds further archives of skins.
- [desktop] In Preferences, <kbd>Tab</kbd> now goes from field to field, such
  as when adding a remote source. It no longer jumps to the page list in
  between.
- [desktop] You can now rate songs, videos and episodes from one to five stars,
  with **Rate** in the right-click menu of the playlist and the Media Library.
  The Media Library has a new **Rating** column that you can sort by.
- [desktop] Ratings of items on Navidrome (and other Subsonic servers), Plex
  and Jellyfin are read from the server and saved there. Jellyfin needs version
  10.9 or newer to save them. Amped keeps the ratings of everything else, such
  as local files and podcasts, in its own database; they aren't written into
  the files.
- [desktop] Modern skins that show or set ratings from their scripts now work
  with them.
- [desktop] If Amped doesn't finish starting, for example because it crashed,
  the next start uses the Amped Classic skin and asks whether to try your skin
  again. Your saved skin and settings are left as they were. If something is
  saved for that skin, you can also reset its settings before trying it again.
- [desktop] The window that announces an update now shows the notes of every
  version since yours, not only the newest.
- [desktop] Web addresses in those notes, such as the one that compares the
  changes on GitHub, can now be clicked.
- [desktop] That window now has a fixed size, wide enough for the notes' lines.
- [linux] Linux: in a Wayland session, such as Ubuntu's, windows can be moved
  and docked again, and skins should be drawn at the right size on scaled
  displays. Amped now runs through XWayland.
- [linux] Linux: Amped now follows fractional display scaling, such as KDE's
  150%, so skins and its other windows are no longer tiny.
- [desktop] Double-size skins are no longer unevenly pixelated at in-between
  display scaling, such as 150%.
- [desktop] Classic and modern skins no longer show thin lines between their
  pieces, such as around the playlist's frame, when drawn at in-between sizes
  like 150%.
- [linux] Linux: Amped keeps its icon in the launcher and dock after its first
  start. The AppImage's launcher entry now keeps working after you quit.
- [desktop] Closing the drawer that shows the visualization now stops it, also
  when it was already running before the drawer opened. It no longer moves to a
  window of its own.
- [desktop] Amped Modern: closing a detached visualizer's window now attaches
  it to the drawer again, as does starting with it detached and not running.
  Before, the visualizer could be left detached with no window, so it never
  showed in the drawer. A drawer left on the video with none playing switches
  back to the visualizer.
- [desktop] Amped Modern: the **Animate Video/Vis Drawer** check box in the
  config drawer now works. It had no effect, so the drawer opened without
  sliding. If you ticked it before, tick it again.

## 0.1.3

- [desktop] Tracks can be dragged from the Media Library onto the playlist when
  they're in separate windows. The window under the pointer is outlined, and
  letting go adds the tracks to the end of the playlist. Dropping on the main
  window adds them too, without replacing the playlist.
- [desktop] **Skin Browser...**, **Online Skin Browser...**, **Media Library
  Preferences...** and the visualization's **Select plug-in...** now open
  Preferences on their own page, also when it's already open. It's no longer
  closed and opened again, so what you were filling in is kept.
- [desktop] The Preferences window can no longer be made so small that its
  pages break. It also opens larger, so the skin list under **Skins >
  Installed** has room for the names.
- [desktop] With the Amped Classic skin, Preferences and the app's other
  windows now use the app icon's plum and mauve colors. So do the accents of
  skins that give no accent color, which could turn these windows pink.
- [desktop] Under **Skins > Installed**, the drop area now asks for a skin
  archive.
- [desktop] **Preferences > Remote sources** has a new look. Each source is a
  card showing its logo and kind, its address and whether it failed to load.
  **Add source** opens a list that says what each kind of source brings.
- [desktop] Removing a remote source now asks first.
- [desktop] The forms that add and edit a source keep **Cancel** and the save
  button in view, and the save button stays unavailable until the needed fields
  are filled in. Background refresh settings are tucked away until you open
  them, and <kbd>Esc</kbd> leaves the form.
- [linux] The tray icon can now appear when Amped is installed as a Flatpak.
- [desktop] The log now says whether the tray icon was set up, to help find out
  why it's missing on some systems.
- [desktop] In ClassicPro skins, opening the visualizer now makes a compact
  player taller so there is room for it, and the visualizer stays in the skin's
  own tab instead of also opening an invisible window.
- [desktop] The visualizer in ClassicPro skins' VIS tab no longer shows a black
  screen or a single large square.
- [desktop] In modern skins that draw their window with click-through artwork,
  such as ClassicPro's compact strip, clicking the artwork no longer goes
  through to the window behind.
- [desktop] ClassicPro skins' tabs now open their panels in a player that
  started as the compact strip. Before, only the highlighted tab changed.
- [desktop] The ClassicPro Widgets Manager now opens wide enough to read, and
  lists the widgets.
- [desktop] Modern skins' flat color images now show. This fixes skins whose
  beat visualizers, such as D-Reliction's, stayed blank.

## 0.1.2

- [desktop] In the Amped Modern skin, clicking the lightning bolt in the main
  window's bottom right corner now opens the About window, like the logo in a
  classic skin.
- [desktop] With a modern skin that has a panel about itself, like Amped
  Modern's animated credits, the About window shows it on a **Skin** tab.
- [desktop] The About window has a fixed size that fits everything in it.

## 0.1.1

- [desktop] Added a **Report a bug** button to the About window. It opens a new
  issue on the GitHub issue tracker with your Amped version, system and the
  latest log lines filled in, and puts the whole log on your clipboard to paste
  in. Nothing is sent until you submit the issue.
- [desktop] The About window links to the website,
  <https://www.amped-player.com/>.
- [web] The website now uses the Amped logo as its icon.
- [linux] Linux builds for arm64 (deb, rpm, AppImage and Flatpak), and the
  Flatpak shows its name, author and version in software centers.

## 0.1.0

- [desktop] The first release.
