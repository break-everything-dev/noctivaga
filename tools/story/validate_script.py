#!/usr/bin/env python3
"""Check the script, the barks, the interface text and the Records.

    python3 tools/story/validate_script.py [--novel FILE] [--stats]

Exits with 1 if anything is wrong. With --novel, every quotation (Records and chapter
epigraphs) is also compared word for word with the text of the book. Needs only Python 3.9.
"""

from __future__ import annotations

import argparse
import json
import re
import sys
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SCRIPT = ROOT / "data" / "script"
RECORDS = ROOT / "data" / "codex" / "records.json"
PRONUNCIATION = Path(__file__).with_name("pronunciation.json")

CHAPTERS = [
	"prologue", "redoubt", "circle", "house", "gorge",
	"lesser", "homeward", "last_mile", "last_road",
]
CHANNELS = {"spoken", "thought", "aether", "record", "hail"}
# What the chapter scripts must be able to answer before they choose a variant.
CONDITIONS = {
	"word_failed", "ear_half", "caught_by_ear", "not_caught_by_ear",
	"followed_first_call", "refused_first_call", "youth_saved", "youth_lost",
}
ACTIONS = set(
	"move look sprint crouch dodge strike spin listen call throw interact hand frame guide "
	"pause records skip accept cancel".split()
)
OTHER_SLOTS = {
	"key", "action", "sound", "direction", "found", "total", "chapter", "version", "seconds", "value",
	"prompt",
}

LINE_FIELDS = {"id", "speaker", "channel", "text", "feel", "source", "after"}
LINE_OPTIONAL = {"say", "beat", "set", "when", "prompt", "silent", "echoes"}
RECORD_FIELDS = {"id", "title", "category", "unlock", "text", "source", "speaker", "channel", "feel"}

MAX_WORDS = 32
RECORD_WORDS = (60, 130)
WORDS_PER_MINUTE = 135
# Hodgson's habits that this script promised to leave in the book.
FOG = re.compile(r"\b(did be|doth|thiswise|thatwise|in verity|mine own|unto|utter)\b", re.I)
ODD = re.compile(r"[^A-Za-z0-9 .,;:?!'\-]")

problems: list[str] = []


def problem(where: str, what: str) -> None:
	problems.append(f"{where}: {what}")


def load(path: Path) -> object:
	try:
		return json.loads(path.read_text(encoding="utf-8"))
	except (OSError, json.JSONDecodeError) as error:
		problem(path.name, f"cannot be read ({error})")
		return []


def words(text: str) -> int:
	return len(text.split())


def flat(text: str) -> str:
	"""Lower case, plain quotes, no markup, single spaces: the form in which quotes are compared."""
	text = text.replace("_", "").replace("--", " ").replace("\u2019", "'").lower()
	return " ".join(re.sub(r"[^a-z0-9' ]+", " ", text).split())


def check_line(where: str, line: dict, ui: dict, invented: list[str]) -> None:
	name = f"{where} {line.get('id', '(no id)')}"
	for field in LINE_FIELDS - line.keys():
		problem(name, f"has no '{field}'")
	for field in line.keys() - LINE_FIELDS - LINE_OPTIONAL:
		problem(name, f"has an unknown field '{field}'")
	text = line.get("text", "")
	if not text or not line.get("feel"):
		problem(name, "has an empty text or feel")
	if f"speaker.{line.get('speaker')}" not in ui:
		problem(name, f"unknown speaker '{line.get('speaker')}'")
	if line.get("channel") not in CHANNELS:
		problem(name, f"unknown channel '{line.get('channel')}'")
	if words(text) > MAX_WORDS:
		problem(name, f"is {words(text)} words long, more than {MAX_WORDS}")
	if ODD.search(text):
		problem(name, f"has a character that voices stumble on: {ODD.findall(text)}")
	if FOG.search(text):
		problem(name, f"has slipped into fog: '{FOG.search(text).group()}'")
	if any(re.search(rf"\b{re.escape(word)}\b", text) for word in invented) and "say" not in line:
		problem(name, "has an invented word and no 'say'")
	if "when" in line and line["when"] not in CONDITIONS:
		problem(name, f"unknown condition '{line['when']}'")
	if "prompt" in line and line["prompt"] not in ui:
		problem(name, f"prompt '{line['prompt']}' is not in ui.json")
	if not 0.0 <= float(line.get("after", 0.0)) <= 6.0:
		problem(name, "waits for less than nothing or more than six seconds")


