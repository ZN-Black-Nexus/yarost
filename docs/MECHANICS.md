# Mechanics

Yarost is a fast hack-and-shoot arena game. Standing still gets you killed; momentum and
executions keep you alive.

## Controls

| key | action |
|-----|--------|
| WASD / Space | move / jump (air control: steer mid-jump) |
| Shift | dash (spends a charge) |
| Ctrl or C | slide; jump out of it to keep the speed |
| Left click | attack with the current weapon |
| 1 / 2 / wheel | gun / melee |
| F | glory kill a staggered enemy (only some can be) |
| V | first / third person |
| Right click | special attack: **Blast** (gun: a cone of rounds, knocks you back, 3 s cooldown) or **Whirlwind** (melee: hits all around you, 4 s) |
| Esc | pause |

## Movement

- Run speed depends on difficulty (casual 10, normal 13, intense 17).
- Acceleration is near-instant on the ground; in the air you keep steering, and speed gained
  from a slide or dash is bled off only slowly.
- **Dash charges** (3, or 4 on intense) recharge one at a time.
- **Slide** boosts you to 1.6x run speed for about 0.8 s and drops the camera.

## KILL mode

The fourth difficulty. You cannot be damaged and dashes never run out, with run speed 19, double
attack speed and swarms 2.5x the normal size. It is for letting off steam, not for challenge.

## Stagger and glory kills

Only **some** enemies can be glory-killed: about 40% of grunts, 75% of brutes and 15% of crawlers,
decided when each one spawns. Only those get dazed and marked; the rest fight until they die.

- When an enemy's health falls to the stagger threshold (30% of max, 40% on casual) it is
  **staggered** once: an orange marker appears above it, it slows to 20%, and it stops attacking
  for a few seconds.
- Press **F** with a staggered enemy in front of you and within 5.5 units (the prompt
  "[F] GLORY KILL" appears): you lunge in, execute it, and are **invulnerable** during the
  animation, with a brief hit-stop and a burst of particles.
- A glory kill heals you (casual 20, normal 25, intense 30 hp) on top of any normal kill heal, so
  on intense you can chain executions to stay alive.
- Staggered enemies can still be killed normally; if you wait too long the stagger wears off,
  and an enemy only staggers once.

**Variety.** The kill depends on what you do: the weapon in hand (and a melee weapon's style),
the body part your crosshair is on when you press F (look at the head, torso, legs or an arm side),
and your approach (facing them, from behind, or in the air). The prompt names the kill you will do,
for example "[F] GLORY KILL - Leg Sweep". Examples: beheading, skull split (overhead weapons),
waist cut (wide weapons), back stab, throat slit, plunge from the air, and for guns face shot, knee
shot, arm shot, double tap, behind the head and point down. Mods can add more (see MODDING.md).

## Impact feedback ("juice")

Everything below is generic code, so it works with any theme's models and animations:

- **Camera shake** scales with the impact: shots, melee swings (more when they connect), kills,
  taking damage, dashes and especially glory kills. **FOV kicks** on dashes and slides.
- **Hits** flash the enemy white, pop its scale and spray blood-red sparks; **kills** spray gore and
  fling the body away from you, tumbling (models with a `death` animation play it instead).
- **Gun:** muzzle flash with a light, viewmodel recoil, glowing tracer bullets, sparks on impact.
- **Melee:** a slash arc across the view and a short hit-stop when it connects.
- **Getting hurt** flashes the screen red.
- **Sound:** shots, swings, hits, kills, glory kills, dashes, damage and a "glory ready" ping.
  The sounds are synthesised by `tools/gen_sfx.py` (edit the recipes and re-run to retune them);
  the volume is in Options and saved.

## Tuning

Every number above that depends on difficulty lives in `data/difficulties.cfg`. Movement and
glory constants (dash speed, slide time, glory range, shake and FOV kick strength, ...) are at the top
of `scripts/player.gd`; hit-stop strength is in `scripts/juice.gd` and the per-hit effects are in
`scripts/enemy.gd`.
