#!/usr/bin/env bash
# Renders four preview screenshots to preview/ (only those frames are drawn).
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

for f in preview/log_*.txt; do tail -c 20000 "$f" > "$f.tmp" && mv "$f.tmp" "$f"; done
ls -la preview
