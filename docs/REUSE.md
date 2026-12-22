# Reusable pieces (bookmark)

Tagged `bookmark/physics-models-v0.11` so these can be lifted into other games. All are plain
GDScript for Godot 4.x with no dependency on the theme names; only the first group needs
`res://data/` configs.

## Movement and combat feel
- `scripts/player.gd`: first-person controller: snappy ground/air acceleration, dash charges,
  slide, air jumps, wall jump, glide, ground pound, coyote time, screen shake/FOV kicks, character
  scaling (size changes capsule, reach and camera together), melee reach judged against tall/short
  bodies, staged glory kills.
- `scripts/bullet.gd`: swept-ray tracers (fast bullets that never tunnel), two-segment sweep from
  eye to muzzle to target.
- `scripts/juice.gd`: gibs, blood splats, hit-stop helpers.
- `scripts/enemy.gd`: melee chaser with stagger, knockback, hop-over-obstacles, glory-kill hold.

## Models and animation
- `scripts/model_loader.gd`: runtime glTF loading, a PackedScene cache, and retargeting of one
  shared animation library onto any humanoid skeleton (`attach_rig`, rigs in `data/rigs/*.cfg`).
- `scripts/fp_arms.gd`: first-person arms cut from a full humanoid mesh with two-bone IK to the
  weapon grips.
- `scripts/viewmodel.gd`: procedural weapon swing/recoil/bob driven by numbers, no authored clips.
- `scripts/blade_trail.gd`, `scripts/bone_hider.gd`: blade trails, hide bones (head) per view.
- Third-person weapons: `Player._attach_hand_weapons` (BoneAttachment3D on the hand bone).

## Data-driven content and mods
- `scripts/content_defs.gd` + `weapon_defs.gd`: one schema per kind drives defaults, validation
  and the in-game maker form. `scripts/mod_registry.gd`: safe folder/zip mods (no code, path checks).
- `scripts/mod_maker.gd`, `mod_maker_menu.gd`: forms generated from the schemas.
- `scripts/ui_style.gd`: a whole UI theme built in code, plus an animated shader backdrop.
