#!/usr/bin/env bash
# Renders the screens of the interface to PNG, to be looked at.
#
#   tools/ui/gallery.sh OUT_DIR [SIZE] [THEME] [NAME,NAME...] [more options for the gallery]
#
# SIZE is like 1920x1080, THEME is night or vellum. Without names every sheet is rendered.
# GODOT names a Godot that can draw (default: godot).
set -euo pipefail
cd "$(dirname "$0")/../.."
mkdir -p "$1"
out=$(realpath "$1")
size=${2:-1920x1080}
theme=${3:-night}
only=${4:-}
shift $(($# < 4 ? $# : 4))
# --shots marks the run as automated, so it never touches the player's settings or progress.
exec "${GODOT:-godot}" --path . --fixed-fps 60 --resolution "$size" res://tools/ui/gallery.tscn -- \
	--shots=gallery --out="$out" --theme="$theme" --only="$only" "$@"
