# assumptions

- No Kenshi, no FCS, no Lua runtime here (AGENTS.md rule 2), so the deliverable
  is the JSON record spec; a human types it into the FCS to produce the `.mod`.
- Kenshi weapon "damage" is a multiplier, not a flat number, so stats are given
  as FCS cut/blunt/bleed multipliers on the vanilla scale (Iron Club 0.10/0.70,
  Katana 1.00/0.00, Nodachi 1.20/0.00, Fragment Axe 0.30/1.80), taken from the
  Kenshi wiki Weapons/Damage table and the Kenshi Map weapon database.
- Vanilla weapon records have no wear stat. `durability_hp` is the item hit-point
  field; the README tells the FCS author to set it high if they want no wear.
- "Required smithing skill tier" = the Kenshi **Weapon Smith** skill level
  (0-100) at which a recipe unlocks, mirroring Beastforge's Armour Smith scaling.
- With Beastforge installed the mod adds recipes to its existing benches rather
  than building new ones; the `standalone_only` block is used only when Beastforge
  is absent (`STANDALONE_MODE=1`). Beastforge's string IDs are not public, so
  standalone scraps are `bfw_scrap_<animal>`.
- Scrap costs from the seed file are unchanged; the test asserts that.
- No `scripts/init/*.lua` is written: there is no Lua runtime to test against and
  the job asked for records + settings. The settings file is the hook a future
  KenshiLua init script reads.
- `scripts/validate.sh` rejected `# comment with text` lines (its regex matched
  only a bare `#`), which contradicts AGENTS.md and this job's requirement for
  explanatory comments. Fixed the regex instead of deleting the comments.
