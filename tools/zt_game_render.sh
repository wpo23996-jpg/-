#!/usr/bin/env bash
# Real Godot 4.3 run of the game itself: the lobby, the stage select, and levels 1 and 2 of zt_game playing themselves.
set -x
GODOT="${GODOT:-$HOME/godot}"
OUT=preview/zg
mkdir -p "$OUT"
"$GODOT" --version > "$OUT/godot_version.txt" 2>&1
grep -a -n "ERROR\|SCRIPT\|Parse\|Failed" import_log.txt | grep -a -v "leaked\|never freed\|still in use\|vsync" | head -n 60 > "$OUT/import_errors.txt" || true
X='xvfb-run -a -s "-screen 0 1280x720x24"'
for scene in zt_lobby zt_select; do
  xvfb-run -a -s "-screen 0 1280x720x24" timeout 200 "$GODOT" --path . --audio-driver Dummy --rendering-driver opengl3 \
    --resolution 1280x720 --fixed-fps 30 --write-movie "$OUT/raw.avi" --quit-after 75 res://$scene.tscn > "$OUT/log_$scene.txt" 2>&1
  [ -s "$OUT/raw.avi" ] && ffmpeg -loglevel error -y -sseof -0.2 -i "$OUT/raw.avi" -frames:v 1 -q:v 2 "$OUT/screen_$scene.jpg"
  rm -f "$OUT/raw.avi"
done
for n in 1 2; do
  timeout 300 "$GODOT" --headless --path . --audio-driver Dummy --fixed-fps 30 --quit-after 9000 res://zt_game.tscn -- --demo --fast=4 --level=$n --limit=1000 > "$OUT/headless_l$n.txt" 2>&1
  xvfb-run -a -s "-screen 0 1280x720x24" timeout 500 "$GODOT" --path . --audio-driver Dummy --rendering-driver opengl3 \
    --resolution 1280x720 --fixed-fps 30 --write-movie "$OUT/raw.avi" --quit-after 900 res://zt_game.tscn -- --demo --fast=2 --level=$n > "$OUT/window_l$n.txt" 2>&1
  if [ -s "$OUT/raw.avi" ]; then
    ffmpeg -loglevel error -y -i "$OUT/raw.avi" -c:v libx264 -preset fast -pix_fmt yuv420p -crf 23 -an "$OUT/level$n.mp4"
    for t in 02 12 22 29; do
      ffmpeg -loglevel error -y -ss $t -i "$OUT/level$n.mp4" -frames:v 1 -q:v 2 "$OUT/l${n}_shot_$t.jpg"
    done
  fi
  rm -f "$OUT/raw.avi"
done
grep -a -n "SCRIPT ERROR\|ERROR\|Parse Error\|Invalid" "$OUT"/*.txt | grep -a -v "leaked\|never freed\|still in use\|vsync\|Parameter \"m\"" | head -n 80 > "$OUT/errors.txt" || true
ls -la "$OUT"
exit 0
