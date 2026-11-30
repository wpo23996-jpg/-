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
tail -c 20000 preview/log_render.txt > preview/log.tmp && mv preview/log.tmp preview/log_render.txt
ls -la preview
