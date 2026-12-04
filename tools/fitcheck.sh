#!/bin/bash
# renders each weapon in its pose from two angles into /tmp/fit.png
cd /home/claude/life-game
L=("pistol,pistol/pistol_idle,0" "rifle,rifle_8_way/idle_aiming,0" "shotgun,rifle_8_way/idle_aiming,0" "sniper,rifle_8_way/idle_aiming,0" "axe,pro_melee_axe/standing_idle,0" "crowbar,pro_melee_axe/standing_idle,0" "bat,pro_melee_axe/standing_idle,0" "knife,pro_melee_axe/standing_idle,0")
i=0
for c in "${L[@]}"; do
  for v in side left; do VIEW=$v DIST=${DIST:-1.4} tools/render.sh $v "$c" >/dev/null; cp /tmp/shot_$v.png /tmp/fit_${i}_$v.png; done; i=$((i+1))
done
python3 - <<'PY'
from PIL import Image, ImageDraw
W=420;H=300
out=Image.new('RGB',(W*4,H*4))
for i in range(8):
  for j,v in enumerate(['side','left']):
    im=Image.open(f'/tmp/fit_{i}_{v}.png').crop((280,100,1000,610)).resize((W,H))
    ImageDraw.Draw(im).text((6,6),f'{i} {v}',fill=(0,0,0))
    out.paste(im,((i%2)*2*W+j*W,(i//2)*H))
out.save('/tmp/fit.png')
PY
