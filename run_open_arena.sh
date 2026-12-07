#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
if command -v godot4 >/dev/null 2>&1; then
  godot4 --path . res://zt_open_arena.tscn
elif command -v godot >/dev/null 2>&1; then
  godot --path . res://zt_open_arena.tscn
else
  echo "Godot 4.3 was not found. Open this folder in Godot 4.3 and run res://zt_open_arena.tscn" >&2
  exit 127
fi
