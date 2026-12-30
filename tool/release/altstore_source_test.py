#!/usr/bin/env python3
"""Tests of altstore_source.py: python3 tool/release/altstore_source_test.py"""
import hashlib
import io
import json
import plistlib
import struct
import unittest
import zipfile

import altstore_source
from altstore_source import BUNDLE_ID, SourceError

INFO = {
    "CFBundleIdentifier": BUNDLE_ID,
    "CFBundleExecutable": "Runner",
    "CFBundleShortVersionString": "0.9.0",
    "CFBundleVersion": "57",
    "MinimumOSVersion": "15.0",
    "NSAppleMusicUsageDescription": "Lists your songs.",
}

BODY = """### [all]

- [all] Presets are `.ampvis` files only. Rename one
  to use it.

### [android]

- [android] Widgets.

### [desktop]

- [desktop] [ios] Shared by two.

### [mobile]

- [mobile] Play **video** files.

## What's Changed
* feat: something by @someone in https://github.com/x/y/pull/1
"""


def signed(entitlements):
    """A 64-bit Mach-O file with nothing in it but its entitlements."""
    data = plistlib.dumps(entitlements)
    blob = struct.pack(">II", 0xFADE7171, len(data) + 8) + data
    signature = struct.pack(">IIIII", 0xFADE0CC0, 20 + len(blob), 1, 5, 20) + blob
    header = struct.pack("<8I", 0xFEEDFACF, 0x0100000C, 0, 2, 1, 16, 0, 0)
    return header + struct.pack("<4I", 0x1D, 16, 48, len(signature)) + signature


UNSIGNED = struct.pack("<8I", 0xFEEDFACF, 0x0100000C, 0, 2, 0, 0, 0, 0)


def ipa(info=INFO, binary=UNSIGNED, extra=()):
    file = io.BytesIO()
    with zipfile.ZipFile(file, "w") as archive:
        archive.writestr("Payload/Runner.app/Info.plist", plistlib.dumps(info))
        archive.writestr("Payload/Runner.app/Runner", binary)
        # A framework's Info.plist is not the app's.
        archive.writestr(
            "Payload/Runner.app/Frameworks/A.framework/Info.plist",
            plistlib.dumps({"NSCameraUsageDescription": "No"}),
        )
        for name, data in extra:
            archive.writestr(name, data)
    return file.getvalue()


def release(data, **changes):
    asset = {
        "name": "Amped-0.9.0-ios-arm64-unsigned.ipa",
        "url": "https://example.com/Amped.ipa",
        "size": len(data),
        "sha256": hashlib.sha256(data).hexdigest(),
    }
    return {
        "version": "0.9.0",
        "published": "2027-01-05T12:00:00Z",
        "notes": "https://example.com/v0.9.0",
        "body": BODY,
        "assets": [{"name": "Amped.dmg"}, {**asset, **changes}],
    }


class SourceTest(unittest.TestCase):
    def make(self, data, **changes):
        return altstore_source.source(release(data, **changes), data)

    def test_describes_the_released_app(self):
        data = ipa()
        app = self.make(data)["apps"][0]
        self.assertEqual(app["bundleIdentifier"], BUNDLE_ID)
        self.assertEqual(
            app["appPermissions"],
            {
                "entitlements": [],
                "privacy": {"NSAppleMusicUsageDescription": "Lists your songs."},
            },
        )
        version = app["versions"][0]
        self.assertEqual(version["version"], "0.9.0")
        self.assertEqual(version["buildVersion"], "57")
        self.assertEqual(version["minOSVersion"], "15.0")
        self.assertEqual(version["date"], "2027-01-05T12:00:00Z")
        self.assertEqual(version["size"], len(data))
        self.assertEqual(version["downloadURL"], "https://example.com/Amped.ipa")

    def test_notes_are_plain_and_for_ios(self):
        self.assertEqual(
            altstore_source.notes(release(b"")),
            "• Shared by two.\n"
            "• Play video files.\n"
            "• Presets are .ampvis files only. Rename one to use it.",
        )

    def test_notes_link_to_the_release_when_none_are_for_ios(self):
        self.assertEqual(
            altstore_source.notes({"body": "", "notes": "https://example.com/n"}),
            "Release notes: https://example.com/n",
        )

    def test_lists_entitlements_and_those_of_extensions(self):
        data = ipa(
            binary=signed(
                {
                    "application-identifier": "TEAM.app",
                    "com.apple.developer.team-identifier": "TEAM",
                    "com.apple.developer.siri": True,
                }
            ),
            extra=[
                (
                    "Payload/Runner.app/PlugIns/W.appex/Info.plist",
                    plistlib.dumps(
                        {"CFBundleExecutable": "W", "NSCameraUsageDescription": "Scans."}
                    ),
                ),
                (
                    "Payload/Runner.app/PlugIns/W.appex/W",
                    signed({"com.apple.security.application-groups": ["group.a"]}),
                ),
            ],
        )
        permissions = self.make(data)["apps"][0]["appPermissions"]
        self.assertEqual(
            permissions["entitlements"],
            ["com.apple.developer.siri", "com.apple.security.application-groups"],
        )
        self.assertEqual(
            list(permissions["privacy"]),
            ["NSAppleMusicUsageDescription", "NSCameraUsageDescription"],
        )

    def test_refuses_what_does_not_match_the_release(self):
        for info in (
            {**INFO, "CFBundleShortVersionString": "0.8.0"},
            {**INFO, "CFBundleIdentifier": "com.example.other"},
        ):
            with self.subTest(info=info), self.assertRaises(SourceError):
                self.make(ipa(info))

    def test_refuses_a_damaged_download(self):
        for changes in ({"size": 1}, {"sha256": "0" * 64}):
            with self.subTest(changes=changes), self.assertRaises(SourceError):
                self.make(ipa(), **changes)

    def test_refuses_a_release_without_one_ipa(self):
        with self.assertRaises(SourceError):
            altstore_source.ipa_asset({"version": "0.9.0", "assets": []})

    def test_every_picture_is_in_the_website(self):
        text = json.dumps(self.make(ipa()))
        pictures = altstore_source.pictures(json.loads(text))
        self.assertGreater(len(pictures), 5)
        for url in pictures:
            path = url.removeprefix(altstore_source.SITE)
            self.assertTrue((altstore_source.ROOT / "website/web" / path).is_file(), url)


if __name__ == "__main__":
    unittest.main()
