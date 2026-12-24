#!/usr/bin/env python3
"""Writes Google Play's release notes ("What's new") for a version, as the
whatsnew-<language> files the Release workflow uploads.

Play takes 500 characters per language. Notes written by hand go in
distribution/whatsnew/<version>/whatsnew-<language> and are used as they are.
Without them, English notes are made from CHANGELOG.md: the first sentence of
as many entries as fit, of those whose platform tags include Android, those for
phones first. Sentences about Apple's phones and tablets are left out, and
those about copies from elsewhere than Google Play or about paying the author,
which Play restricts.

With --track, the notes cover everything since the release Google Play has on
that track: the sections of every version after it, up to this one, so a version
that was never uploaded to Google Play is not left out of the notes of the next.
The track is read with the service account key in PLAY_SERVICE_ACCOUNT_JSON.
Without --track, only the version's own section is used.

    tool/release/play_notes.py <version> <output folder> [--track <track> --package <id>]
"""
import argparse
import base64
import json
import os
import re
import subprocess
import sys
import tempfile
import time
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent.parent
LIMIT = 500
MORE = "• And more."
# The platform tags an entry starts with, as CHANGELOG.md describes them.
TAGS = re.compile(r"^(?:\[[a-z]+\] )+")
PHONE_TAGS = {"android", "mobile"}
APPLE = re.compile(r"iPhone|iPad|\bIPA\b")
NOT_FOR_PLAY = re.compile(r"outside Google Play|Buy Me a Coffee", re.IGNORECASE)
PHONES_LEAD = re.compile(r"^On phones and tablets, ")


def fail(message):
    sys.exit(f"::error::{message}")


VERSION = re.compile(r"\d+\.\d+\.\d+")
API = "https://androidpublisher.googleapis.com/androidpublisher/v3/applications"


def parse(version):
    """A version as numbers to compare, or None if it isn't one."""
    match = VERSION.search(version)
    return tuple(map(int, match[0].split("."))) if match else None


def b64(data):
    if isinstance(data, str):
        data = data.encode()
    return base64.urlsafe_b64encode(data).rstrip(b"=").decode()


def request(url, method="GET", data=None, headers=None):
    for attempt in range(4):
        req = urllib.request.Request(url, data=data, method=method, headers=headers or {})
        try:
            with urllib.request.urlopen(req, timeout=60) as response:
                body = response.read()
            return json.loads(body) if body else {}
        except urllib.error.HTTPError as error:
            if error.code not in {429, 500, 502, 503, 504} or attempt == 3:
                raise
            time.sleep(2**attempt)


def access_token(account):
    """An OAuth token for the service account, signed with openssl so that
    nothing has to be installed."""
    now = int(time.time())
    unsigned = b64(json.dumps({"alg": "RS256", "typ": "JWT"})) + "." + b64(
        json.dumps(
            {
                "iss": account["client_email"],
                "scope": "https://www.googleapis.com/auth/androidpublisher",
                "aud": "https://oauth2.googleapis.com/token",
                "iat": now,
                "exp": now + 3600,
            }
        )
    )
    with tempfile.TemporaryDirectory() as folder:
        key = Path(folder) / "key.pem"
        key.write_text(account["private_key"])
        key.chmod(0o600)
        signature = subprocess.run(
            ["openssl", "dgst", "-sha256", "-sign", str(key)],
            input=unsigned.encode(),
            capture_output=True,
            check=True,
        ).stdout
    body = urllib.parse.urlencode(
        {
            "grant_type": "urn:ietf:params:oauth:grant-type:jwt-bearer",
            "assertion": unsigned + "." + b64(signature),
        }
    ).encode()
    return request("https://oauth2.googleapis.com/token", "POST", body)["access_token"]


def published(package, track):
    """The highest version Google Play has a release of on the track, or None.

    Whatever is under review counts, as it is Google's to publish by now. Drafts
    don't: nobody was ever offered them."""
    account = json.loads(os.environ.get("PLAY_SERVICE_ACCOUNT_JSON", "") or "{}")
    if not account:
        fail("PLAY_SERVICE_ACCOUNT_JSON is not set, so Google Play can't be read.")
    auth = {"Authorization": "Bearer " + access_token(account)}
    base = f"{API}/{package}/edits"
    # Reading a track needs an edit, which is thrown away unsaved.
    edit = request(base, "POST", b"{}", {**auth, "Content-Type": "application/json"})
    try:
        try:
            data = request(f"{base}/{edit['id']}/tracks/{track}", headers=auth)
        except urllib.error.HTTPError as error:
            if error.code != 404:  # No release on the track yet.
                raise
            data = {}
    finally:
        request(f"{base}/{edit['id']}", "DELETE", headers=auth)
    versions = [
        parse(release.get("name", ""))
        for release in data.get("releases", [])
        if release.get("status") != "draft"
    ]
    return max((v for v in versions if v), default=None)


