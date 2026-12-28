#!/usr/bin/env bash
# Films a chapter while the autopilot plays it, for those who want to see the game without playing.
#
#   tools/qa/film.sh CHAPTER [FROM_CHECKPOINT] [EVERY_SECONDS] OUT_DIR [-- game options]
#
#   tools/qa/film.sh circle out/                        the chapter, a still every 12 s of game time
#   tools/qa/film.sh circle road 3 out/                 from the checkpoint "road", every 3 s
#   tools/qa/film.sh circle road 2,40,70 out/           only the seconds 40 to 70 after it
#   tools/qa/film.sh circle 12 out/ -- --watch          with its scenes instead of skipping them
#   tools/qa/film.sh circle 12 out/ -- --manner=runner  as another kind of player
#
# OUT_DIR gets the stills, contact sheets of 3 by 4 with a strip under each picture (time,
# checkpoint, vigour, what is heard), timeline.txt and the full log.
#
# GODOT names a Godot that can draw (default: godot); SIZE is the picture size; PYTHON needs
# Pillow; LIMIT is the most real seconds a run may take. Runs are repeatable: the same options
# show the same journey, so a moment found at 12 s spacing can be looked at again at 2 s.
set -euo pipefail
cd "$(dirname "$0")/../.."

usage() {
	sed -n '2,/^set /{/^#/s/^# \{0,1\}//p}' "$0"
	exit 2
}

places=()
while [ $# -gt 0 ] && [ "$1" != "--" ]; do
	places+=("$1")
	shift
done
[ $# -gt 0 ] && shift

checkpoint=""
every=12
case ${#places[@]} in
	2) ;;
	3) if [[ ${places[1]} =~ ^[0-9] ]]; then every=${places[1]}; else checkpoint=${places[1]}; fi ;;
	4) checkpoint=${places[1]} every=${places[2]} ;;
	*) usage ;;
esac
chapter=${places[0]}
mkdir -p "${places[-1]}"
out=$(realpath "${places[-1]}")
rm -f "$out"/[0-9]*.png "$out"/sheet_*.png "$out"/film.jsonl

code=0
timeout "${LIMIT:-7200}" "${GODOT:-godot}" --path . --fixed-fps 60 \
	--resolution "${SIZE:-960x540}" -- \
	--autoplay --chapter="$chapter" ${checkpoint:+--checkpoint="$checkpoint"} \
	--film="$every" --out="$out" "$@" >"$out/log.txt" 2>&1 || code=$?
"${PYTHON:-python3}" tools/qa/timeline.py "$out/log.txt" >"$out/timeline.txt"
"${PYTHON:-python3}" tools/qa/film_sheets.py "$out"
[ "$code" -eq 0 ] || echo "The run ended with code $code; see $out/log.txt" >&2
exit "$code"
