#!/usr/bin/env bash
# Renders the scripted demo to preview/ : four screenshots and a short video.
set -x
GODOT="${GODOT:-$HOME/godot}"
mkdir -p preview
run() {
  tag="$1"; shift
  xvfb-run -a -s "-screen 0 1280x720x24" timeout 1500 "$GODOT" --path . --audio-driver Dummy "$@" \
    --write-movie preview/raw.avi --fixed-fps 30 --quit-after 364 -- --demo --out=res://preview \
    > "preview/log_$tag.txt" 2>&1
  echo "exit $? ($tag)" >> "preview/log_$tag.txt"
}
run vulkan --rendering-driver vulkan
tag=vulkan
if [ ! -s preview/shot_4.png ]; then
  rm -f preview/raw.avi preview/shot_*.png
  run gl --rendering-driver opengl3 --rendering-method gl_compatibility
  tag=gl
fi
echo "$tag" > preview/renderer.txt
if [ -s preview/raw.avi ]; then
  ffmpeg -loglevel error -y -i preview/raw.avi -c:v libx264 -pix_fmt yuv420p -preset slow -crf 28 -an preview/preview.mp4
  rm -f preview/raw.avi
fi
cp assets/dl/fetch_log.txt preview/ 2>/dev/null || true
for f in preview/log_*.txt; do tail -c 20000 "$f" > "$f.tmp" && mv "$f.tmp" "$f"; done
ls -la preview
