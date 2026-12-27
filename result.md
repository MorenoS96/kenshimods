# result: Beastforge Weaponry

## Done

| File | What it contains |
|---|---|
| `mods/beastforge-weaponry/records/weapons.json` | All 8 weapons with full FCS-ready stats: cut/blunt/bleed multipliers, armour penetration, animal/human/robot damage multipliers, weight, reach, strength requirement, durability, value, craft time, inventory footprint, Weapon Smith skill tier. Scrap counts are the seed's, unchanged. Each entry names the vanilla weapon it is balanced against. |
| `mods/beastforge-weaponry/records/benches.json` | Six benches, one per animal, in Beastforge's **Beast Armour Crafting** category, placeable indoors and outdoors, researched in the `beastforge` tab, with build material costs, build time, footprint and the weapon recipes each bench crafts. A `standalone_fallback` block defines the mod's own benches/scraps for installs without Beastforge. |
| `mods/beastforge-weaponry/beastforge-weaponry_settings.txt` | 13 `KEY=value` tunables with `#` comments and declared clamp ranges: per-animal enable flags, `DAMAGE_SCALE`, `DURABILITY_SCALE`, `SCRAP_COST_SCALE`, `MIN_SMITHING_SKILL`, `RESEARCH_REQUIRED`, `STANDALONE_MODE`, `LOG_FILE`. |
| `mods/beastforge-weaponry/README.md` | How the mod works, the weapons table, the tunables table, load-order placement (**[Armor/weapons] section, after `BBGoatsBeastforge.mod`**), the FCS build step, standalone mode. |
| `scripts/test-records.py` | New test: records parse, all 8 weapons carry the required stat fields, scrap costs match the seed, string IDs are unique, stats are in a realistic range, strength requirement follows Kenshi's `max(weight, 40 * blunt)` rule, every bench recipe points at a real weapon, settings keys are present and inside their clamp ranges. |
| `scripts/test-validate.sh` | New test for the settings-file rule from AGENTS.md. |
| `scripts/validate.sh` | One-line fix: the settings regex only accepted a bare `#`, so any real comment line failed the check. It now accepts `# comment text` and blank lines, and still rejects junk lines. |
| `README.md`, `AGENTS.md` | Point at the new mod and the record test. |

## Balance decisions

Early-game beast weapons sit just below their vanilla analogue (Bone Club vs
Iron Stick, Chitin Dagger vs Ninja Blade, Beak Bone Axe vs Fragment Axe);
mid-tier recipes need Weapon Smith 25-30; the Leviathan Greatsword is end-game
(Weapon Smith 45, 8 leviathan bone scraps, so several kills), in the same
"don't break the economy" spirit as Beastforge.

## Checks actually run

- `./scripts/validate.sh` → `OK`
- `./scripts/test-records.py` → `OK: 8 weapons, 6 benches, 13 settings`
- `./scripts/test-validate.sh` → `OK: settings rule enforced`
- Red/green: `test-records.py` fails against the original seed records and passes
  against the completed ones; `test-validate.sh` fails against HEAD's
  `validate.sh` and passes against the fixed one.

## Not done / for a human

- `beastforge-weaponry.mod` does not exist: this environment has no Kenshi and
  no FCS. The JSON records are written in FCS field names so they can be typed
  straight into the Forgotten Construction Set.
- The stats are not playtested in the game — no Kenshi here. Someone should try
  the mod on a clean save (string IDs and record changes can invalidate old
  saves) and tune `DAMAGE_SCALE`/`SCRAP_COST_SCALE` if the numbers feel off.
- Beastforge's scrap/bench string IDs are not public; the mod author must look
  them up in `BBGoatsBeastforge.mod` with the FCS to wire the recipes to the
  existing benches.
