#!/usr/bin/env python3
"""Looks for anything that says who made this repository, or on what machine.

    python3 tools/qa/hygiene.py              every tracked file and the whole history
    python3 tools/qa/hygiene.py --staged     what is about to be committed

It reads text, the metadata of images, sounds and models, and commit messages, and looks for
e-mail addresses, home folders, private network addresses, keys and tokens, and hardware names.
Exceptions stand in tools/qa/hygiene_allow.txt, each with its reason. Only the standard library is
used, so it runs anywhere.
"""

from __future__ import annotations

import argparse
import fnmatch
import json
import re
import struct
import subprocess
import sys
import zlib
from collections.abc import Iterator
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
ALLOW_FILE = ROOT / "tools/qa/hygiene_allow.txt"

# The one address that commits may carry, and addresses that are examples by definition.
HARMLESS_MAIL = re.compile(
    r"(noreply@anthropic\.com|git@github\.com|[^@\s]+@(example\.(com|org|net)|users\.noreply\.github\.com))$"
)

# The patterns are written so that this file does not match itself.
# (A capital after /root/ is an autoload in Godot's scene tree and not somebody's home.)
RULES: dict[str, re.Pattern[str]] = {
    "e-mail address": re.compile(r"[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)*\.[A-Za-z]{2,12}\b"),
    "home folder": re.compile(
        r"(?:/home/|/Users/|[A-Za-z]:\\{1,2}Users\\{1,2})(?!runner\b|\$|<|\{)[A-Za-z0-9._-]+|(?<![\w/.])/root/(?![A-Z])[\w.]+"
    ),
    "private network address": re.compile(
        r"(?<![\d.])(?:10(?:\.\d{1,3}){3}|192\.168(?:\.\d{1,3}){2}|172\.(?:1[6-9]|2\d|3[01])(?:\.\d{1,3}){2})(?![\d.])"
    ),
    "key or token": re.compile(
        r"\b(?:gh[pousr]_[A-Za-z0-9]{30,}|github_pat_\w{30,}|sk-[A-Za-z0-9_-]{24,}|AKIA[0-9A-Z]{16}"
        r"|AIza[0-9A-Za-z_-]{35}|xox[abprs]-[0-9A-Za-z-]{10,}|hf_[A-Za-z0-9]{30,})"
        r"|-----BEGIN [A-Z ]*PRIVATE KEY"
    ),
    "hardware name": re.compile(
        r"\b(?:Intel\(R\)|Core\(TM\)|i[3579]-\d{4,5}[A-Z]{0,2}\b|Ryzen \d|Ge[F]orce|Radeon (?:RX|Pro|HD)|[RG]TX \d{3,4}"
        r"|Think[P]ad|Mac[B]ook|Elite[B]ook|Latitude \d{4})"
    ),
}

TEXT_SUFFIXES = {
    ".cfg", ".csv", ".gd", ".gdshader", ".gdshaderinc", ".gitattributes", ".gitignore", ".godot", ".html",
    ".import", ".ini", ".json", ".md", ".py", ".sh", ".svg", ".toml", ".tres", ".tscn", ".txt", ".uid", ".yaml",
    ".yml", "",
}
PNG_TEXT_CHUNKS = {b"tEXt", b"iTXt", b"zTXt", b"eXIf", b"tIME"}
# What encoders write about themselves and not about anybody.
HARMLESS_TAGS = re.compile(r"^(?:encoder|encoded-by|vendor)=", re.IGNORECASE)


def git(*arguments: str) -> bytes:
    return subprocess.run(["git", "-C", str(ROOT), *arguments], check=True, capture_output=True).stdout


def find_in_text(text: str) -> Iterator[str]:
    for name, pattern in RULES.items():
        for match in pattern.finditer(text):
            if name == "e-mail address" and HARMLESS_MAIL.match(match.group()):
                continue
            line = text.count("\n", 0, match.start()) + 1
            yield f"line {line}: {name}: {match.group()[:60]}"


def find_in_png(data: bytes) -> Iterator[str]:
    position = 8
    while position + 8 <= len(data):
        length, kind = struct.unpack(">I4s", data[position : position + 8])
        body = data[position + 8 : position + 8 + length]
        if kind in PNG_TEXT_CHUNKS:
            if kind == b"zTXt" and b"\0" in body:
                keyword, _, packed = body.partition(b"\0")
                body = keyword + b"=" + zlib.decompress(packed[1:])
            yield f"image metadata {kind.decode()}: {body[:60]!r}"
        position += length + 12


