# Life Game

Realistic-physics third-person action game for Android, built in Godot 4.4.
Right now it's a **testing ground** for movement, guns, melee and animation feel.

## Install & updates
- First install: download `life-game.apk` from the latest [release](../../releases/latest).
- After that, updates arrive **over the air**: every push to `main` runs
  `.github/workflows/release.yml`, which publishes `game.pck` + `version.json`.
  The app checks the latest release at launch, downloads the new pack and
  runs it. Settings → *Check for update* triggers it manually.
- If a change needs a new APK (engine upgrade, new permission), raise
  `MIN_APK` in the workflow; older installs then show a "new APK needed" note.

## Testing ground zones
| Zone | Where | What |
|---|---|---|
| Spawn + weapon table | centre | all weapons |
| Movement | north | ramps 10–50°, stairs, jump boxes, 4.5 m / 7 m drops, crouch tunnel |
| Shooting range | east | 10/25/50/100 m boards, hinged steel plates, cans, barrels |
| Physics | west | crate pyramid, barrels, dominoes, heavy/light boxes, wrecking ball, seesaw |
| Melee yard | south | reacting dummies (ragdoll on heavy hits), hanging heavy bags |
| Zombies | south-east | pen with walkers and runners; "+3 Zombies" spawns more |
| Characters | north-west | all 34 characters playing clips |

The **Anims** button opens a browser for every clip on every character.

## Controls
Touch: left stick (push past ~60% to run), drag right side to look, FIRE/ATTACK
(drag while holding to steer), AIM, JUMP, CROUCH, SPRINT, RELOAD/HEAVY, NEXT WEAPON.

Desktop: WASD, mouse, LMB fire/attack, RMB aim, Shift sprint, Alt walk, Space jump,
C crouch, R reload, F heavy attack, 1–9 weapons, G zombies, T slow-mo, X ragdoll, Tab anims.

## Asset pipeline
- `assets/anims_src/<pack>/*.fbx` — Mixamo clips (not shipped).
- `tools/bake_anims.gd` bakes them into `assets/anims/<pack>.res`: keeps hip
  position + bone rotations (works on every body size), strips forward drift
  from loops and records each clip's real speed so blend spaces match ground
  speed (no foot sliding).
- `tools/melee_timing.gd` measures each attack's wind-up, impact frame(s) and
  recovery from the striking limb's speed → `assets/anims/melee_timing.json`.

```
godot --headless --path . -s tools/bake_anims.gd
godot --headless --path . -s tools/melee_timing.gd
```

`android/debug.keystore` is a throwaway debug key so every CI build is
signed the same way and installs over the previous one. Swap in a private
key (as a repo secret) before publishing anywhere.
