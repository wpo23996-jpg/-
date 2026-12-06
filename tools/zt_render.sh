#!/usr/bin/env bash
# Records the character motion check and one self-played level into preview/.
set -x
GODOT="${GODOT:-$HOME/godot}"
mkdir -p preview
( timeout 500 "$GODOT" --headless --path . --audio-driver Dummy --fixed-fps 30 --quit-after 40000 res://kitchen3d.tscn -- --demo 2>&1 | grep -a "GAME3D\|ERROR\|SCRIPT" | tail -n 60 > preview/sim3d.txt; echo "exit ${PIPESTATUS[0]}" >> preview/sim3d.txt ) &
xvfb-run -a -s "-screen 0 1920x1080x24" timeout 400 "$GODOT" --path . --audio-driver Dummy --rendering-driver opengl3 \
  --resolution 1920x1080 --fixed-fps 30 --write-movie preview/raw1.avi --quit-after 900 res://zt_show.tscn > preview/log_show.txt 2>&1
[ -s preview/raw1.avi ] && ffmpeg -loglevel error -y -i preview/raw1.avi -c:v libx264 -preset medium -pix_fmt yuv420p -crf 23 -an preview/zt_show.mp4
rm -f preview/raw1.avi
xvfb-run -a -s "-screen 0 1920x1080x24" timeout 700 "$GODOT" --path . --audio-driver Dummy --rendering-driver opengl3 \
  --resolution 1920x1080 --fixed-fps 30 --write-movie preview/raw2.avi --quit-after 1200 res://kitchen3d.tscn -- --demo --fast=2 --level=1 > preview/log_level1.txt 2>&1
[ -s preview/raw2.avi ] && ffmpeg -loglevel error -y -i preview/raw2.avi -c:v libx264 -preset medium -pix_fmt yuv420p -crf 24 -an preview/zt_level1.mp4
rm -f preview/raw2.avi
for f in preview/log_show.txt preview/log_level1.txt; do tail -c 6000 $f > preview/log.tmp && mv preview/log.tmp $f; done
wait
ls -la preview
