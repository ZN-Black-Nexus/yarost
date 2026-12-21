# Making a theme pack

Yarost's gameplay never mentions what enemies *are*. Everything visual comes from a **theme pack**:
a folder in `res://mods/`. Copy `mods/example_blocky/` to start.

## Selecting the active theme

Edit `mods/active_theme.cfg`:

```ini
[theme]
active="my_theme"
```

The value is the folder name under `mods/`.

## Folder layout

```
mods/my_theme/
  theme.cfg            info + environment settings (see below)
  sky.png              optional, equirectangular panorama (2:1 ratio)
  ground.png           optional, tiling ground texture
  enemies/
    basic.tscn         one model per enemy type id
    heavy.tscn
    crawler.tscn
```

Anything you leave out falls back to the built-in grey placeholders, so a pack can be partial.

## theme.cfg

```ini
[info]
name="My Theme"
description="..."
author="..."
license="CC0"            ; assets must be CC0 / CC-BY or similarly free

[environment]            ; every key is optional
sky="sky.png"            ; equirectangular panorama, OR:
sky_top_color=Color(0.05, 0.05, 0.15, 1)       ; procedural sky from two colours
sky_horizon_color=Color(0.3, 0.15, 0.3, 1)
ground_texture="ground.png"
ground_uv_scale=400.0    ; repeats per 2000-unit ground; 400 = 5-unit tiles
ground_color=Color(1, 1, 1, 1)                 ; tint
fog_enabled=true
fog_color=Color(0.15, 0.1, 0.2, 1)
fog_density=0.02
ambient_color=Color(0.3, 0.25, 0.4, 1)
ambient_energy=0.8
sun_color=Color(1, 1, 1, 1)
sun_energy=1.0
sun_rotation_degrees=Vector3(-50, 30, 0)
level="level.tscn"       ; extra geometry / a whole arena, see below
hide_default_ground=true ; remove the built-in 2000x2000 floor (use with level=)
```

## Changing the floor and environment

Three levels, use whichever you need:

1. **Re-skin the default floor**: `ground_texture`, `ground_uv_scale`, `ground_color`.
2. **Re-light the world**: sky, fog, ambient and sun keys above.
3. **Bring your own level**: set `level="level.tscn"`. Its root can be any `Node3D` and is added
   to the world as `Level`. Use `StaticBody3D` + collision shapes for anything solid (floors,
   walls, props). If it has its own floor, also set `hide_default_ground=true`.
   - Add a `Marker3D` named **`PlayerSpawn`** anywhere inside it to choose where the player
     starts. Enemy waves spawn 10-20 units around the player, so keep that much walkable space
     (and walls beyond it) around the spawn.
   - Gameplay does not read anything else from the level, so levels are free-form.

`mods/example_arena/` is a complete environment-only example (own floor, walls, pillars, lighting
and spawn); `mods/example_blocky/` shows props, fog and textures.

## Enemy models

Enemy type ids are generic: `basic`, `heavy`, `crawler`. A model is a `.tscn` whose root is a
`Node3D`.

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

## Using real model packs (FBX / glTF) and animation aliases

Godot imports `.fbx` and `.glb/.gltf` directly. Put the source files anywhere inside your theme
folder (e.g. `mods/my_theme/source/`), then make a small **wrapper scene** per slot, e.g.
`enemies/basic.tscn`: a `Node3D` root with your model instanced as a child. Use the wrapper's child
to fix scale, rotation (models usually face +Z, the game wants -Z, so rotate 180 degrees on Y) and
height. `mods/quaternius/` is a complete worked example built this way.

Real packs name animations their own way (`SkeletonArmature|Skeleton_Running`). Instead of editing
the model, map our names to theirs in `theme.cfg`, one section per slot:

```ini
[animations.enemies/basic]
idle="SkeletonArmature|Skeleton_Idle"
walk="SkeletonArmature|Skeleton_Running"
attack="SkeletonArmature|Skeleton_Attack"
death="SkeletonArmature|Skeleton_Death"
```

The section name is `animations.` plus the slot path (`enemies/<type_id>`, `player/body`,
`weapons/gun`, `weapons/melee`). Names you do not map (and the model lacks) are skipped. The game
sets loop modes itself: `idle` and `walk` loop, everything else plays once.
`ThemeLoader.validate_theme("my_theme")` reports animations that are still missing; for packs that
simply lack some (no hurt animation, say) that is expected and harmless.

Animations can also be sped up per slot, and a pack can ask for dying enemies to be flung while
their death animation plays (`fling_corpses=true` under `[info]`):

```ini
[speeds.enemies/basic]
attack=2.0
death=2.2
```

## Player and weapon models

Same rules as enemy models (origin at the feet / hand, facing -Z, optional `AnimationPlayer`).
Everything is optional: a missing model keeps the placeholder, a missing animation is skipped.

| file                     | used for                                   | animations (exact names)                              |
|--------------------------|--------------------------------------------|-------------------------------------------------------|
| `player/body.tscn`       | third-person body (hidden in first person) | `idle` `walk` `jump` `shoot` `melee` `hurt` `death` (+ optional `dash`) |
| `weapons/gun.tscn`       | first-person gun                           | `idle` `attack` `equip`                               |
| `weapons/melee.tscn`     | first-person melee weapon                  | `idle` `attack` `equip`                               |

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

- Packs are loaded from `res://mods/`, so they ship inside the game's pack file. Loading packs
  from outside the game (user folder, Steam Workshop) is a later milestone.
- There is no scripting API for mods. Packs are assets only.
- One level per theme for now; there is no level selection or multi-room logic yet.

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
