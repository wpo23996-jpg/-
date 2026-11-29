#!/usr/bin/env bash
# Renders the scripted demo to preview/ : four screenshots first (only those
# frames are drawn, so it is quick), then a short video if time allows.
set -x
GODOT="${GODOT:-$HOME/godot}"
mkdir -p preview
cp assets/dl/fetch_log.txt preview/ 2>/dev/null || true
XV=(xvfb-run -a -s "-screen 0 1280x720x24")
COMMON=(--path . --audio-driver Dummy --fixed-fps 30)

"${XV[@]}" timeout 900 "$GODOT" "${COMMON[@]}" --rendering-driver vulkan --quit-after 336 -- --stills --out=res://preview > preview/log_stills.txt 2>&1
echo "exit $? (stills vulkan)" >> preview/log_stills.txt
tag=vulkan
if [ ! -s preview/shot_4.png ]; then
  "${XV[@]}" timeout 900 "$GODOT" "${COMMON[@]}" --rendering-driver opengl3 --rendering-method gl_compatibility --quit-after 336 -- --stills --out=res://preview > preview/log_stills_gl.txt 2>&1
  echo "exit $? (stills gl)" >> preview/log_stills_gl.txt
  tag=gl
fi
echo "$tag" > preview/renderer.txt

if [ "$tag" = vulkan ]; then
  "${XV[@]}" timeout 1320 "$GODOT" "${COMMON[@]}" --rendering-driver vulkan --write-movie preview/raw.avi --quit-after 364 -- --demo > preview/log_movie.txt 2>&1
  echo "exit $? (movie)" >> preview/log_movie.txt
fi
if [ -s preview/raw.avi ]; then
  ffmpeg -loglevel error -y -i preview/raw.avi -c:v libx264 -preset slow -pix_fmt yuv420p -crf 28 -an preview/preview.mp4
fi
rm -f preview/raw.avi
for f in preview/log_*.txt; do tail -c 20000 "$f" > "$f.tmp" && mv "$f.tmp" "$f"; done
ls -la preview
