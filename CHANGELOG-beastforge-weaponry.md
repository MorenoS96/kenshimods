# Changelog — Beastforge Weaponry

## 0.1 — record spec (2026-12-27)

Record-spec release only: no `beastforge-weaponry.mod` binary yet (a human builds it
in the FCS, see `mods/beastforge-weaponry/README.md`).

- **8 weapon records** specced in `mods/beastforge-weaponry/records/weapons.json`:
  Bone Club, Bone Spear, Beak Bone Axe, Chitin Dagger, Tusk Hammer, Chitin Javelin,
  Shell Mace, Leviathan Greatsword — each with animal, scrap and scrap count, plus
  tier. Beastforge's real item names (Bonedog / Beakthing / Garru / Skimmer / Swamp
  Turtle / Leviathan Scraps) are in the README table; the JSON still carries informal
  lowercase names and no stats, both to be fixed by the records subtask. Weapon
  quality scales with weapon smithing skill.
- **Benches** specced for the not-yet-written `records/benches.json`: reuse Beastforge's six
  `Beast Armour Crafting` benches when the soft dependency
  (`BBGoatsBeastforge.mod`, Workshop 3282759164) is installed; standalone
  `Beast Weapon Crafting` fallback benches when it is not.
- **Mod README** with load-order placement (Armor/weapons section, immediately after
  `BBGoatsBeastforge.mod`) and the step-by-step FCS build checklist.
- Meshes are vanilla placeholders; real art and the per-weapon stats (string IDs,
  damage multipliers, reach, weight, value, craft cost, research) are still TODO.
