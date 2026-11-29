#!/usr/bin/env bash
# Renders the 12 s demo clip to preview/preview.mp4 (slow: software rendering).
set -x
GODOT="${GODOT:-$HOME/godot}"
mkdir -p preview
if [ "$(cat preview/renderer.txt 2>/dev/null)" = vulkan ]; then
  xvfb-run -a -s "-screen 0 1280x720x24" timeout 1500 "$GODOT" --path . --audio-driver Dummy --fixed-fps 30 --rendering-driver vulkan --write-movie preview/raw.avi --quit-after 364 -- --demo > preview/log_movie.txt 2>&1
  echo "exit $? (movie)" >> preview/log_movie.txt
fi
if [ -s preview/raw.avi ]; then
  ffmpeg -loglevel error -y -i preview/raw.avi -c:v libx264 -preset slow -pix_fmt yuv420p -crf 28 -an preview/preview.mp4
fi
rm -f preview/raw.avi
tail -c 20000 preview/log_movie.txt > preview/log_movie.tmp 2>/dev/null && mv preview/log_movie.tmp preview/log_movie.txt
ls -la preview
