# Casting from the phone

## Intent

The phone app sends what is playing to another device from its main menu:
**AirPlay** on iOS, **Cast** (Chromecast and FCast) on Android. Both go on
while the phone is locked.

## Goals

- iOS: Main menu → AirPlay opens the system's list of outputs. The sound that
  goes there is the app's own, so everything it plays, the queue and the lock
  screen controls work as they do on the phone's speaker.
- Android: Main menu → Cast lists the devices, filling in as they are found.
  While casting it names the device and offers Stop casting. Play, pause, skip,
  seek and volume, in the app and on the lock screen, control the device.

## Non-goals

- Chromecast and FCast on iOS. A speaker that takes only those is not
  reachable from an iPhone.
- Video (a phone plays none).
- Network share tracks on Android (a device cannot sign in to a share; desktop
  rule).
- A button on the player skins.

## Anti-goals

- Anything that keeps an iPhone awake while it plays nothing.
- Music suddenly coming out of the phone because a device dropped off.

## Approaches

Sending sound from an iPhone:

1. **AirPlay (picked).** The system routes the app's audio, so it plays
   locked with no workaround and no App Review risk. AirPlay devices only.
2. **Chromecast with silent audio.** Reaches Chromecasts while locked, but
   Apple may reject it (guideline 2.5.4).
3. **Chromecast with the screen kept on.** No review risk, but the lock button
   stops the queue.

## Design

### iOS: AirPlay

The main menu gains AirPlay, which opens the system's route picker
(`AVRoutePickerView`), shown by the runner's `AmpedDevicePlugin`. Nothing else
changes: the player does not know where its sound goes. Whether the audio
engine follows the route, and whether the audio session should ask for long
form audio, is checked on a device.

### Android: wiring

`MobileShell` owns a `VideoCastController` and a `CastPlayback`, and sets
`player.cast` and `player.castFollow` as `AmpedShell` does. `CastPlayback` and
the controller are reused, not copied.

### Android: menu

`MobileMenus.mainMenu` gains Cast. It opens a sheet of its own that follows the
controller (`showItems` with `changes` and `latest`). Opening it searches once;
Search again searches anew. `CastMenu.item` starts a search whenever it is
built with no devices, which in a live sheet would search forever, so it needs
a way not to. A failed cast shows in the sheet, and as a snack bar when the
sheet is closed. With nothing castable playing, the entry is disabled.

### Android: finding devices

Devices are found with NSD, passed to `ChromecastDiscoveryProvider` and
`FcastDiscoveryProvider` as their `mdnsLookup`. The desktop keeps
`multicast_dns`.

### Android: staying alive while locked

The playback service already stays in the foreground. From when a device is
being connected to until the cast ends, `amped_device` also holds a Wi-Fi lock
and a partial wake lock, so files keep being served with the screen off.

### Android: what differs from the desktop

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

Unit and widget tests with a fake cast service, fake discovery and a fake
platform channel: both menu entries, the Android wiring, the locks,
interruptions while casting, a dropped device. AirPlay needs a physical iPhone
and an AirPlay device; casting needs a physical Android phone and a cast
device.

## Docs

`docs/features.md` or `docs/app-layer.md` (whichever owns the phone's casting),
GLOSSARY.md, and a changelog entry for iOS and Android.

## Left to the builder

- Which discovery package (`nsd` or `bonsoir`) or own code in `amped_device`; it must
  give an IPv4 address and the TXT records (FCast needs `fp`).
- Class and file names, and the sheet's icon.
