#!/usr/bin/env bash
# Runs the game in Godot 4.3 on the build machine and keeps what it draws: menu pages, battle clips, logs.
# If tools/zt_quick exists only the short captures are made.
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
for pg in home modes workshop shop wardrobe pay; do
  run page_$pg 1920x1080 50 res://zt_menu.tscn --page=$pg; last page_$pg; rm -f "$OUT/raw.avi"
done
run page_gacha 1920x1080 110 res://zt_menu.tscn --page=gacha
if [ -s "$OUT/raw.avi" ]; then
  ffmpeg -loglevel error -y -ss 1.15 -i "$OUT/raw.avi" -frames:v 1 -q:v 2 "$OUT/gacha_toss.jpg"
  ffmpeg -loglevel error -y -ss 1.62 -i "$OUT/raw.avi" -frames:v 1 -q:v 2 "$OUT/gacha_burst.jpg"
  last gacha_prize
  ffmpeg -loglevel error -y -i "$OUT/raw.avi" -vf scale=1280:720 -c:v libx264 -preset fast -pix_fmt yuv420p -crf 23 -an "$OUT/gacha.mp4"
fi
rm -f "$OUT/raw.avi"
# close fighting: the chef walks into the rats, with the charge nearly full
run combat 1280x720 900 res://zt_game.tscn --demo --brawl --fast=1.5 --level=1
if [ -s "$OUT/raw.avi" ]; then
  ffmpeg -loglevel error -y -i "$OUT/raw.avi" -c:v libx264 -preset fast -pix_fmt yuv420p -crf 21 -an "$OUT/combat.mp4"
fi
rm -f "$OUT/raw.avi"
run combat_flame 1280x720 420 res://zt_game.tscn --demo --brawl --fast=1.5 --level=1 --skin=flame
[ -s "$OUT/raw.avi" ] && ffmpeg -loglevel error -y -i "$OUT/raw.avi" -c:v libx264 -preset fast -pix_fmt yuv420p -crf 21 -an "$OUT/combat_flame.mp4"
rm -f "$OUT/raw.avi"
run cards 1280x720 640 res://zt_game.tscn --demo --fast=8 --hold-cards --level=1; last cards_choice; rm -f "$OUT/raw.avi"
if [ ! -f tools/zt_quick ]; then
  for pg in levels loading; do
    run page_$pg 1280x720 60 res://zt_menu.tscn --page=$pg; last page_$pg; rm -f "$OUT/raw.avi"
  done
  run boss 1280x720 330 res://zt_game.tscn --demo --fast=4 --level=10; last boss_bar; rm -f "$OUT/raw.avi"
  run result 1280x720 1500 res://zt_game.tscn --demo --fast=8 --level=1; last result_card; rm -f "$OUT/raw.avi"
  timeout 300 "$GODOT" --headless --path . --audio-driver Dummy --fixed-fps 30 --quit-after 9000 res://zt_game.tscn -- --demo --fast=4 --level=1 --limit=1000 > "$OUT/headless_l1.txt" 2>&1
  run level1 1280x720 1200 res://zt_game.tscn --demo --fast=3 --level=1
  [ -s "$OUT/raw.avi" ] && ffmpeg -loglevel error -y -i "$OUT/raw.avi" -c:v libx264 -preset fast -pix_fmt yuv420p -crf 23 -an "$OUT/level1.mp4"
  rm -f "$OUT/raw.avi"
fi
grep -a -n "SCRIPT ERROR\|ERROR\|Parse Error\|Invalid" "$OUT"/*.txt | grep -a -v "leaked\|never freed\|still in use\|vsync\|Parameter \"m\"" | head -n 80 > "$OUT/errors.txt" || true
ls -la "$OUT"
exit 0
