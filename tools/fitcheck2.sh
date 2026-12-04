#!/bin/bash
# long guns: support-hand grip from left side, top and behind -> /tmp/fit2.png
cd /home/claude/life-game
L=("rifle,rifle_8_way/idle_aiming,0" "shotgun,rifle_8_way/idle_aiming,0" "sniper,rifle_8_way/idle_aiming,0")
i=0
for c in "${L[@]}"; do
  for v in left top back; do VIEW=$v DIST=1.1 tools/render.sh $v "$c" >/dev/null; cp /tmp/shot_$v.png /tmp/fit2_${i}_$v.png; done; i=$((i+1))
done
python3 - <<'PY'
from PIL import Image, ImageDraw
W=560;H=400
out=Image.new('RGB',(W*3,H*3))
for i in range(3):
  for j,v in enumerate(['left','top','back']):
    im=Image.open(f'/tmp/fit2_{i}_{v}.png').crop((200,40,1080,670)).resize((W,H))
    out.paste(im,(j*W,i*H))
out.save('/tmp/fit2.png')
PY
