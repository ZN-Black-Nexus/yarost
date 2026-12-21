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

## Scripted mods (sandboxed)

Data-only mods can only combine abilities the game already has. For genuinely new behaviour
(a grappling hook, a new enemy AI) the plan is a sandboxed runtime: mods ship WebAssembly modules,
run by a small host that exposes a fixed, capability-based API (spawn a projectile, read the
player's position, apply damage...) with no file, network or OS access and hard limits on time
and memory. Never GDScript or native code from a mod. Open questions: which wasm runtime embeds
cleanly on both x86_64 and aarch64 (a Rust GDExtension around wasmtime or wasmi is the likely
route), and the host API surface. Workshop mods would run under the same sandbox.
