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
| F | glory kill a staggered enemy |
| V | first / third person |
| Esc | pause |

## Movement

- Run speed depends on difficulty (casual 10, normal 13, intense 17).
- Acceleration is near-instant on the ground; in the air you keep steering, and speed gained
  from a slide or dash is bled off only slowly.
- **Dash charges** (3, or 4 on intense) recharge one at a time.
- **Slide** boosts you to 1.6x run speed for about 0.8 s and drops the camera.

## Stagger and glory kills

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

## Tuning

Every number above that depends on difficulty lives in `data/difficulties.cfg`. Movement and
glory constants (dash speed, slide time, glory range, ...) are at the top of `scripts/player.gd`.
