# Changelog — Beastforge Weaponry

## 0.3 — settings file and record test (2026-12-27)

- **`mods/beastforge-weaponry_settings.txt`**: 13 `KEY=value` tunables (per-animal
  enable flags, damage/durability/scrap-cost scales, skill floor, research gate,
  standalone mode, log file) with declared clamp ranges. A KenshiLua init script
  reads it; that script is still TODO.
- **`scripts/test-records.py`**: checks the record specs parse, every weapon has
  the fields an FCS item record needs, scrap counts still match the seed, bench
  names referenced by weapons exist, and every settings key is present and inside
  its range.

## 0.2 — records complete (2026-12-27)

Still no `beastforge-weaponry.mod` binary (a human builds it in the FCS, see
`mods/beastforge-weaponry/README.md`).

- **8 complete weapon records** in `mods/beastforge-weaponry/records/weapons.json`:
  real Beastforge scrap names, bench, skill, scrap count, `bfw_*` string IDs, cut/blunt
  multipliers, reach, weight and value, with vanilla placeholder meshes.
- **12 bench records** in `records/benches.json`: references to Beastforge's six
  `Beast Armour Crafting` benches plus six `standalone_only` `Beast Weapon Crafting`
  fallbacks.
- **validate.sh** now validates `records/*.json` against this schema, accepts
  `KEY = value` settings lines, `#` comments and blank lines, checks settings files
  nested anywhere in the mod dir, and counts Lua blocks elseif-aware.
- **Still TODO:** real meshes, the `.mod` binary, Lua companion scripts.

## 0.1 — record spec stubs (2026-12-27)

Record-spec release only: no `beastforge-weaponry.mod` binary yet (a human builds it
in the FCS, see `mods/beastforge-weaponry/README.md`).

- **8 weapon records** specced in `mods/beastforge-weaponry/records/weapons.json`:
  Bone Club, Bone Spear, Beak Bone Axe, Chitin Dagger, Tusk Hammer, Chitin Javelin,
  Shell Mace, Leviathan Greatsword — each with animal, scrap and scrap count, plus
  tier. At this point the JSON carried informal lowercase names and no stats; the
  records subtask (0.2) replaced them with Beastforge's real item names and full
  stats. Weapon quality scales with weapon smithing skill.
- **Benches** specced for `records/benches.json` (written in 0.2): reuse Beastforge's six
  `Beast Armour Crafting` benches when the soft dependency
  (`BBGoatsBeastforge.mod`, Workshop 3282759164) is installed; standalone
  `Beast Weapon Crafting` fallback benches when it is not.
- **Mod README** with load-order placement (Armor/weapons section, immediately after
  `BBGoatsBeastforge.mod`) and the step-by-step FCS build checklist.
- Meshes are vanilla placeholders; real art is still TODO.