def sections(version, since):
    """The versions to write notes of, newest first: the version itself, and
    those after the one already on Google Play, up to it."""
    last = parse(version)
    found = []
    for line in (ROOT / "CHANGELOG.md").read_text(encoding="utf-8").splitlines():
        if line.startswith("## "):
            number = parse(line[3:]) if VERSION.fullmatch(line[3:].strip()) else None
            if number and (number == last or since and since < number < last):
                found.append(line[3:].strip())
    return found


def entries(versions):
    """The list entries under the versions' headings, each as one line."""
    found, inside = [], False
    for line in (ROOT / "CHANGELOG.md").read_text(encoding="utf-8").splitlines():
        if line.startswith("## "):
            inside = line[3:].strip() in versions
        elif inside and line.startswith("- "):
            found.append(line[2:].strip())
        elif inside and found and line.startswith("  "):
            found[-1] += " " + line.strip()
    return found


def plain(text):
    """Without Markdown: Play shows the notes as they are."""
    text = re.sub(r"\[([^\]]*)\]\([^)]*\)", r"\1", text)
    text = re.sub(r"</?kbd>", "", text)
    return text.replace("**", "").replace("`", "")


def tagged(entry):
    """The entry's platform tags, and the entry without them."""
    match = TAGS.match(entry)
    if not match:
        fail(f"A CHANGELOG.md entry has no platform tag: {entry}")
    return set(re.findall(r"[a-z]+", match[0])), entry[match.end() :]


def generated(versions):
    found = [tagged(entry) for entry in entries(versions)]
    kept = [item for item in found if item[0] & (PHONE_TAGS | {"all"})]
    kept.sort(key=lambda item: not item[0] & PHONE_TAGS)  # A stable sort.
    lines = []
    for _, text in kept:
        entry = plain(text)
        sentence = re.split(r"(?<=[.!?]) (?=[A-Z])", entry)[0]
        if APPLE.search(sentence) or NOT_FOR_PLAY.search(sentence):
            continue
        sentence = PHONES_LEAD.sub("", sentence)
        lines.append("• " + sentence[0].upper() + sentence[1:])
    if not lines:
        return ""
    chosen = []
    for line in lines:
        # Room is kept for saying that there is more.
        if len("\n".join(chosen + [line, MORE])) <= LIMIT:
            chosen.append(line)
    if len(chosen) < len(found):
        chosen.append(MORE)
    return "\n".join(chosen)


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("version")
    parser.add_argument("out", type=Path)
    parser.add_argument("--track", help="Google Play track to write the notes since")
    parser.add_argument("--package", help="Google Play package name (with --track)")
    args = parser.parse_args()
    version, out = args.version, args.out
    written = sorted((ROOT / "distribution/whatsnew" / version).glob("whatsnew-*"))
    if written:
        notes = {f.name: f.read_text(encoding="utf-8").strip() for f in written}
    else:
        since = None
        if args.track:
            if not args.package:
                fail("--track needs --package.")
            since = published(args.package, args.track)
            print(
                f"Google Play has "
                f"{'.'.join(map(str, since)) if since else 'nothing'} on {args.track}."
            )
        versions = sections(version, since)
        print("Release notes from: " + ", ".join(versions))
        notes = {"whatsnew-en-US": generated(versions)}
    out.mkdir(parents=True, exist_ok=True)
    for name, text in notes.items():
        if text in ("", MORE):
            fail(
                f"No Google Play release notes for {version}: CHANGELOG.md needs an "
                f"entry tagged "
                f"[android], [mobile] or [all]. Or write "
                f"distribution/whatsnew/{version}/{name}."
            )
        if len(text) > LIMIT:
            fail(f"{name} has {len(text)} characters; Google Play takes {LIMIT}.")
        (out / name).write_text(text + "\n", encoding="utf-8")
        print(f"--- {name} ({len(text)} characters)\n{text}")


if __name__ == "__main__":
    main()
