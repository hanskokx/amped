#!/usr/bin/env python3
"""Writes the website's altstore.json, the source AltStore Classic installs and
updates Amped from, for the release in the website's release.json.

The version, build number, oldest iOS and permissions are read from the
release's IPA, which is downloaded for it: AltStore refuses an app whose
permissions differ from those its source lists. Anything that doesn't match
stops the deploy, so a good source is never replaced by a wrong one.

The format: https://faq.altstore.io/developers/make-a-source

    tool/release/altstore_source.py <release.json> <out-file>
"""
import hashlib
import io
import json
import plistlib
import re
import struct
import sys
import time
import urllib.request
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent.parent
SITE = "https://www.amped-player.com/"
BUNDLE_ID = "com.ampedplayer.amped"
TINT = "#8B4DFF"
SUBTITLE = "A music player that wears skins"
DESCRIPTION = """Crank it up.

Amped plays the music on your iPhone or iPad, and from your own servers and accounts: Plex, Jellyfin, Navidrome and Subsonic, Audiobookshelf, SoundCloud, network shares, internet radio and podcasts.

It wears classic skins, and has an equalizer, a playlist editor, album art and visualizers."""

# In website/web/images/altstore, in the order they are shown.
IPHONE = ["player", "collapsed-visualizer", "library", "album-art", "media-sources"]
IPAD = ["visualizer-large", "player", "album-art", "library"]

# The platform tags an entry starts with, as CHANGELOG.md describes them.
TAGS = re.compile(r"^(?:\[[a-z]+\] )+")
PHONE_TAGS = {"ios", "mobile"}

# Every signed app has these, and AltStore wants them left out.
IMPLIED = {"application-identifier", "com.apple.developer.team-identifier"}


class SourceError(Exception):
    pass


def ipa_asset(release):
    found = [a for a in release["assets"] if a["name"].endswith(".ipa")]
    if len(found) != 1:
        raise SourceError(f"Release {release['version']} has {len(found)} IPAs, not one.")
    return found[0]


def entitlements(binary):
    """The names of the entitlements a Mach-O file is signed with: none for an
    unsigned one."""
    if len(binary) < 32 or struct.unpack_from("<I", binary)[0] != 0xFEEDFACF:
        raise SourceError("The app's program is not a 64-bit Mach-O file.")
    commands = struct.unpack_from("<I", binary, 16)[0]
    at = 32
    for _ in range(commands):
        command, size = struct.unpack_from("<II", binary, at)
        if command == 0x1D:  # LC_CODE_SIGNATURE
            start = struct.unpack_from("<I", binary, at + 8)[0]
            for index in range(struct.unpack_from(">I", binary, start + 8)[0]):
                offset = struct.unpack_from(">I", binary, start + 16 + 8 * index)[0]
                magic, length = struct.unpack_from(">II", binary, start + offset)
                if magic == 0xFADE7171:  # The entitlements, as a property list.
                    blob = binary[start + offset + 8 : start + offset + length]
                    return set(plistlib.loads(blob))
        at += size
    return set()


def inspect(data):
    """The app's Info.plist, and the permissions of it and its extensions."""
    with zipfile.ZipFile(io.BytesIO(data)) as archive:
        bundles = [
            name.removesuffix("Info.plist")
            for name in archive.namelist()
            if re.fullmatch(r"Payload/[^/]+\.app/(PlugIns/[^/]+\.appex/)?Info\.plist", name)
        ]
        bundles.sort(key=len)
        if not bundles or bundles[0].count("/") != 2:
            raise SourceError("The IPA has no app in it.")
        app, rights, privacy = None, set(), {}
        for bundle in bundles:
            info = plistlib.loads(archive.read(bundle + "Info.plist"))
            app = app or info
            rights |= entitlements(archive.read(bundle + info["CFBundleExecutable"]))
            for key, value in info.items():
                if key.endswith("UsageDescription"):
                    privacy.setdefault(key, value)
    return app, {
        "entitlements": sorted(rights - IMPLIED),
        "privacy": dict(sorted(privacy.items())),
    }


