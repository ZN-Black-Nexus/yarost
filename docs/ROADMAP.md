# Roadmap ideas (not scheduled)

## Co-op
Not being built yet. Two flavours wanted:

- **Co-op**: fight the waves together.
- **Competitive co-op**: same arena, same waves, whoever kills more wins.

Worth keeping in mind meanwhile: score kills per player rather than globally, and avoid new code
that assumes exactly one node in the `player` group (current enemy AI, HUD and glory kills do).
Loadouts and mods would need to match between players.

## Steam Workshop
Mods are already plain folders (see MODDING.md). Workshop support is: add the subscribed item
folders to `ModRegistry.extra_dirs`, plus an upload button. Needs a Steam app id and a Steamworks
binding, which must be checked against the project's libre licensing.
