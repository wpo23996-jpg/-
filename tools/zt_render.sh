#!/usr/bin/env bash
# Plays 灶台乱斗 level 1 by itself: a headless run for the result and a recorded stretch to look at.
set -x
GODOT="${GODOT:-$HOME/godot}"
mkdir -p preview
( timeout 600 "$GODOT" --headless --path . --audio-driver Dummy --fixed-fps 30 --quit-after 16000 res://zt_game.tscn -- --demo 2>&1 | grep -a "ZTGAME\|ERROR\|SCRIPT\|at:" | grep -a -v "wave=" | tail -n 40 > preview/sim.txt; echo "exit ${PIPESTATUS[0]}" >> preview/sim.txt ) &
xvfb-run -a -s "-screen 0 1920x1080x24" timeout 800 "$GODOT" --path . --audio-driver Dummy --rendering-driver opengl3 \
  --resolution 1920x1080 --fixed-fps 30 --write-movie preview/raw.avi --quit-after 1650 res://zt_game.tscn -- --demo > preview/log_game.txt 2>&1
[ -s preview/raw.avi ] && ffmpeg -loglevel error -y -i preview/raw.avi -c:v libx264 -preset medium -pix_fmt yuv420p -crf 20 -an preview/zt_game.mp4
rm -f preview/raw.avi
tail -c 8000 preview/log_game.txt > preview/log.tmp && mv preview/log.tmp preview/log_game.txt
wait
ls -la preview