def plain(text):
    """Without Markdown: AltStore shows the notes as they are."""
    text = re.sub(r"\[([^\]]*)\]\([^)]*\)", r"\1", text)
    text = re.sub(r"</?kbd>", "", text)
    return text.replace("**", "").replace("`", "")


def notes(release):
    """The release notes' entries for iPhone and iPad, those for phones first."""
    entries, inside = [], False
    for line in (release.get("body") or "").splitlines():
        if line.startswith("- "):
            entries.append(line[2:].strip())
            inside = True
        elif inside and line.startswith("  "):
            entries[-1] += " " + line.strip()
        else:
            inside = False
    kept = []
    for entry in entries:
        match = TAGS.match(entry)
        tags = set(re.findall(r"[a-z]+", match[0])) if match else set()
        if tags & (PHONE_TAGS | {"all"}):
            kept.append((not tags & PHONE_TAGS, plain(entry[match.end() :])))
    kept.sort(key=lambda item: item[0])  # A stable sort.
    if not kept:
        return f"Release notes: {release['notes']}"
    return "\n".join("• " + text for _, text in kept)


def screenshots(device, names, width, height):
    return [
        {
            "imageURL": f"{SITE}images/altstore/{device}-{name}.jpg",
            "width": width,
            "height": height,
        }
        for name in names
    ]


def source(release, data):
    """The source, for the release and the bytes of its IPA."""
    asset = ipa_asset(release)
    if len(data) != asset["size"]:
        raise SourceError(f"{asset['name']} is {len(data)} bytes, not {asset['size']}.")
    digest = hashlib.sha256(data).hexdigest()
    if asset["sha256"] and digest != asset["sha256"]:
        raise SourceError(f"{asset['name']} doesn't have the release's SHA-256.")
    info, permissions = inspect(data)
    for key, expected in (
        ("CFBundleIdentifier", BUNDLE_ID),
        ("CFBundleShortVersionString", release["version"]),
    ):
        if info[key] != expected:
            raise SourceError(f"{asset['name']} has {key} {info[key]}, not {expected}.")
    icon = f"{SITE}images/amped-square.png"
    return {
        "name": "Amped",
        "subtitle": SUBTITLE,
        "description": DESCRIPTION,
        "iconURL": icon,
        "website": SITE,
        "tintColor": TINT,
        "nsfw": False,
        "featuredApps": [BUNDLE_ID],
        "apps": [
            {
                "name": "Amped",
                "bundleIdentifier": BUNDLE_ID,
                "developerName": "Vilya Softworks",
                "subtitle": SUBTITLE,
                "localizedDescription": DESCRIPTION,
                "iconURL": icon,
                "tintColor": TINT,
                "category": "entertainment",
                "screenshots": {
                    "iphone": screenshots("iphone", IPHONE, 1320, 2868),
                    "ipad": screenshots("ipad", IPAD, 2064, 2752),
                },
                "versions": [
                    {
                        "version": info["CFBundleShortVersionString"],
                        "buildVersion": info["CFBundleVersion"],
                        "date": release["published"],
                        "localizedDescription": notes(release),
                        "downloadURL": asset["url"],
                        "size": asset["size"],
                        "minOSVersion": info["MinimumOSVersion"],
                    }
                ],
                "appPermissions": permissions,
            }
        ],
        "news": [],
    }


def pictures(made):
    app = made["apps"][0]
    shots = [shot for device in app["screenshots"].values() for shot in device]
    return [made["iconURL"], app["iconURL"], *(shot["imageURL"] for shot in shots)]


def download(url):
    for attempt in range(4):
        try:
            with urllib.request.urlopen(url, timeout=60) as response:
                return response.read()
        except OSError:
            if attempt == 3:
                raise
            time.sleep(2**attempt)


def main():
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    try:
        release = json.loads(Path(sys.argv[1]).read_text(encoding="utf-8"))
        made = source(release, download(ipa_asset(release)["url"]))
    except (SourceError, OSError) as error:
        sys.exit(f"::error::altstore.json: {error}")
    text = json.dumps(made, indent=2, ensure_ascii=False) + "\n"
    Path(sys.argv[2]).write_text(text, encoding="utf-8")
    print(text)


if __name__ == "__main__":
    main()
