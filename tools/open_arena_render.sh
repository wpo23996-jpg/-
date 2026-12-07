#!/usr/bin/env bash
# Real Godot 4.3 run of the open-arena prototype: a headless self-played run for the log, then a recorded stretch to look at.
set -x
GODOT="${GODOT:-$HOME/godot}"
OUT=preview/oa
mkdir -p "$OUT"
"$GODOT" --version > "$OUT/godot_version.txt" 2>&1
tail -c 6000 import_log.txt > "$OUT/import_log_tail.txt" 2>/dev/null || true
grep -a -n "ERROR\|SCRIPT\|Parse\|Failed" import_log.txt | grep -a -v "leaked\|never freed\|still in use\|vsync" | head -n 60 > "$OUT/import_errors.txt" || true

# 1) headless, sped up, the auto-player builds towers and fights: the whole log is kept
timeout 400 "$GODOT" --headless --path . --audio-driver Dummy --fixed-fps 30 --quit-after 7200 res://zt_open_arena.tscn -- --demo --fast=4 --limit=900 > "$OUT/headless_log.txt" 2>&1
echo "exit=$?" >> "$OUT/headless_log.txt"

# 2) the same scene in a real window (software OpenGL), recorded frame by frame
xvfb-run -a -s "-screen 0 1280x720x24" timeout 600 "$GODOT" --path . --audio-driver Dummy --rendering-driver opengl3 \
  --resolution 1280x720 --fixed-fps 30 --write-movie "$OUT/raw.avi" --quit-after 1500 res://zt_open_arena.tscn -- --demo --fast=1 > "$OUT/window_log.txt" 2>&1
echo "exit=$?" >> "$OUT/window_log.txt"
if [ -s "$OUT/raw.avi" ]; then
  ffmpeg -loglevel error -y -i "$OUT/raw.avi" -c:v libx264 -preset fast -pix_fmt yuv420p -crf 23 -an "$OUT/open_arena.mp4"
  for t in 02 10 18 26 34 42 49; do
    ffmpeg -loglevel error -y -ss $t -i "$OUT/open_arena.mp4" -frames:v 1 -q:v 3 "$OUT/shot_$t.jpg"
  done
fi
rm -f "$OUT/raw.avi"

# 3) the visual test scene: six fixed views saved as PNG by the scene itself
xvfb-run -a -s "-screen 0 1280x720x24" timeout 420 "$GODOT" --path . --audio-driver Dummy --rendering-driver opengl3 \
  --resolution 1280x720 --fixed-fps 30 --quit-after 2400 res://zt_visual_test.tscn -- --visual-audit --demo > "$OUT/visual_log.txt" 2>&1
echo "exit=$?" >> "$OUT/visual_log.txt"
grep -a -n "SCRIPT ERROR\|ERROR\|Parse Error\|Invalid" "$OUT/headless_log.txt" "$OUT/window_log.txt" "$OUT/visual_log.txt" | grep -a -v "leaked\|never freed\|still in use\|vsync" | head -n 80 > "$OUT/errors.txt" || true
ls -la "$OUT"
exit 0
