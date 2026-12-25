# Casting from the phone

## Intent

The phone app gets a **Cast** entry in its main menu, which sends what is
playing to a Chromecast or FCast device on the local network. Casting goes on
while the phone is locked: the queue advances and files on the phone keep being
served.

## Goals

- Main menu → Cast lists the devices, filling in as they are found. While
  casting it names the device and offers Stop casting.
- Play, pause, skip, seek and volume in the app, and play, pause, skip and seek
  on the lock screen, control the device.
- Everything the desktop can cast from the sound it plays: files on the phone,
  Music library songs on iOS, media server tracks, podcasts and radio stations.

## Non-goals

- Video (a phone plays none), AirPlay (the system offers it already), network
  share tracks (a device cannot sign in to a share; desktop rule).
- A cast button on the player skins.

## Anti-goals

- Silent audio playing at any time other than during a cast.
- Music suddenly coming out of the phone because a device dropped off.

## Approaches

Staying alive while locked:

1. **Keep the screen on while casting.** No review risk, more battery use, and
   the lock button still breaks it.
2. **Silent audio on iOS during a cast (picked).** Works locked. Apple may
   reject it in App Store review (guideline 2.5.4, background audio used to
   stay alive). The risk is accepted.
3. **Nothing special.** Casting stalls soon after the screen locks.

Option 2 sits behind one class, so it can be swapped for option 1 if review
rejects it.

## Design

### Wiring

`MobileShell` owns a `VideoCastController` and a `CastPlayback`, and sets
`player.cast` and `player.castFollow` as `AmpedShell` does. `CastPlayback` and
the controller are reused, not copied. A Music library song resolves to its
exported file, which is what gets served.

### Menu

`MobileMenus.mainMenu` gains Cast. It opens a sheet of its own that follows the
controller (`showItems` with `changes` and `latest`). Opening it searches once;
Search again searches anew. `CastMenu.item` starts a search whenever it is
built with no devices, which in a live sheet would search forever, so it needs
a way not to. A failed cast shows in the sheet, and as a snack bar when the
sheet is closed. With nothing castable playing, the entry is disabled.

### Finding devices

On phones, devices are found with the system's service discovery (Bonjour on
iOS, NSD on Android), passed to `ChromecastDiscoveryProvider` and
`FcastDiscoveryProvider` as their `mdnsLookup`. The desktop keeps
`multicast_dns`. iOS blocks raw multicast without an entitlement Apple has to
grant; system discovery needs only `NSBonjourServices`
(`_googlecast._tcp`, `_fcast._tcp`) in `Info.plist`. The local network usage
text there gains casting.

### Staying alive while locked

One class in the mobile app watches the controller and holds what keeps the
app running from when a device is being connected to until the cast ends,
paused casts included:

- iOS: a looping silent sound, played by the runner's `AmpedDevicePlugin`,
  apart from the audio engine. It starts again after an interruption.
- Android: the playback service already stays in the foreground. A Wi-Fi lock
  and a partial wake lock, held by `amped_device`, keep files being served with
  the screen off.

### What differs from the desktop

- A phone call, another app's sound or unplugged headphones do not pause a
  cast (`MobileAudioFocus`).
- Stop casting goes on playing on the phone, as on the desktop. A device that
  disconnects or stops by itself leaves the phone **paused** at that position.
- The volume slider and buttons set the device's volume while the app is on
  screen. Whether the buttons reach it while locked is to be found out on a
  device; if they don't, that is a documented limit.

## Constraints

- `lib/src/mobile` must keep passing the layer, localization and widget-method
  checks, and coverage must not drop.
- A share's login and a server's secret are handled as on the desktop.

## Testing

Unit and widget tests with a fake cast service and fake discovery: the menu
sheet, the wiring, the keep-alive starting and stopping, interruptions while
casting, a dropped device. Real casting and the locked phone need a physical
iPhone and Android phone with a cast device; neither simulator proves them.

## Docs

`docs/features.md` or `docs/app-layer.md` (whichever owns the phone's casting),
`docs/stores.md` (the review risk), GLOSSARY.md, and a changelog entry for iOS
and Android.

## Left to the builder

- Which discovery package (`nsd` or `bonsoir`) or own platform code; it must
  give an IPv4 address and the TXT records (FCast needs `fp`).
- Class and file names, and the sheet's icon.
