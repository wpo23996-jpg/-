#!/usr/bin/env bash
# Runs the game in Godot 4.3 on the build machine and keeps what it draws: lobby pages, both battle modes, logs.
set -x
GODOT="${GODOT:-$HOME/godot}"
OUT=preview/zc
mkdir -p "$OUT"
"$GODOT" --version > "$OUT/godot_version.txt" 2>&1
grep -a -n "ERROR\|SCRIPT\|Parse\|Failed" import_log.txt | grep -a -v "leaked\|never freed\|still in use\|vsync" | head -n 60 > "$OUT/import_errors.txt" || true
run() { # name, WxH, frames, scene, args...
  local name=$1 res=$2 frames=$3 scene=$4; shift 4
  xvfb-run -a -s "-screen 0 ${res}x24" timeout 600 "$GODOT" --path . --audio-driver Dummy --rendering-driver opengl3 \
    --resolution $res --fixed-fps 30 --write-movie "$OUT/raw.avi" --quit-after $frames "$scene" -- "$@" > "$OUT/log_$name.txt" 2>&1
}
last() { [ -s "$OUT/raw.avi" ] && ffmpeg -loglevel error -y -sseof -0.2 -i "$OUT/raw.avi" -frames:v 1 -q:v 2 "$OUT/$1.jpg"; }
for pg in home modes cheese_select pass team settings wardrobe shop workshop; do
  run page_$pg 1920x1080 50 res://zt_menu.tscn --page=$pg; last page_$pg; rm -f "$OUT/raw.avi"
done
# the lobby for three seconds, to show the wallpaper moving
run lobby 1280x720 90 res://zt_menu.tscn --page=home
[ -s "$OUT/raw.avi" ] && ffmpeg -loglevel error -y -i "$OUT/raw.avi" -c:v libx264 -preset fast -pix_fmt yuv420p -crf 23 -an "$OUT/lobby.mp4"
rm -f "$OUT/raw.avi"
for md in guard cheese; do
  run arena_$md 1280x720 900 res://zt_arena.tscn --demo --mode=$md --stage=1 --fast=1.5
  if [ -s "$OUT/raw.avi" ]; then
    ffmpeg -loglevel error -y -i "$OUT/raw.avi" -c:v libx264 -preset fast -pix_fmt yuv420p -crf 21 -an "$OUT/arena_$md.mp4"
    for t in 4 12 20 28; do ffmpeg -loglevel error -y -ss $t -i "$OUT/raw.avi" -frames:v 1 -q:v 2 "$OUT/arena_${md}_$t.jpg"; done
  fi
  rm -f "$OUT/raw.avi"
  # the same mode played to the end without a window, as fast as it will go
  timeout 300 "$GODOT" --headless --path . --audio-driver Dummy --fixed-fps 30 --quit-after 9000 res://zt_arena.tscn -- --demo --mode=$md --stage=1 --fast=4 --limit=600 > "$OUT/headless_$md.txt" 2>&1
done
run result 1280x720 2400 res://zt_arena.tscn --demo --mode=guard --stage=1 --fast=8; last arena_result; rm -f "$OUT/raw.avi"
# the old hand-painted levels are kept as a fallback: check that they still start
timeout 120 "$GODOT" --headless --path . --audio-driver Dummy --fixed-fps 30 --quit-after 600 res://zt_game.tscn -- --demo --fast=4 --level=1 > "$OUT/headless_old_l1.txt" 2>&1
grep -a -n "SCRIPT ERROR\|ERROR\|Parse Error\|Invalid" "$OUT"/*.txt | grep -a -v "leaked\|never freed\|still in use\|vsync\|Parameter \"m\"" | head -n 80 > "$OUT/errors.txt" || true
ls -la "$OUT"
exit 0
