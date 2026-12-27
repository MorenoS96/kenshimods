# Kenshi Mod Basics

## The two layers of a mod

1. **Data layer** — a `.mod` file (created by the Forgotten Construction Set, FCS) containing edited game records (items, buildings, factions, characters, dialogue…).
2. **Asset layer** — any file from the game's `data/` folder re-created under `mods/modname/` with the **same path and filename** silently overrides the vanilla file.

From the game's own `mods/readme.txt`:

> All mods will be in this folder, with the structure `mods/modname/xxxx`. In your modname folder will be your `modname.mod` file and a directory structure matching the one in `/data/` if you want to override any art files.
>
> Example: to replace `C:\kenshi\data\buildings\materials\construction.dds`, ship `C:\kenshi\mods\modname\buildings\materials\construction.dds` plus `modname.mod`.

So a mod is literally: **a `.mod` file + an optional mirror of `data/` paths**.

## Where things live (this install)

```
~/.local/share/Steam/steamapps/common/Kenshi/
├── data/                    # vanilla game data (gamedata.base, Newwworld.mod, Dialogue.mod, rebirth.mod, meshes/, items/, ...)
├── mods/                    # all mods go here: mods/<modname>/<modname>.mod [+ mirrored data files]
├── mods/mods.cfg (data/mods.cfg)  # the active load order list, one .mod name per line
├── forgotten construction set.exe / RE_Kenshi.exe   # editor + mod-loader launcher
└── save/                    # saves
```

## Load order — the golden rules

- Mods **lower** in the list **overwrite** mods above them. The last mod that touches a record wins.
- Total world overhauls are mutually incompatible — pick one.
- Compatibility patches go *after* the mods they patch.
- Typical section order (from the community guide, see `~/Downloads/kenshi_load_order_guide.md`):
  1. UI / graphics / performance
  2. Animations
  3. Races (unlock → add → cosmetics → stat edits)
  4. Game starts & new characters/NPCs/animals
  5. Faction edits
  6. Buildings
  7. Armor / weapons (inventory edits last)
  8. Overhauls & world changes
  9. Patches

Use **BEEP Kenshi Mod Manager** (installed at `beepModManager/`) for category-based sorting, conflict detection and AI-assisted sort; it writes the order into `mods.cfg`.

## Creating a mod the quick way

1. Open the FCS (Steam library → Kenshi → "Forgotten Construction Set", or `forgotten construction set.exe`).
2. On the start screen keep the core files ticked (`gamedata.base`, `Newwworld.mod`, `Dialogue.mod`, `rebirth.mod`) and click **Create new mod file**.
3. Name it something unique and descriptive (`StarWars.mod`, not `myMod.mod`).
4. Edit records, hit **Save**. A `mods/<name>/` folder is generated.
5. Enable it in the launcher (or BEEP) below/above the right mods.

## Converting old (pre-0.92) mods

Copy the `.mod` file from `data/` into `mods/modname/` — that's it.

## What the FCS can and cannot touch

- Can edit: items, buildings, characters, factions, dialogue, towns, quest records — basically all data records.
- Cannot edit: terrain and visual effects. Meshes/animations are asset overrides (drop files into the mirrored path, e.g. `mods/modname/characters/meshes/...`).
