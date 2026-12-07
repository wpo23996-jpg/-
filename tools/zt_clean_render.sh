#!/usr/bin/env bash
# Baseline check of the original game in Godot 4.3: the stage select screen, then level 1 of zt_game playing itself.
set -x
GODOT="${GODOT:-$HOME/godot}"
OUT=preview/zc
mkdir -p "$OUT"
"$GODOT" --version > "$OUT/godot_version.txt" 2>&1
grep -a -n "ERROR\|SCRIPT\|Parse\|Failed" import_log.txt | grep -a -v "leaked\|never freed\|still in use\|vsync" | head -n 60 > "$OUT/import_errors.txt" || true
xvfb-run -a -s "-screen 0 1280x720x24" timeout 200 "$GODOT" --path . --audio-driver Dummy --rendering-driver opengl3 \
  --resolution 1280x720 --fixed-fps 30 --write-movie "$OUT/raw.avi" --quit-after 75 res://zt_menu.tscn > "$OUT/log_menu.txt" 2>&1
[ -s "$OUT/raw.avi" ] && ffmpeg -loglevel error -y -sseof -0.2 -i "$OUT/raw.avi" -frames:v 1 -q:v 2 "$OUT/screen_menu.jpg"
rm -f "$OUT/raw.avi"
for pg in home modes levels workshop shop wardrobe loading; do
  xvfb-run -a -s "-screen 0 1280x720x24" timeout 200 "$GODOT" --path . --audio-driver Dummy --rendering-driver opengl3 \
    --resolution 1280x720 --fixed-fps 30 --write-movie "$OUT/raw.avi" --quit-after 60 res://zt_menu.tscn -- --page=$pg > "$OUT/log_page_$pg.txt" 2>&1
  [ -s "$OUT/raw.avi" ] && ffmpeg -loglevel error -y -sseof -0.2 -i "$OUT/raw.avi" -frames:v 1 -q:v 2 "$OUT/page_$pg.jpg"
  rm -f "$OUT/raw.avi"
done
# the pick-one-of-three cards: level 1 at speed until they come up after wave 2, then held there
xvfb-run -a -s "-screen 0 1280x720x24" timeout 400 "$GODOT" --path . --audio-driver Dummy --rendering-driver opengl3 \
  --resolution 1280x720 --fixed-fps 30 --write-movie "$OUT/raw.avi" --quit-after 640 res://zt_game.tscn -- --demo --fast=8 --hold-cards --level=1 > "$OUT/window_cards.txt" 2>&1
[ -s "$OUT/raw.avi" ] && ffmpeg -loglevel error -y -sseof -0.2 -i "$OUT/raw.avi" -frames:v 1 -q:v 2 "$OUT/cards_choice.jpg"
rm -f "$OUT/raw.avi"
# the boss bar: level 10 a little way in
xvfb-run -a -s "-screen 0 1280x720x24" timeout 300 "$GODOT" --path . --audio-driver Dummy --rendering-driver opengl3 \
  --resolution 1280x720 --fixed-fps 30 --write-movie "$OUT/raw.avi" --quit-after 330 res://zt_game.tscn -- --demo --fast=4 --level=10 > "$OUT/window_boss.txt" 2>&1
[ -s "$OUT/raw.avi" ] && ffmpeg -loglevel error -y -sseof -0.2 -i "$OUT/raw.avi" -frames:v 1 -q:v 2 "$OUT/boss_bar.jpg"
rm -f "$OUT/raw.avi"
# the end-of-battle card: level 1 played through at eight times speed, last frame kept
xvfb-run -a -s "-screen 0 1280x720x24" timeout 500 "$GODOT" --path . --audio-driver Dummy --rendering-driver opengl3 \
  --resolution 1280x720 --fixed-fps 30 --write-movie "$OUT/raw.avi" --quit-after 1500 res://zt_game.tscn -- --demo --fast=8 --level=1 > "$OUT/window_result.txt" 2>&1
[ -s "$OUT/raw.avi" ] && ffmpeg -loglevel error -y -sseof -0.2 -i "$OUT/raw.avi" -frames:v 1 -q:v 2 "$OUT/result_card.jpg"
rm -f "$OUT/raw.avi"
timeout 300 "$GODOT" --headless --path . --audio-driver Dummy --fixed-fps 30 --quit-after 9000 res://zt_game.tscn -- --demo --fast=4 --level=1 --limit=1000 > "$OUT/headless_l1.txt" 2>&1
xvfb-run -a -s "-screen 0 1280x720x24" timeout 500 "$GODOT" --path . --audio-driver Dummy --rendering-driver opengl3 \
  --resolution 1280x720 --fixed-fps 30 --write-movie "$OUT/raw.avi" --quit-after 1200 res://zt_game.tscn -- --demo --fast=3 --level=1 > "$OUT/window_l1.txt" 2>&1
if [ -s "$OUT/raw.avi" ]; then
  ffmpeg -loglevel error -y -i "$OUT/raw.avi" -c:v libx264 -preset fast -pix_fmt yuv420p -crf 23 -an "$OUT/level1.mp4"
  for t in 02 12 22 32 39; do
    ffmpeg -loglevel error -y -ss $t -i "$OUT/level1.mp4" -frames:v 1 -q:v 2 "$OUT/l1_shot_$t.jpg"
  done
fi
rm -f "$OUT/raw.avi"
grep -a -n "SCRIPT ERROR\|ERROR\|Parse Error\|Invalid" "$OUT"/*.txt | grep -a -v "leaked\|never freed\|still in use\|vsync\|Parameter \"m\"" | head -n 80 > "$OUT/errors.txt" || true
ls -la "$OUT"
exit 0
