# Cast picker with volume in the row

## Intent

The list of cast devices works like the system's output picker: every device
has an icon for what it is, and dragging sideways across the one in use sets
its volume.

## Goals

- One list for choosing, switching and stopping, on Android and desktop.
- The volume of the device in use is set by dragging across its row.
- Connecting does not change how loud the device is.

## Non-goals

- iOS. It uses the system's AirPlay list, which takes no Chromecast or FCast
  devices.
- Volume on devices that are not in use, or playing on several at once.
- The desktop's Cast submenu: a native menu cannot hold a slider.

## Anti-goals

- A TV or speaker getting suddenly loud.
- A tap or a scroll of the list changing the volume.

## Approaches

1. **The row is the slider (picked).** The selected row's fill shows the level.
   Compact and like the system picker; the gesture has to be discovered.
2. **A slider under the selected row.** Easier to discover, takes more height.

## Design

### The list

`CastDeviceList` changes, so the phone's `CastSheet` and the drop-down over the
desktop's video both get it.

- The first row is **This phone** or **This computer**. It is selected when
  nothing is cast, and choosing it stops the cast. It replaces Stop casting.
- The other devices stay listed while casting. Choosing one moves the cast
  there, from the same position. If that fails, the track comes back here,
  paused on a phone.
- A device row shows its icon, name and protocol (Chromecast, FCast), and a
  check mark when selected. A device being connected to says so.
- Searching, no devices, Search again and the failure messages stay.
- The phone's sheet starts with the cover, title and artist of what plays.
- Opening the list searches, also while casting.

### Icons

By what the device is. A Chromecast says in its discovery record (`md`, `ca`)
whether it has a screen or is a group: TV, speaker or group. An FCast receiver
does not say, so it gets the FCast logo. This phone and This computer have
their own. `CastTarget` carries the protocol and the kind.

The mark is the logo's foreground without its blue background, in the color of
the other icons, keeping the opacities of its shapes. It follows FCast's
[trademark policy](https://docs.fcast.org/overview/trademark-policy/): in the
device list only, never as the app's icon, and the README says that Amped is
not affiliated with FUTO. The policy forbids changes that misrepresent the
brand and says nothing of recoloring; FUTO's Zulip is where to confirm it.

### The volume row

- A horizontal drag on the selected device's row changes the level by the
  distance dragged; it does not jump to the finger. A vertical drag scrolls the
  list.
- The row is filled to the level and shows the percentage. Text and icon stay
  readable on both sides of the fill.
- To assistive technology the row is a slider; the arrow keys move it by 5%.
- While connecting, the row has no fill.

### Volume behavior

- While casting, the player's volume is the device's volume: the row, the
  player's volume slider and mute show and set the same level.
- On connect, the player takes the level the device reports. Amped no longer
  sends its own.
- A change made on the device (its remote, another sender) shows in Amped.
- When the cast ends, the player's volume returns to what it was before.
- Android: the slider follows the system volume, so it takes the device's level
  on connect and gets its old level back at the end. The hardware buttons then
  work as they do now. The app's own changes to the system volume, which the
  phone rounds to its steps, are not sent back to the device.

### Controller

`VideoCastController` gains the device's level and follows the session's
`volumeStream`. A device can report its level before the controller listens, so
`CastSession` also keeps the last one reported.

## Constraints

- The sheet uses the app's theme; the drop-down over video stays dark.
- Strings are localized; layer and widget-method checks pass; coverage does not
  drop.

## Testing

Unit tests for the volume behavior and the device kinds with fake sessions, and
widget tests for the rows, the drag and the keys. Drag feel and reported levels
need a real Chromecast and FCast receiver.

## Docs

GLOSSARY.md, the document that owns casting, and a changelog entry for Android
and the desktop platforms.

## Left to the builder

Class names, the exact icons, row sizes and animation.
