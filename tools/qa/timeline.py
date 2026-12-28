#!/usr/bin/env python3
"""Tells a run of the autopilot as a list of moments, and says where nothing happened.

Usage: timeline.py LOG        LOG is the output of tools/qa/autoplay.sh or film.sh

Each line is one moment: the time, what it was, and details. Stretches of more than QUIET
seconds in which nothing was said, seen, found or fought are marked, because that is where a
player looks at the clock. The end sums up.
"""

import json
import sys
from pathlib import Path

QUIET = 25.0
PREFIX = "AUTOPLAY "
SCRIPT = Path(__file__).parents[2] / "data/script"
TEXT = Path(__file__).parents[2] / "data/text"
# These alone do not entertain anybody.
SILENT = {"point", "awareness", "chapter"}


def read_events(path: Path) -> list:
    """The events of a log, in order."""
    lines = path.read_text(encoding="utf-8", errors="replace").splitlines()
    return [json.loads(line[len(PREFIX) :]) for line in lines if line.startswith(PREFIX)]


def read_lines() -> dict:
    """Every line of the story by its id."""
    found = {}
    for path in sorted(SCRIPT.glob("*.json")):
        for line in json.loads(path.read_text(encoding="utf-8")):
            found[line["id"]] = f"{line['speaker']}: {line['text']}"
    return found


def tell(event: dict, words: dict) -> str:
    """One event in words."""
    kind = event["event"]
    if kind == "speech":
        return f'  "{words.get(event["id"], event["id"])}"'
    if kind == "scene":
        return "scene begins" if event["active"] else "scene ends"
    rest = [str(value) for key, value in event.items() if key not in ("t", "event")]
    mark = {"destroyed": "*** DESTROYED", "hurt": "! hurt", "checkpoint": "== checkpoint"}
    return " ".join([mark.get(kind, kind), *rest])


def clock(seconds: float) -> str:
    """Minutes and seconds."""
    return f"{int(seconds // 60):2}:{seconds % 60:04.1f}"


def main() -> int:
    """Prints the timeline and a summary."""
    if len(sys.argv) != 2:
        print(__doc__, file=sys.stderr)
        return 2
    events = read_events(Path(sys.argv[1]))
    if not events:
        print("No AUTOPLAY lines in this log.", file=sys.stderr)
        return 1
    words = read_lines()
    quiet_total = 0.0
    last = events[0]["t"]
    for event in events:
        if event["event"] not in SILENT:
            gap = event["t"] - last
            if gap > QUIET:
                quiet_total += gap
                print(f"{'':9}.......... {gap:.0f} s of nothing ..........")
            last = event["t"]
        print(f"{clock(event['t'])}  {tell(event, words)}")
    count = {kind: sum(e["event"] == kind for e in events) for kind in ("speech", "hurt", "destroyed")}
    print(
        f"\n{clock(events[-1]['t'])} in all; {quiet_total:.0f} s of it in long quiet stretches; "
        f"{count['speech']} lines, {count['hurt']} wounds, {count['destroyed']} deaths."
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
