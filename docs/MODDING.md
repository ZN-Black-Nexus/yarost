# Making a mod

A mod is a **folder, or a .zip of that folder**, containing plain files: `.cfg`, `.glb`/`.gltf`
(+ `.bin`), `.png`/`.jpg`/`.webp`, `.ogg`/`.wav`, `.txt`/`.md`. You do not need the Godot editor,
and you do not write code. Anything that could run code (scripts, `.tscn`, `.tres`, `.pck`,
libraries) makes the whole mod be refused.

The examples in `examples/mods/` are complete and small. Copy one.

## Installing

Open **Mods & Loadout** on the main menu, press **Open mods folder**, drop the folder or zip in,
press **Rescan**. Choose weapons at the bottom; **Use its theme** switches the look. A `mods`
folder next to the game executable also works. Mods cannot be changed during play.

Steam Workshop (planned) will deliver these same folders, so there is no second format.

## mod.cfg (required)

```ini
[mod]
id="giant_scythe"      ; lowercase letters, digits, _ ; must be unique
name="Giant Scythe"
version="1.0"
author="you"
license="CC0-1.0"      ; required. Only ship assets you have the right to share
api=1                  ; mod format version
description="..."
```

```
giant_scythe/
  mod.cfg
  weapons/             ; any number of weapons
    scythe.cfg
    scythe.glb
  theme.cfg            ; optional: makes the mod a theme too
  enemies/basic.glb    ; optional theme models
```

## Weapons

One `.cfg` per weapon. Every key has a default, so write only what you care about. You give a
model and numbers; the game supplies the arms and the swing animation.

```ini
[weapon]
name="Giant Scythe"
slot="melee"           ; melee or gun
model="scythe.glb"     ; next to this file. Leave out to reuse the theme's weapon model
model_scale=1.0
blade_axis="-z"        ; which way the model points: -z +z +y -y +x -x (try +y from Blender exports)
model_offset=Vector3(0, 0, 0)

[stats]
damage=45              ; 1-500 (per pellet for guns)
cooldown=0.85          ; seconds, 0.05-10
range=4.5              ; melee reach, 0.5-12
arc_degrees=100.0      ; melee: half-width of the swing cone
knockback=10.0

[melee]
style="wide"           ; combo (three cuts), stab (quick thrusts), wide (huge sweeps), overhead (slams)
two_handed=true
length=1.7             ; visible length: sets the trail; over 1.2 it is carried lower
off_hand=0.32          ; where the second hand holds, along the handle (+ toward the butt)

[gun]
speed=170.0
pellets=1              ; 8 makes a shotgun
spread_degrees=0.0
auto_fire=false        ; true: hold to shoot
recoil=0.0             ; pushes you back
color=Color(1, 0.85, 0.4, 1)

[special]              ; right click
type="whirlwind"       ; melee: whirlwind or none. gun: blast or none
cooldown=6.0
damage=60              ; whirlwind
range=5.5              ; whirlwind
knockback=14.0         ; whirlwind
pellets=9              ; blast
spread_degrees=5.0     ; blast
recoil=14.0            ; blast
```

Model convention: the hand grip at the origin, the business end along **-Z** (or say otherwise
with `blade_axis`). Units are metres.

## Themes

A theme changes the look. The easiest kind builds on a built-in one and only writes what differs:

```ini
[info]
name="Blood Moon"
base="ual"             ; inherit its models, animations and settings

[environment]
ground_color=Color(1, 0.45, 0.4, 1)

[gameplay.enemies/basic]
glory_chance=0.8       ; how often this enemy can be glory-killed (0-1)
```

## Changing the floor and environment

Three levels, use whichever you need:

1. **Re-skin the default floor**: `ground_texture`, `ground_uv_scale`, `ground_color`.
2. **Re-light the world**: sky, fog, ambient and sun keys above.
3. **Bring your own level**: set `level="level.tscn" (built-in packs only)`. Its root can be any `Node3D` and is added
   to the world as `Level`. Use `StaticBody3D` + collision shapes for anything solid (floors,
   walls, props). If it has its own floor, also set `hide_default_ground=true`.
   - Add a `Marker3D` named **`PlayerSpawn`** anywhere inside it to choose where the player
     starts. Enemy waves spawn 10-20 units around the player, so keep that much walkable space
     (and walls beyond it) around the spawn.
   - Gameplay does not read anything else from the level, so levels are free-form.

