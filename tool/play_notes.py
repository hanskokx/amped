#!/usr/bin/env python3
"""Writes Google Play's release notes ("What's new") for a version, as the
whatsnew-<language> files the Release workflow uploads.

Play takes 500 characters per language. Notes written by hand go in
distribution/whatsnew/<version>/whatsnew-<language> and are used as they are.
Without them, English notes are made from the version's section of
CHANGELOG.md: the first sentence of as many entries as fit, of those whose
platform tags include Android, those for phones first. Sentences about Apple's
phones and tablets are left out.

    tool/play_notes.py <version> <output folder>
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
LIMIT = 500
MORE = "• And more."
# The platform tags an entry starts with, as CHANGELOG.md describes them.
TAGS = re.compile(r"^(?:\[[a-z]+\] )+")
PHONE_TAGS = {"android", "mobile"}
APPLE = re.compile(r"iPhone|iPad|\bIPA\b")
PHONES_LEAD = re.compile(r"^On phones and tablets, ")


def fail(message):
    sys.exit(f"::error::{message}")


def entries(version):
    """The list entries under the version's heading, each as one line."""
    found, inside = [], False
    for line in (ROOT / "CHANGELOG.md").read_text(encoding="utf-8").splitlines():
        if line.startswith("## "):
            inside = line[3:].strip() == version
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


def generated(version):
    found = [tagged(entry) for entry in entries(version)]
    kept = [item for item in found if item[0] & (PHONE_TAGS | {"all"})]
    kept.sort(key=lambda item: not item[0] & PHONE_TAGS)  # A stable sort.
    lines = []
    for _, text in kept:
        entry = plain(text)
        sentence = re.split(r"(?<=[.!?]) (?=[A-Z])", entry)[0]
        if APPLE.search(sentence):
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
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    version, out = sys.argv[1], Path(sys.argv[2])
    written = sorted((ROOT / "distribution/whatsnew" / version).glob("whatsnew-*"))
    if written:
        notes = {f.name: f.read_text(encoding="utf-8").strip() for f in written}
    else:
        notes = {"whatsnew-en-US": generated(version)}
    out.mkdir(parents=True, exist_ok=True)
    for name, text in notes.items():
        if text in ("", MORE):
            fail(
                f"No Google Play release notes for {version}: its "
                f"'## {version}' section in CHANGELOG.md needs an entry tagged "
                f"[android], [mobile] or [all]. Or write "
                f"distribution/whatsnew/{version}/{name}."
            )
        if len(text) > LIMIT:
            fail(f"{name} has {len(text)} characters; Google Play takes {LIMIT}.")
        (out / name).write_text(text + "\n", encoding="utf-8")
        print(f"--- {name} ({len(text)} characters)\n{text}")


if __name__ == "__main__":
    main()
