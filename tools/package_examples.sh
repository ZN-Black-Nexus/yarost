#!/usr/bin/env bash
# Zips each example mod into dist/mods/, ready to drop into the game's mods folder.
cd "$(dirname "$0")/.."
python3 -I - <<'PY'
import os, zipfile
os.makedirs("dist/mods", exist_ok=True)
for name in sorted(os.listdir("examples/mods")):
    with zipfile.ZipFile(f"dist/mods/{name}.zip", "w", zipfile.ZIP_DEFLATED) as z:
        for root, _, files in os.walk(f"examples/mods/{name}"):
            for f in sorted(files):
                p = os.path.join(root, f)
                z.write(p, os.path.relpath(p, "examples/mods"))
    print(name)
PY
