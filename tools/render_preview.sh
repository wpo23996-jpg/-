#!/usr/bin/env bash
# Short check for the level 1 full-3D rebuild branch: self-played runs for errors, one clip and stills to look at.
set -x
GODOT="${GODOT:-$HOME/godot}"
mkdir -p preview
for lvn in 1 2; do
( timeout 1100 "$GODOT" --headless --path . --audio-driver Dummy --fixed-fps 30 --quit-after 40000 res://kitchen3d.tscn -- --demo --level=$lvn 2>&1 | grep -a "GAME3D\|ERROR\|SCRIPT\|Parse\|at:" | grep -av "Parameter \"m\"\|mesh_get_surface_count" | tail -n 40 > preview/sim3d_$lvn.txt; echo "exit ${PIPESTATUS[0]}" >> preview/sim3d_$lvn.txt ) &
done
xvfb-run -a -s "-screen 0 1920x1080x24" timeout 700 "$GODOT" --path . --audio-driver Dummy --rendering-driver opengl3 \
  --resolution 1920x1080 --fixed-fps 30 --write-movie preview/raw4.avi --quit-after 1500 res://kitchen3d.tscn -- --demo --fast=2 --level=1 --dress > preview/log_3d.txt 2>&1
if [ -s preview/raw4.avi ]; then
  ffmpeg -loglevel error -y -i preview/raw4.avi -c:v libx264 -preset medium -pix_fmt yuv420p -crf 23 -an preview/level1_new.mp4
  for t in 3 20 45; do ffmpeg -loglevel error -y -ss $t -i preview/raw4.avi -frames:v 1 -q:v 2 preview/l1_$t.jpg; done
fi
rm -f preview/raw4.avi
grep -a "ERROR\|SCRIPT\|Parse\|at:" preview/log_3d.txt | head -n 60 > preview/log_3d_err.txt
tail -c 5000 preview/log_3d.txt > preview/log.tmp && mv preview/log.tmp preview/log_3d.txt
xvfb-run -a -s "-screen 0 2600x1300x24" timeout 300 "$GODOT" --path . --audio-driver Dummy --rendering-driver opengl3 \
  --resolution 2556x1179 --fixed-fps 30 --write-movie preview/rawp.avi --quit-after 700 res://kitchen3d.tscn -- --demo --fast=3 --level=1 --dress > preview/log_phone.txt 2>&1
[ -s preview/rawp.avi ] && ffmpeg -loglevel error -y -ss 20 -i preview/rawp.avi -frames:v 1 -q:v 2 preview/phone_l1.jpg
rm -f preview/rawp.avi
tail -c 3000 preview/log_phone.txt > preview/log.tmp && mv preview/log.tmp preview/log_phone.txt
wait
ls -la preview
