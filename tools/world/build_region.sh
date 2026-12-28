#!/bin/bash
# Bake a region from data/regions/<id>.json into assets/regions/<id>/.
#
#   tools/world/build_region.sh ID [--check] [--no-nav] [--work DIR]
#
# --check   only test the layout and draw the map; writes nothing into the project
# --no-nav  skip the navigation meshes (much faster while shaping the land)
# --work    where intermediate files and map.png go (default: build/regions)
#
# Needs python3 with numpy, scipy and opencv (set PYTHON to choose one) and
# Godot 4.7 as `godot` (set GODOT to choose another binary).
set -euo pipefail
root="$(cd "$(dirname "$0")/../.." && pwd)"
python="${PYTHON:-python3}"
godot="${GODOT:-godot}"
id="${1:?usage: build_region.sh ID [--check] [--no-nav] [--work DIR]}"
shift
work="$root/build/regions"
check=""
nav=""
while [ $# -gt 0 ]; do
	case "$1" in
		--check) check="--check" ;;
		--no-nav) nav="--no-nav" ;;
		--work) work="$2"; shift ;;
		*) echo "unknown option $1" >&2; exit 2 ;;
	esac
	shift
done
"$python" "$root/tools/world/bake_region.py" "$root" "$id" "$work" $check
[ -n "$check" ] && exit 0
"$godot" --headless --path "$root" --script res://tools/world/godot/assemble_region.gd -- "$id" "$work" $nav