`mods/example_arena/` is a complete environment-only example (own floor, walls, pillars, lighting
and spawn); `mods/example_blocky/` shows props, fog and textures.

## Enemy models

Enemy type ids are generic: `basic`, `heavy`, `crawler`. A model is a `.glb`/`.gltf` file
(`.tscn` only for built-in packs).

- **Origin at the feet**, facing **-Z** (Godot's forward). The game positions it inside the
  enemy's collision capsule and turns it toward the player.
- Gameplay (health, speed, damage, hitbox) is **not** part of a theme. Size your model to the
  hitbox: basic 0.8 x 1.8, heavy 1.1 x 2.2, crawler 0.8 x 0.9 (width x height, in units).
- Include an `AnimationPlayer` anywhere under the root with these animations (exact names):

| name     | when it plays                                   |
|----------|-------------------------------------------------|
| `idle`   | no target                                       |
| `walk`   | chasing                                         |
| `attack` | each melee hit                                  |
| `hurt`   | took non-lethal damage                          |
| `death`  | died; the enemy stays until it finishes, then is removed |

Optional extra enemy animations (also skipped silently when missing):

| name      | when it plays                                                     |
|-----------|-------------------------------------------------------------------|
| `stagger` | looping daze while the enemy is staggered (glory-killable)         |
| `glory`   | played instead of `death` when the enemy is executed by a glory kill |

Missing animations are skipped silently, so a static model works too.

## Animations

A model can bring its own animations. If they have other names than ours, map them:

```ini
[animations.enemies/basic]
walk="SkeletonArmature|Skeleton_Running"
[speeds.enemies/basic]
attack=2.0
```

**Or bring none at all.** If your character is rigged on the same skeleton as Quaternius'
Universal Base Characters (CC0), add this and it gets walking, attacking, dying and the rest for
free:

```ini
[rig.enemies/basic]
set="humanoid"
```

The Mods menu tells you if the skeleton does not match. Static models with no skeleton also work;
they just do not animate.

## Player and weapon models

Same rules as enemy models (origin at the feet / hand, facing -Z, optional `AnimationPlayer`).
Everything is optional: a missing model keeps the placeholder, a missing animation is skipped.

| file                     | used for                                   | animations (exact names)                              |
|--------------------------|--------------------------------------------|-------------------------------------------------------|
| `player/body.glb`       | third-person body (hidden in first person) | `idle` `walk` `jump` `shoot` `melee` `hurt` `death` (+ optional `dash`) |
| `weapons/gun.glb`       | first-person gun                           | `idle` `attack` `equip`                               |
| `weapons/melee.glb`     | first-person melee weapon                  | `idle` `attack` `equip`                               |

How they play: `idle`/`walk`/`jump` follow movement automatically; `shoot`, `melee`, `hurt` and
`dash` are one-shots that locomotion will not interrupt; `death` plays once and stays. Weapon
`attack` plays on each shot/swing (if a weapon has no `attack`, the built-in swing is used),
`equip` plays on weapon switch, and `idle` should loop (the game returns to it after any other
animation). Weapon models sit where the placeholder box is, so author them around their own origin.

## Checking your pack

Run the validator from a script or the editor's script console:

```gdscript
print(ThemeLoader.validate_theme("my_theme"))   # [] means no problems
```

`./run_tests.sh` also validates the bundled themes.

## Current limits

- No scripting: mods are data only.
- Enemy health, speed and damage are not moddable yet, and mods cannot add new enemy types,
  new special moves, new swing styles or custom sounds.
- Custom levels (`level="level.tscn"`) work for built-in packs only, since `.tscn` files can carry
  code.
- Loadout has one melee and one ranged slot.

## First-person arms

If the theme's `player/body` model is a skinned humanoid, first person shows its arms, cut out of
the mesh and posed by IK so they hold the weapons. No extra assets are needed. Bone names default
to `upperarm_r`, `lowerarm_r`, `hand_r` (and `_l`), with the hands in a T-pose, thumbs forward.

```ini
[viewmodel]
body="player/body"          ; model to take the arms from
arm_r=["upperarm_r", "lowerarm_r", "hand_r"]
arm_l=["upperarm_l", "lowerarm_l", "hand_l"]
fist_anim="Idle"            ; finger pose is copied from the first frame of this animation
```

A model without those bones simply shows the weapon with no arms.
