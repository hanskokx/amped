# One design, and an Appearance setting

## Intent

Amped's own UI (Preferences, dialogs, both studios, the phone app) looks like
one product, and the user controls its colors. The studios' design is that look.

## Goals

- One design library, in `amped_shared_ui`. `amped_studio_ui` is gone, and the
  general-purpose Preferences widgets move there too.
- A **General** page, first in Preferences on desktop and phone:
  - **Theme:** System (default), Light or Dark.
  - **Tint:** swatches, Amped violet by default, plus **Match skin**, which
    follows the current skin and its color theme.
- Studios, Preferences and dialogs all follow both settings.
- Dark with violet is exactly the studios' current colors.
- Theme data goes through `arcane_framework`'s theme service.

## Non-goals

- Skinned windows (player, playlist, equalizer, Media Library, and the dialogs
  drawn in a skin's frame) and the tray's mini player keep drawing from the skin.
- The web visualizer studio stays dark violet.
- No free-form color picker for the tint.

## Approaches

1. **A palette theme extension (chosen).** Every color the studios name becomes
   a field of `AmpedPalette`, a `ThemeExtension`, read from the context. One
   `ampedThemeData(brightness, tint)` builds both themes. Mechanical edits in
   about 60 files, but nothing global and each window stays correct.
2. Make `AmpedColors` mutable statics swapped on change. Few edits, but const
   widgets and painters would not repaint, and the web studio and tests would
   share hidden state.
3. Theme only Preferences and dialogs. Rejected by the user.

## How tint works

The dark and light tables are written for violet. Another tint rotates the hue
of the violet-family colors by the difference, and drops the saturation for a
gray tint. Meaningful colors (error, success, warning, code syntax) stay put.
Accents are pushed lighter or darker until they read on the background. A skin
accent without a hue gives violet.
