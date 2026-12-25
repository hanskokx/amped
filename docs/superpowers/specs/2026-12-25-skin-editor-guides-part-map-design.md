# Rulers, guides and a part map in the skin studio's drawing editor

## Intent

A person can draw a skin from a blank canvas without guessing where things go,
and can line up what they draw.

## Goals

- Rulers along the top and left of a picture, in picture pixels.
- Guides dragged out of a ruler, moved with the move tool, removed by dragging
  them back off the picture.
- Snapping to guides while Cmd (Ctrl on Windows and Linux) is held: drawing,
  shapes, gradients, selecting and moving.
- A part map, switched per file: a named box for each part of a bitmap, and on a
  window background (`main`, `eqmain`, `pledit`) the places where the player
  draws buttons, sliders, the time, the song title and the like over it.
- Guides and the switches are kept per file in the studio project (`.ampskin`).

## Non-goals

- Guides or the map in exported skins (`.wsz`, `.wal`).
- Snapping to parts or to the grid, smart guides, guide locking or colors.
- Window places for modern skins: their XML cuts the parts, and those boxes are
  what the map shows.

## Approaches

1. **Draw rulers, guides and the map in the drawing editor, data from the
   sprite and layout tables (picked).** Fits how the editor paints today and
   cannot drift from what the preview draws.
2. A template layer in each picture, painted with the boxes. It would be erased,
   exported and edited like art: the opposite of what is asked.
3. Show places only in the Preview panel's window view. Nothing to draw on.

## Decisions

- Guides lie on pixel edges (0 to the picture's width or height).
- Snapping is off unless the key is held or View, Snap to guides is on.
- The part map replaces "Sprite outlines" in the View menu. It starts on, as
  the outlines do.
- View also has Rulers (Cmd or Ctrl+R), Guides (Cmd or Ctrl+;) and Clear
  guides.
- Places drawn over a window background come from `ClassicWindow.elements`,
  plus a short table in `amped_skin_project` for what the player draws in code.
  A test holds them against what the Preview panel draws.
- The playlist has no background bitmap: its places are marked on the frame
  pieces of `pledit` they are drawn over.
- A changed guide or map switch makes the file unsaved, as a changed layer does.

## Added while building

- Canvas size: width and height with a nine-point anchor, for any picture but a
  cursor; a new `.bmp` or `.png` asks for its size. XML rectangles are not
  rewritten.
- Shift and a click draws a straight line from the brush's last place.
