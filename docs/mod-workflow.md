# Mod Development Workflow

How to build a mod in this repo.

## Repo layout convention

```
kenshimods/
├── docs/                        # these guides
├── mods/<modname>/              # source of a mod, mirroring the game's mods/ layout
│   ├── <modname>.mod            # FCS data file (if any)
│   ├── scripts/init/…          # KenshiLua scripts (if any)
│   └── <mirrored data paths>   # asset overrides, e.g. items/..., buildings/...
├── README.md
└── CHANGELOG-<modname>.md
```

## Steps

1. **Decide the mod type**
   - Record changes (new item, building, faction tweak) → FCS `.mod`.
   - Behaviour/automation → KenshiLua script in `scripts/init/`.
   - Visual replacement → mirrored asset file under the mod folder.
2. **Prototype**
   - Data: open FCS, create a new mod file, edit records, save.
   - Scripts: write Lua against the KenshiLua bindings; test live in the in-game Script Editor (`Ctrl+Shift+L`).
3. **Install locally for testing** — copy `mods/<modname>/` into
   `~/.local/share/Steam/steamapps/common/Kenshi/mods/` and enable it in BEEP/the launcher at the correct position in the load order.
4. **Test with a clean save** — string IDs and record changes can invalidate existing saves; always verify on a fresh start.
5. **Document settings** — expose tunables in a `<modname>_settings.txt` (see `automatic-gates` pattern) rather than hardcoding.
6. **Package** — zip the mod folder keeping the structure `modname/modname.mod` + files. Distribute via Nexus, Steam Workshop, or GitHub releases.

## Load order sanity

Check `~/Downloads/kenshi_sorted_load_order.txt` for where your mod fits; conflicts are resolved by position (lower = wins). Run BEEP's conflict detection before shipping.
