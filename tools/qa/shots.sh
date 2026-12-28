#!/usr/bin/env bash
# Renders the stills listed in a JSON file: tools/qa/shots.sh shots.json out_dir [--set key=value ...]
#
# GODOT names a Godot that can draw (default: godot). SIZE is the picture size.
# --fixed-fps makes game time independent of how long a frame takes to draw.
set -euo pipefail
cd "$(dirname "$0")/../.."
shots=$(realpath "$1")
mkdir -p "$2"
out=$(realpath "$2")
shift 2
exec "${GODOT:-godot}" --path . --fixed-fps 60 --resolution "${SIZE:-1280x720}" -- \
	--shots="$shots" --out="$out" "$@"
