#!/usr/bin/env bash
# Plays the self-running demo and records screenshots and a clip into preview/.
set -x
GODOT="${GODOT:-$HOME/godot}"
mkdir -p preview
xvfb-run -a -s "-screen 0 1920x1080x24" timeout 1200 "$GODOT" --path . --audio-driver Dummy --rendering-driver opengl3 \
  --resolution 1920x1080 --fixed-fps 30 --write-movie preview/raw.avi --quit-after 1300 -- --demo --out=res://preview > preview/log_render.txt 2>&1
echo "exit $?" >> preview/log_render.txt
if [ -s preview/raw.avi ]; then
  ffmpeg -loglevel error -y -i preview/raw.avi -c:v libx264 -preset slow -pix_fmt yuv420p -crf 19 -c:a aac -b:a 128k preview/preview.mp4
fi
rm -f preview/raw.avi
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
for cfg in "0.6 1.4 1.25 1 0.85 --start3" "0.6 1.4 1.25 1 0.85 --start3" "0.6 1.4 1.25 2 0.85" "0.6 1.4 1.25 2 0.85"; do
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
