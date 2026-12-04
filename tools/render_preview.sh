#!/usr/bin/env bash
# Plays the self-running demo and records screenshots and a clip into preview/.
set -x
GODOT="${GODOT:-$HOME/godot}"
mkdir -p preview
# the 3D game: a headless self-played run of the whole level for the result, then a recorded stretch to look at
( timeout 500 "$GODOT" --headless --path . --audio-driver Dummy --fixed-fps 30 --quit-after 40000 res://kitchen3d.tscn -- --demo 2>&1 | grep -a "GAME3D\|ERROR\|SCRIPT" | tail -n 60 > preview/sim3d.txt; echo "exit ${PIPESTATUS[0]}" >> preview/sim3d.txt ) &
( timeout 500 "$GODOT" --headless --path . --audio-driver Dummy --fixed-fps 30 --quit-after 40000 res://kitchen3d.tscn -- --demo --level=1 --hard=1.4 2>&1 | grep -a "GAME3D\|ERROR\|SCRIPT" | tail -n 60 > preview/sim_L1_h1.4.txt; echo "exit ${PIPESTATUS[0]}" >> preview/sim_L1_h1.4.txt ) &
( timeout 500 "$GODOT" --headless --path . --audio-driver Dummy --fixed-fps 30 --quit-after 40000 res://kitchen3d.tscn -- --demo --level=1 --hard=1.8 2>&1 | grep -a "GAME3D\|ERROR\|SCRIPT" | tail -n 60 > preview/sim_L1_h1.8.txt; echo "exit ${PIPESTATUS[0]}" >> preview/sim_L1_h1.8.txt ) &
( timeout 500 "$GODOT" --headless --path . --audio-driver Dummy --fixed-fps 30 --quit-after 40000 res://kitchen3d.tscn -- --demo --level=1 --hard=2.3 2>&1 | grep -a "GAME3D\|ERROR\|SCRIPT" | tail -n 60 > preview/sim_L1_h2.3.txt; echo "exit ${PIPESTATUS[0]}" >> preview/sim_L1_h2.3.txt ) &
( timeout 500 "$GODOT" --headless --path . --audio-driver Dummy --fixed-fps 30 --quit-after 40000 res://kitchen3d.tscn -- --demo --level=2 --hard=1.4 2>&1 | grep -a "GAME3D\|ERROR\|SCRIPT" | tail -n 60 > preview/sim_L2_h1.4.txt; echo "exit ${PIPESTATUS[0]}" >> preview/sim_L2_h1.4.txt ) &
( timeout 500 "$GODOT" --headless --path . --audio-driver Dummy --fixed-fps 30 --quit-after 40000 res://kitchen3d.tscn -- --demo --level=2 --hard=1.8 2>&1 | grep -a "GAME3D\|ERROR\|SCRIPT" | tail -n 60 > preview/sim_L2_h1.8.txt; echo "exit ${PIPESTATUS[0]}" >> preview/sim_L2_h1.8.txt ) &
( timeout 500 "$GODOT" --headless --path . --audio-driver Dummy --fixed-fps 30 --quit-after 40000 res://kitchen3d.tscn -- --demo --level=2 --hard=2.3 2>&1 | grep -a "GAME3D\|ERROR\|SCRIPT" | tail -n 60 > preview/sim_L2_h2.3.txt; echo "exit ${PIPESTATUS[0]}" >> preview/sim_L2_h2.3.txt ) &
( timeout 500 "$GODOT" --headless --path . --audio-driver Dummy --fixed-fps 30 --quit-after 40000 res://kitchen3d.tscn -- --demo --level=2 2>&1 | grep -a "GAME3D\|ERROR\|SCRIPT" | tail -n 60 > preview/sim3d_2.txt; echo "exit ${PIPESTATUS[0]}" >> preview/sim3d_2.txt ) &
xvfb-run -a -s "-screen 0 1920x1080x24" timeout 700 "$GODOT" --path . --audio-driver Dummy --rendering-driver opengl3 \
  --resolution 1920x1080 --fixed-fps 30 --write-movie preview/raw4.avi --quit-after 1500 res://kitchen3d.tscn -- --demo --fast=3 --level=2 > preview/log_3d.txt 2>&1
if [ -s preview/raw4.avi ]; then
  ffmpeg -loglevel error -y -i preview/raw4.avi -c:v libx264 -preset medium -pix_fmt yuv420p -crf 22 -an preview/walk3d.mp4
fi
rm -f preview/raw4.avi
tail -c 6000 preview/log_3d.txt > preview/log.tmp && mv preview/log.tmp preview/log_3d.txt
wait
if [ -f tools/only3d ]; then ls -la preview; exit 0; fi
# three rivals for the weekly challenge: the auto-player's own runs, recorded
mkdir -p assets/ghosts
( timeout 400 "$GODOT" --headless --path . --audio-driver Dummy --fixed-fps 30 --quit-after 60000 -- --sim=all --rec=L1_g1 --pay=0.6 --hpx=1.4 --upx=1.25 2>&1 | grep -a "^SIM" > preview/rec1.txt ) &
( timeout 400 "$GODOT" --headless --path . --audio-driver Dummy --fixed-fps 30 --quit-after 60000 -- --sim=all --rec=L1_g2 --pay=0.6 --hpx=1.6 --upx=1.25 2>&1 | grep -a "^SIM" > preview/rec2.txt ) &
( timeout 400 "$GODOT" --headless --path . --audio-driver Dummy --fixed-fps 30 --quit-after 60000 -- --sim=fill --rec=L1_g3 --pay=0.6 --hpx=1.4 --upx=1.25 2>&1 | grep -a "^SIM" > preview/rec3.txt ) &
wait
cat preview/rec1.txt preview/rec2.txt preview/rec3.txt > preview/rec.txt; rm -f preview/rec1.txt preview/rec2.txt preview/rec3.txt
ls -la assets/ghosts >> preview/rec.txt
xvfb-run -a -s "-screen 0 1920x1080x24" timeout 1200 "$GODOT" --path . --audio-driver Dummy --rendering-driver opengl3 \
  --resolution 1920x1080 --fixed-fps 30 --write-movie preview/raw.avi --quit-after 1300 -- --demo --challenge --out=res://preview > preview/log_render.txt 2>&1
echo "exit $?" >> preview/log_render.txt
if [ -s preview/raw.avi ]; then
  ffmpeg -loglevel error -y -i preview/raw.avi -c:v libx264 -preset slow -pix_fmt yuv420p -crf 19 -c:a aac -b:a 128k preview/preview.mp4
fi
rm -f preview/raw.avi
# walk check: grunts only, close camera
mkdir -p preview/wk
xvfb-run -a -s "-screen 0 1920x1080x24" timeout 600 "$GODOT" --path . --audio-driver Dummy --rendering-driver opengl3 \
  --resolution 1920x1080 --fixed-fps 30 --write-movie preview/raw3.avi --quit-after 900 -- --demo --walktest --out=res://preview/wk > preview/log_walk.txt 2>&1
if [ -s preview/raw3.avi ]; then
  ffmpeg -loglevel error -y -i preview/raw3.avi -c:v libx264 -preset slow -pix_fmt yuv420p -crf 19 -an preview/walk.mp4
fi
rm -f preview/raw3.avi; rm -rf preview/wk
tail -c 6000 preview/log_walk.txt > preview/log.tmp && mv preview/log.tmp preview/log_walk.txt
# level 2 reel
mkdir -p preview/l2
xvfb-run -a -s "-screen 0 1920x1080x24" timeout 900 "$GODOT" --path . --audio-driver Dummy --rendering-driver opengl3 \
  --resolution 1920x1080 --fixed-fps 30 --write-movie preview/raw2.avi --quit-after 1080 -- --demo --level=2 --out=res://preview/l2 > preview/log_render2.txt 2>&1
if [ -s preview/raw2.avi ]; then
  ffmpeg -loglevel error -y -i preview/raw2.avi -c:v libx264 -preset slow -pix_fmt yuv420p -crf 19 -c:a aac -b:a 128k preview/level2.mp4
fi
rm -f preview/raw2.avi; rm -rf preview/l2
tail -c 6000 preview/log_render2.txt > preview/log.tmp && mv preview/log.tmp preview/log_render2.txt
# automatic playtests: the demo player plays ten waves under several gold / health settings
: > preview/sim.txt
for cfg in "0.6 1.4 1.25 1 0.85 --start3" "0.6 1.4 1.25 2 0.85"; do
  set -- $cfg
  n=$((n+1))
  for st in all fill; do
    ( timeout 300 "$GODOT" --headless --path . --audio-driver Dummy --fixed-fps 30 --quit-after 40000 -- --sim=$st --level=$4 --l2=$5 $6 --pay=$1 --hpx=$2 --upx=$3 2>&1 | grep -a "^SIM" > preview/sim_${st}_L$4_$n.txt; echo "exit ${PIPESTATUS[0]}" >> preview/sim_${st}_L$4_$n.txt ) &
  done
  wait
done
for f in preview/sim_*.txt; do echo "== $f" >> preview/sim.txt; cat "$f" >> preview/sim.txt; rm -f "$f"; done
tail -c 20000 preview/log_render.txt > preview/log.tmp && mv preview/log.tmp preview/log_render.txt
ls -la preview
