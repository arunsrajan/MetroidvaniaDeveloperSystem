#!/bin/bash
# Opens this 3.7.0 project as a project of its own with today's add-ons: in the editor, then as a
# running game. Fails when either prints an error, or when any of the project's files changed.
#   tests/fixtures/mds25d_3_7_0/open_project.sh path/to/godot
set -eu
godot=$(realpath "$1")
here=$(cd "$(dirname "$0")" && pwd)
repo=$(cd "$here/../../.." && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
at="$work/tests/fixtures/mds25d_3_7_0"
mkdir -p "$at"
cp -r "$repo/addons" "$work/"
cp "$here"/*.tscn "$here"/*.tres "$here"/*.gd "$here"/*.uid "$here"/*.json "$at/"
cat > "$work/project.godot" <<'P'
config_version=5
[application]
config/name="Old 3.7.0 project"
run/main_scene="res://tests/fixtures/mds25d_3_7_0/game.tscn"
config/features=PackedStringArray("4.6")
[autoload]
MDS25D="*res://addons/MDS25D/mds25d_runtime.gd"
[editor_plugins]
enabled=PackedStringArray("res://addons/MDS25D/plugin.cfg", "res://addons/MetroidvaniaDeveloperSystem/plugin.cfg")
P
export XDG_DATA_HOME="$work/.data" XDG_CONFIG_HOME="$work/.config"
timeout 300 "$godot" --headless --path "$work" --import > "$work/import.log" 2>&1
before=$(cd "$at" && sha256sum * | sort)
timeout 120 "$godot" --headless --path "$work" --editor "$at/hall.tscn" --quit-after 200 > "$work/editor.log" 2>&1
timeout 120 "$godot" --headless --path "$work" --quit-after 120 > "$work/game.log" 2>&1
bad=0
if grep -E "SCRIPT ERROR|ERROR:|Parse Error" "$work/editor.log" "$work/game.log"; then bad=1; fi
if [ "$before" != "$(cd "$at" && sha256sum * | sort)" ]; then echo "The project's files changed:"; diff -r "$here" "$at" || true; bad=1; fi
if [ $bad = 0 ]; then echo "ok: the 3.7.0 project opens and runs, its files unchanged"; fi
exit $bad
