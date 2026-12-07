# 灶台乱斗 — Lobby integration (Godot 4.3)

## What changed
- Added `zt_lobby.tscn` + `scripts/zt_lobby.gd` as a new original 3D kitchen lobby.
- Set `zt_lobby.tscn` as the project startup scene.
- Preserved the existing stage-select implementation by adding `zt_select.tscn`, which points to the original `scripts/zt_menu.gd`.
- The lobby's main battle button opens the preserved stage-select scene; the stage-select scene still routes into the existing `zt_game.tscn` gameplay.
- Uses the project's existing animated GLB hero (`assets/zt/chef.glb`, idle animation) and cat (`assets/kitchen/m/cat_walk.glb`, slowed walk animation).
- Kitchen set dressing is generated with lightweight Godot primitive meshes and warm/cool lighting. UI is built from independent Godot Controls rather than a flattened screenshot.

## Intentionally unchanged
- `scripts/zt_game.gd`
- `zt_game.tscn`
- `scripts/kitchen3d.gd`
- Gameplay routes, tower placement, tower logic, enemy logic, and stage progression logic.

## Validation status
- Project archive unpacked and asset references checked locally.
- Main-scene and stage-select scene paths checked.
- **Not yet run in Godot:** this execution environment has no Godot 4.3 binary installed, and the official engine download could not be reached from this environment. Therefore this archive is an implementation handoff, not a claimed runtime-verified build. No genuine Godot screenshot is included.

## First runtime verification steps
1. Open this folder in Godot 4.3 (GL Compatibility).
2. Import project assets and run `zt_lobby.tscn`.
3. Verify GLB facing/scale and animation playback, then check UI clipping at 1280×720 and a phone aspect ratio.
4. Press 出战; confirm it opens the original stage-select screen, then launch Level 1 and confirm gameplay remains unchanged.