def check_ui(ui: dict) -> None:
	for key, text in ui.items():
		if not re.fullmatch(r"[a-z0-9_]+(\.[a-z0-9_]+)+", key):
			problem(f"ui.json {key}", "is not a dotted lower-case key")
		for slot in re.findall(r"\{(\w+)\}", text):
			if slot not in ACTIONS | OTHER_SLOTS:
				problem(f"ui.json {key}", f"unknown slot {{{slot}}}")
	for chapter in CHAPTERS:
		for part in ("number", "title", "epigraph", "epigraph_source"):
			if f"chapter.{chapter}.{part}" not in ui:
				problem("ui.json", f"chapter.{chapter}.{part} is missing")


def check_records(records: list, ui: dict, invented: list[str]) -> None:
	if len(records) != 24:
		problem("records.json", f"has {len(records)} Records, not 24")
	for record in records:
		name = f"records.json {record.get('id', '(no id)')}"
		for field in RECORD_FIELDS - record.keys():
			problem(name, f"has no '{field}'")
		if f"record.cat_{record.get('category')}" not in ui:
			problem(name, f"unknown category '{record.get('category')}'")
		if not RECORD_WORDS[0] <= words(record.get("text", "")) <= RECORD_WORDS[1]:
			problem(name, f"is {words(record.get('text', ''))} words long")
		if record.get("unlock", {}).get("chapter") not in CHAPTERS:
			problem(name, "is unlocked in no known chapter")
		text = record.get("text", "")
		if any(re.search(rf"\b{re.escape(word)}\b", text) for word in invented) and "say" not in record:
			problem(name, "has an invented word and no 'say'")


def check_quotes(novel: Path, records: list, ui: dict) -> None:
	book = flat(novel.read_text(encoding="utf-8"))
	quotes = {record["id"]: record["text"] for record in records}
	quotes |= {f"epigraph of {c}": ui.get(f"chapter.{c}.epigraph", "") for c in CHAPTERS}
	for name, quote in quotes.items():
		for piece in quote.split("..."):
			if flat(piece) not in book:
				problem(name, f"is not in the book: '{piece.strip()[:70]}'")


def show_stats(chapters: dict[str, list], barks: list, records: list) -> None:
	total = 0.0
	for name, lines in [*chapters.items(), ("barks", barks), ("records", records)]:
		count = sum(words(line["text"]) for line in lines)
		pauses = 0.0 if name in ("barks", "records") else sum(line["after"] for line in lines)
		minutes = count / WORDS_PER_MINUTE + pauses / 60.0
		total += minutes if name != "records" else 0.0
		longest = max((words(line["text"]) for line in lines), default=0)
		print(f"{name:10} {len(lines):4} lines {count:5} words {minutes:5.1f} min  longest {longest}")
	story = sum(len(lines) for lines in chapters.values())
	long_lines = sum(words(line["text"]) >= 18 for lines in chapters.values() for line in lines)
	print(f"story lines: {story}, of which {long_lines} have 18 words or more")
	print(f"speech without the Records: {total:.1f} min")


def main() -> int:
	parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
	parser.add_argument("--novel", type=Path, help="plain text of The Night Land, to check quotations")
	parser.add_argument("--stats", action="store_true", help="print lengths and speaking times")
	options = parser.parse_args()

	invented = list(load(PRONUNCIATION))
	ui = load(ROOT / "data" / "text" / "ui.json") or {}
	check_ui(ui)
	chapters = {name: load(SCRIPT / f"{name}.json") for name in CHAPTERS}
	barks = load(SCRIPT / "barks.json")
	records = load(RECORDS)
	for name, lines in [*chapters.items(), ("barks", barks)]:
		for line in lines:
			check_line(f"{name}.json", line, ui, invented)
			if ("set" if name == "barks" else "beat") not in line:
				problem(f"{name}.json {line.get('id')}", "belongs to no set or beat")
	check_records(records, ui, invented)

	everything = [line for lines in chapters.values() for line in lines] + barks + records
	ids = Counter(str(line.get("id")) for line in everything)
	for value, count in ids.items():
		if count > 1:
			problem(f"id '{value}'", f"is used {count} times")
	# A line may come back on purpose, and then it says which one it repeats.
	texts = Counter(line.get("text", "") for line in everything if "echoes" not in line)
	for value, count in texts.items():
		if count > 1 and words(value) > 2:
			problem(f"text '{value[:60]}'", f"is used {count} times, and none of them 'echoes' another")
	for line in everything:
		if line.get("echoes", line.get("id")) not in ids:
			problem(str(line.get("id")), f"echoes an unknown line '{line['echoes']}'")
	if options.novel:
		check_quotes(options.novel, records, ui)
	if options.stats:
		show_stats(chapters, barks, records)
	for entry in problems:
		print(f"PROBLEM {entry}")
	print(f"{len(everything)} lines checked, {len(problems)} problems")
	return 1 if problems else 0


if __name__ == "__main__":
	sys.exit(main())
