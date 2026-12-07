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

[environment]
sky="sky.png"
ground_texture="ground.png"
ground_uv_scale=400.0     ; texture repeats per 2000-unit ground; 400 = 5-unit tiles
ground_color=Color(1, 1, 1, 1)   ; optional tint
```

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

Missing animations are skipped silently, so a static model works too.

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
- Levels (beyond sky and ground) are not themeable yet.
