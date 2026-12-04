#!/bin/bash
export VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json
xvfb-run -a -s "-screen 0 1280x720x24" timeout 300 godot --path /home/claude/life-game --rendering-driver vulkan --resolution 1280x720 res://tools/autotest.tscn -- "$@" 2>&1 | grep -vE "^\s*$|Leaked|leaked|PagedAllocator|resources still|RID alloc|ObjectDB|at: (~|cleanup|clear)" | head -60
