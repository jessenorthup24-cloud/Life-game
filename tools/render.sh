#!/bin/bash
# render.sh VIEW args...  -> /tmp/shot_VIEW.png
export VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json
VIEW=$1; shift
VIEW=$VIEW xvfb-run -a -s "-screen 0 1280x720x24" godot --path /home/claude/life-game --rendering-driver vulkan --resolution 1280x720 res://tools/shot.tscn -- "$@" 2>&1 | grep -E "SCRIPT ERROR|ERROR: Parse|at: .*gd" | head -20
