# App stores

A **store copy** (see [GLOSSARY.md](../GLOSSARY.md)) was paid for at a store,
and that store updates it. It has no Buy Me a Coffee button and doesn't run the
built-in updater. Every other copy has both. Nothing about where a copy came
from is sent anywhere.

## How a copy is told apart

The app asks once, at start.

| Platform | A store copy when | Code |
|---|---|---|
| Android | Google Play installed it, or began the install | `fromStore` in `AmpedDevicePlugin.kt` |
| iOS | it carries no provisioning profile, as the App Store and TestFlight leave it | `fromStore` in `AmpedDevicePlugin.swift` |
| macOS | the app holds a Mac App Store receipt (`Contents/_MASReceipt/receipt`) | `lib/src/app/store_copy.dart` |
| Windows | it is an MSIX package whose origin is the Store | `lib/src/app/store_copy.dart` |
| Linux | never | |

On a phone the answer comes over the `amped/device` channel
(`MobileShell.loadInstallSource`), and no answer counts as a store copy. From
it follow `offersCoffee`, `MobileShell.startUpdates` or `AmpedShell`'s start of
the updater, and whether Preferences' General page
shows the update settings.

A simulator build has no provisioning profile, so it counts as a store copy. To
see the other side, add a file named `embedded.mobileprovision` to a copy of the
built `.app` and sign it again ad hoc.

## What differs in the builds

Android alone needs two builds. The APK on GitHub installs its own updates,
which takes `REQUEST_INSTALL_PACKAGES`, and Google Play restricts that
permission. `android/app/build.gradle.kts` adds
`android/app/src/sideload/AndroidManifest.xml` to every release build except an
app bundle. The Release workflow builds the APK for GitHub and the bundle for
Google Play.

`tool/release/play_notes.py` leaves out of Play's release notes the sentences
about copies from elsewhere and about Buy Me a Coffee.

## AltStore

AltStore Classic installs the unsigned IPA of the GitHub release, signed with
the user's own Apple account. Such a copy carries a provisioning profile, so it
is not a store copy: it has the Buy Me a Coffee button and looks for updates
itself, beside AltStore.

AltStore reads Amped's **source**, <https://www.amped-player.com/altstore.json>.
`tool/release/altstore_source.py` writes it on every deploy of the website,
which each release ends with, for the latest release that isn't a pre-release.
It reads the version, build number, oldest iOS, entitlements and privacy
descriptions from the IPA, as AltStore refuses an app whose permissions differ
from those listed. A release without an IPA, or with one that doesn't match,
stops the deploy.

The name, description and list of screenshots are in the script, and the
screenshots in `website/web/images/altstore`. One of another size needs its
width and height changed in the script.

AltStore PAL, for the EU, Japan and Brazil, is not supported: it takes a paid
Apple developer account and Apple's notarization.

## Adding a store

### Mac App Store

Detection is in place. Still to do:

- A build signed and sandboxed for the store; the Release workflow makes only
  the disk image. Check what the sandbox takes away before submitting.
- Saving a list writes an `.amped-tmp` file beside it first (`PlaylistFile.write`),
  which a sandbox may not allow for a path the user picked.
- Try a TestFlight build: no Buy Me a Coffee button in the menu or Preferences,
  no update settings, no update check.
- Read Apple's current review rules on self-updating and outside payments. The
  updater's code ships in the app, switched off.

### Microsoft Store

Detection is in place for an **MSIX** package only. The Store also lists plain
`.exe` and `.msi` installers: a copy from one of those is not told apart, so it
would show the button and update itself.

- Package the app as MSIX; the Release workflow makes only the setup program.
- Check detection with an install from the Store (a private listing works). The
  value `_originStore` in `store_copy.dart` has not been tried against a real
  Store package.
- Installed any other way, an MSIX package counts as a copy from elsewhere.

### Another Android store (Amazon, Samsung and others)

Nothing detects these: their copies show the button and check for updates.

- Add the store's installer package name beside `PLAY_STORE` in
  `AmpedDevicePlugin.kt`.
- Give its build a manifest without `REQUEST_INSTALL_PACKAGES`. An APK made for
  a store gets the permission as things stand, since only bundles leave it out.

### A Linux store (Flathub, Snap Store)

Nothing detects these, and a Flatpak updates itself from GitHub releases. Teach
`isStoreCopy` to know the store's copy before publishing there, and decide
whether a free store counts as one for the coffee button.

### For any store

- Name it in the privacy policy (`website/lib/legal.dart`, "When Amped goes
  online"), which lists the stores whose copies don't check for updates.
- Add it to the table above and to the glossary's **Store copy**.
- Add a test beside `test/store_copy_test.dart`.
