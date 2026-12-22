# Making a mod

A mod is a **folder, or a .zip of that folder**, containing plain files: `.cfg`, `.glb`/`.gltf`
(+ `.bin`), `.png`/`.jpg`/`.webp`, `.ogg`/`.wav`, `.txt`/`.md`. You do not need the Godot editor,
and you do not write code. Anything that could run code (scripts, `.tscn`, `.tres`, `.pck`,
libraries) makes the whole mod be refused.

The examples in `examples/mods/` are complete and small. Copy one.

## The easy way: the in-game Mod Maker

Main menu, **MOD MAKER**. Pick what to make (weapon, character, enemy or arena), pick something
to start from, change the numbers, and press **Save and test now**: you are in a fight with your
creation in seconds. **Choose file...** copies your own model or image into the mod. **Export .zip**
gives you a file to share. It writes the same `.cfg` files described below, into your mods
folder, so you can mix it with hand editing any time. Settings with a "change" box are left at
the game's default until you tick it.

## Installing

Open **Mods & Loadout** on the main menu, press **Open mods folder**, drop the folder or zip in,
press **Rescan**. Choose arena, character and weapons on the main menu; **Use its theme** switches the look. A `mods`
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
  characters/*.cfg     ; playable characters
  enemies/*.cfg        ; new enemies
  arenas/*.cfg         ; levels, with their own sky
  glory/*.cfg          ; glory kills
  loadouts/*.cfg       ; ready-made setups shown as cards on the main menu
  sounds/*.wav|ogg     ; replace gun, swing, hit, kill, glory, dash, hurt, stagger
```

A mod may contain any mix of these. Misspelled settings are reported in the Mods menu.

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

## Weapon feel

```ini
[feel]
windup=3.2             ; 1 = normal. Above 1.2 the hit lands when the blade does, not instantly
strike=1.9
recovery=2.2
shake=2.4              ; 0-4
hitstop=2.6            ; 0-4
pitch=0.55             ; sound pitch
sound="my_swoosh"      ; a file in your sounds/ folder
```

## Characters

```ini
[character]
name="Moonwalker"
description="..."
model="body.glb"       ; optional; with rig="humanoid" it needs no animations
rig="humanoid"
color=Color(0.8, 0.85, 0.95, 1)

[body]
height=1.0             ; 0.4-3 (2.0 = twice as tall)
width=1.0

[movement]             ; multipliers, 1 = normal
speed=1.0
jump=1.0
gravity=0.5
air_jumps=3
dash_power=1.0
dash_charges=-1        ; -1 = whatever the difficulty says

[stats]
health=1.0
damage=1.0

[abilities]
wall_jump=false
glide=true             ; hold jump while falling
ground_pound=false     ; slide in mid-air
pound_damage=30
pound_radius=4.0
regen=0.0              ; health per second
lifesteal=0            ; health per melee kill
```

## Enemies

```ini
[enemy]
name="Titan"
base="heavy"           ; basic, heavy or crawler: hitbox, animations and defaults
model="titan.glb"      ; optional
rig="humanoid"
scale=2.2
color=Color(0.15, 0.45, 0.2, 1)

[stats]                ; leave out to keep the base's numbers
health=300
speed=3.5
damage=40
attack_range=1.8
attack_cooldown=1.4
knockback_resist=0.0
glory_chance=1.0

[spawn]
weight=0.25            ; how common (built-ins are 1)
first_wave=3
only=false             ; true: replaces the built-in enemy of the same base
```

## Arenas

```ini
[arena]
name="Moon Base"

[floor]
size=90.0
floor_color=Color(0.55, 0.55, 0.6, 1)
floor_texture="floor.png"
tile=5.0

[sky]
sky_image="sky.png"    ; 2:1 panorama, or two colours:
sky_top_color=Color(0, 0, 0.01, 1)
sky_horizon_color=Color(0.05, 0.07, 0.14, 1)

[light]
sun_color=Color(1, 1, 1, 1)
sun_energy=1.6
sun_angle=Vector3(-50, 30, 0)
ambient_color=Color(0.4, 0.4, 0.5, 1)
ambient_energy=0.8
fog_color=Color(0.03, 0.03, 0.06, 1)
fog_density=0.001

[walls]
height=4.0             ; 0 = no walls
color=Color(0.3, 0.32, 0.38, 1)

[geometry]
gravity=0.45
player_spawn=Vector3(0, 0, 0)
boxes=[[Vector3(-10, 1.5, -10), Vector3(8, 3, 8)]]          ; [centre, size, colour?]
pads=[[Vector3(6, 0, -8), 18.0]]                            ; jump pads: [position, strength]
model="level.glb"      ; optional modelled level; its surfaces become solid
```

Enemies walk straight at the player and hop obstacles; they cannot path around mazes.

## Glory kills

Each glory kill is one file in `glory/`. The game picks the most specific one that fits what the
player is doing: the weapon, the melee style, the body part the crosshair is on, and the approach
(front, from behind, in the air). Ties are picked by `weight`, never the same one twice in a row.

```ini
[glory]
name="Beheading"

[match]                ; "any" matches everything; more specific matches win
weapon="melee"         ; any, melee, gun
melee_style="any"      ; any, combo, stab, wide, overhead
zone="head"            ; any, head, torso, legs, arm
approach="any"         ; any, front, behind, air
weight=1.0

[effect]
gore="head"            ; none, head, arm, leg, legs, gut, halve, crush, cleave
heal=1.0               ; times the normal glory-kill heal

[timing]
impact=0.27            ; seconds until the blow lands
duration=0.85          ; the whole thing (you are invulnerable meanwhile)
distance=1.05          ; how close you stand

[camera]
look="head"            ; auto, head, torso, legs
crouch=0.0             ; 0-1, drop the view
shake=0.9
fov=10.0

[motion]               ; the weapon's path: [seconds, position, rotation degrees, ease] or [seconds] to hold
moves=[[0.22, Vector3(0.55, -0.08, -0.36), Vector3(26, -85, -82), "out"], [0.05, Vector3(0.05, -0.14, -0.66), Vector3(24, 0, -88), "snap"], [0.12]]
```

Eases: `smooth`, `out`, `in`, `snap` (sudden), `pop`. Positions are in front of the camera
(x right, y up, -z forward). Easiest start: copy a built-in one in the Mod Maker (Glory kill) and
change numbers. `gore` removes bones named in the theme's `[execution]` section (head_bone,
arm_l_bone, arm_r_bone, leg_l_bone, leg_r_bone, torso_bone); a model without them still gets the gibs.

## Loadouts (the cards on the main menu)

A loadout is a ready-made way to play: it bundles a character, an arena, weapons and a theme under
one name and picture, so players pick one card instead of five dropdowns. Installing a mod with
loadouts adds cards. A card only shows if everything it names is installed and enabled.

```ini
[loadout]
name="Moonwalk"
description="Low gravity, three extra jumps, a black sky."
preview="card.png"      ; optional picture (about 16:9). Without one the card gets a coloured letter

[pick]
character="moonwalker" ; plain names mean the game's own item, else one from the same mod
arena="moon"
melee="sword"          ; "" = leave the player's choice alone
gun="pistol"
theme=""
```

Put it in `loadouts/`. A good card has a clear name and one sentence that says what is different.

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
- A theme only changes looks (numbers go in `enemies/*.cfg`). Size your model to the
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

- No scripting: mods are data only, so an ability, special move or swing style must be one the
  game already has.
- Difficulty presets, HUD, menus and music are not moddable yet.
- The loadout has one melee and one ranged slot.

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