def find_in_jpeg(data: bytes) -> Iterator[str]:
    position = 2
    while position + 4 <= len(data) and data[position] == 0xFF and data[position + 1] != 0xDA:
        marker = data[position + 1]
        length = struct.unpack(">H", data[position + 2 : position + 4])[0]
        body = data[position + 4 : position + 2 + length]
        # APP1 holds EXIF and XMP, APP13 IPTC, COM a comment. APP0 and colour profiles are harmless.
        if marker in (0xE1, 0xED, 0xFE):
            yield f"image metadata, marker {marker:#x}: {body[:60]!r}"
        position += 2 + length


def find_in_ogg(data: bytes) -> Iterator[str]:
    start = data.find(b"\x03vorbis", 0, 65536)
    if start < 0:
        start = data.find(b"OpusTags", 0, 65536) + 1
    if start <= 0:
        return
    position = start + 7
    try:
        vendor = struct.unpack_from("<I", data, position)[0]
        position += 4 + vendor
        count = struct.unpack_from("<I", data, position)[0]
        position += 4
        for _ in range(min(count, 64)):
            length = struct.unpack_from("<I", data, position)[0]
            tag = data[position + 4 : position + 4 + length].decode("utf-8", "replace")
            position += 4 + length
            if not HARMLESS_TAGS.match(tag):
                yield f"sound tag: {tag[:60]}"
    except struct.error:
        yield "sound tags cannot be read"


def find_in_glb(data: bytes) -> Iterator[str]:
    length = struct.unpack_from("<I", data, 12)[0]
    header = json.loads(data[20 : 20 + length])
    for key in ("copyright", "extras"):
        if key in header.get("asset", {}):
            yield f"model metadata {key}: {str(header['asset'][key])[:60]}"
    yield from find_in_text(json.dumps(header))


BINARY_CHECKS = {
    ".png": find_in_png, ".jpg": find_in_jpeg, ".jpeg": find_in_jpeg, ".ogg": find_in_ogg, ".glb": find_in_glb
}


def find_in_file(path: str, data: bytes) -> Iterator[str]:
    suffix = Path(path).suffix.lower()
    if suffix in TEXT_SUFFIXES:
        yield from find_in_text(data.decode("utf-8", "replace"))
        return
    if suffix in BINARY_CHECKS:
        yield from BINARY_CHECKS[suffix](data)
    # Tools like to leave paths and names behind in files of any kind. Compressed data is full of
    # noise that looks like an address, so e-mail is only believed in fonts, which carry plain text.
    for match in re.finditer(rb"[\x20-\x7e]{8,}", data):
        for finding in find_in_text(match.group().decode("ascii")):
            if "e-mail" not in finding or suffix in {".ttf", ".otf"}:
                yield finding.replace("line 1", f"byte {match.start()}")


def find_in_history() -> Iterator[tuple[str, str]]:
    log = git("log", "--all", "--format=%H%x00%an <%ae>%x00%cn <%ce>%x00%B%x01").decode("utf-8", "replace")
    for entry in filter(None, (part.strip("\n") for part in log.split("\x01"))):
        commit, *fields = entry.split("\x00")
        for field in fields:
            for finding in find_in_text(field):
                yield f"commit {commit[:10]}", finding


def read_allowed() -> list[tuple[str, str]]:
    allowed = []
    for line in ALLOW_FILE.read_text().splitlines():
        rule, _, _ = line.partition("#")
        if rule.strip():
            path, _, finding = rule.strip().partition("  ")
            allowed.append((path, finding.strip() or "*"))
    return allowed


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--staged", action="store_true", help="only look at what is about to be committed")
    options = parser.parse_args()

    if options.staged:
        paths = git("diff", "--cached", "--name-only", "--diff-filter=d", "-z").decode().split("\0")
    else:
        paths = git("ls-files", "-z").decode().split("\0")
    allowed = read_allowed()
    findings = []
    for path in filter(None, paths):
        data = git("show", f":{path}") if options.staged else (ROOT / path).read_bytes()
        findings += [(path, finding) for finding in find_in_file(path, data)]
    if not options.staged:
        findings += list(find_in_history())

    bad = [
        (path, finding)
        for path, finding in findings
        if not any(fnmatch.fnmatch(path, glob) and fnmatch.fnmatch(finding, f"*{what}*") for glob, what in allowed)
    ]
    for path, finding in bad:
        print(f"{path}: {finding}")
    print(f"hygiene: {len(paths)} files, {len(bad)} findings")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
