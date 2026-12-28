# Mod brief: Beastforge Weaponry

**Idea:** Extend BBgoat's Beastforge (Steam Workshop id 3282759164, installed
locally at `workshop/content/233860/3282759164/` — `BBGoatsBeastforge.mod`,
`Buildings/`, `Items/`) from *armour* made of animal scraps to **weapons**
made of the same animal scraps.

## How Beastforge works (reference mechanics)

- Kill beak things, bonedogs, garru, skimmers, leviathans, swamp turtles → loot
  **"scraps"** from the corpses.
- Research beastforge technologies in a new tab on a level-1 research bench.
- Build per-animal benches from the "Beast Armour Crafting" building category
  (scrollable bench types, placeable indoors and outdoors — craft on the go).
- Craft with matching scraps; quality scales with armour smithing skill.
- Balance: decent but deliberately not too strong; leviathan gear is end-game
  and needs several kills for a full set.

## What this mod adds

Same scraps, new weapon recipes on the same benches:

| Animal | Scrap | Weapon |
|---|---|---|
| Bone dog | bone scraps | Bone Club, Bone Spear |
| Beak thing | thick bone | Beak Bone Axe |
| Garru | tusks | Tusk Hammer |
| Skimmer | chitin blades | Chitin Dagger, Chitin Javelin |
| Swamp turtle | shell + bone | Shell Mace |
| Leviathan | leviathan bone | Leviathan Greatsword (end-game, needs scraps from several kills) |

## Design constraints

- **Soft dependency on Beastforge** for scraps and benches; if Beastforge is
  not installed, the mod must be able to define its own scraps/benches so it
  still works standalone.
- Early-game viable, deliberately balanced to vanilla tiers (same philosophy
  as Beastforge: "not too valuable, don't break the economy").
- Weapon quality scales with **weapon smithing** skill (mirroring Beastforge's
  armour smithing scaling).
- Research in the beastforge tab; benches in the Beast Armour Crafting category
  (or a new " Beast Weapon Crafting" category if standalone).

## Deliverables for a job on this mod

1. `records/weapons.json` — item spec per weapon: name, type, stats
   (damage, durability, weight), required scrap items and counts, required
   bench, smithing skill.
2. `records/benches.json` — benches/buildings, category, cost.
3. `<modname>_settings.txt` — tunables: enabled animals, damage scaling,
   scrap costs (KEY=value, clamped values). One grammar: blank line, whole-line
   `#` comment, or `KEY = value` with no `#` in the value (quoted values allowed,
   `LOG_FILE=""` disables the report). `./scripts/validate.sh` enforces it and
   `scripts/init/beastforge-weaponry.lua` is the parser that implements it.
4. `scripts/init/*.lua` only if behaviour beyond records is needed
   (KenshiLua bindings: see docs/kenshilua-scripting.md) — **done**:
   `scripts/init/beastforge-weaponry.lua` reads, clamps and reports the settings
   file at game start. The record-level tunables (damage, durability, scrap cost,
   skill floor, research gate) stay in the records, because KenshiLua exposes no
   item-record or recipe setters.
5. README with load-order placement: put in the **[Armor/weapons]** section,
   *after* `BBGoatsBeastforge.mod`.

Run `./scripts/validate.sh` before the PR; it must pass.
