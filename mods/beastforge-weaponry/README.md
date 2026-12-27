# Beastforge Weaponry

Weapons made from the same animal scraps that BBgoat's Beastforge uses for armour.
Beastforge ships armour only; this mod adds the weapon half, on the same benches,
with the same "decent, not economy-breaking" balance.

**Status:** record spec only. The binary `beastforge-weaponry.mod` is produced by a
human in the FCS (AGENTS.md rule 2), and no meshes ship here — weapons reuse vanilla
weapon meshes as placeholders until an artist supplies real art.

## What it adds

| Weapon | Animal | Scrap (Beastforge item name) | Bench | Tier |
|---|---|---|---|---|
| Bone Club | bone dog | Bonedog Scraps ×2 | Bonedog Armour Crafting Bench | early |
| Bone Spear | bone dog | Bonedog Scraps ×3 | Bonedog Armour Crafting Bench | early |
| Beak Bone Axe | beak thing | Beakthing Scraps ×3 | Beakthing Armour Crafting Bench | early |
| Chitin Dagger | skimmer | Skimmer Scraps ×2 | Skimmer Armour Crafting Bench | early |
| Tusk Hammer | garru | Garru Scraps ×4 | Garru Armour Crafting Bench | mid |
| Chitin Javelin | skimmer | Skimmer Scraps ×4 | Skimmer Armour Crafting Bench | mid |
| Shell Mace | swamp turtle | Swamp Turtle Scraps ×3 | Turtle Armour Crafting Bench | mid |
| Leviathan Greatsword | leviathan | Leviathan Scraps ×8 | Leviathan Armour Crafting Bench | endgame |

Crafting quality scales with **weapon smithing** skill (vanilla mechanic — no Lua
needed). The scrap names in the table are the real item names read from
`BBGoatsBeastforge.mod`; the bench names come from the same file. The full records — real scrap
names, bench, skill, scrap count, cut/blunt multipliers, reach, weight, value and
`bfw_*` string IDs — live in `records/weapons.json`; the benches themselves are in
`records/benches.json`.

## Tunables

`beastforge-weaponry_settings.txt` holds the user-facing `KEY=value` tunables. A
human edits it; a KenshiLua init script reads it once at game start (that script is
still TODO — see the plan link below). Defaults match the record stats, and any
number outside its range clamps to the nearest valid value.

| Key | Range | Meaning |
|---|---|---|
| `ENABLE_BONE_DOG` … `ENABLE_LEVIATHAN` | 0/1 | Turn one animal's weapons on or off |
| `DAMAGE_SCALE` | 0.50–2.00 | Multiplier on every weapon's damage |
| `DURABILITY_SCALE` | 0.50–2.00 | Multiplier on item hit points |
| `SCRAP_COST_SCALE` | 0.50–3.00 | Multiplier on each recipe's scrap count (rounded, min 1) |
| `MIN_SMITHING_SKILL` | 0–80 | Global floor on recipe skill requirements |
| `RESEARCH_REQUIRED` | 0/1 | Require the beastforge research before benches work |
| `STANDALONE_MODE` | 0/1 | 1 = define our own scraps/benches when Beastforge is missing |
| `LOG_FILE` | filename | Where the init script logs; empty disables logging |

## Dependency (soft)

- **With Beastforge** (`BBGoatsBeastforge.mod`, Steam Workshop id **3282759164**,
  at `~/.local/share/Steam/steamapps/workshop/content/233860/3282759164/`): the
  weapons craft on Beastforge's existing benches using its existing scrap items.
  Nothing is duplicated.
- **Without Beastforge**: `records/benches.json` is specced to carry a standalone
  fallback bench per animal in a new `Beast Weapon Crafting` category, so the mod can
  be built and work on its own. Pick one variant per install — the fallback entries
  are marked `standalone_only` so you do not build both sets of benches.

> Both record files are complete: `records/weapons.json` (8 weapon records with
> stats) and `records/benches.json` (6 Beastforge bench references + 6
> `standalone_only` fallback benches). What is still TODO: real meshes (vanilla
> placeholder meshes), the `.mod` binary (human step in the FCS) and any Lua
> companion scripts. See
> [docs/plans/beastforge-weaponry-records-and-validator.md](../docs/plans/beastforge-weaponry-records-and-validator.md).

## Load order

Per [docs/mod-basics.md](../docs/mod-basics.md), mods lower in the list overwrite
the ones above them, so this mod must sit **immediately after `BBGoatsBeastforge.mod`**
in the **Armor / weapons** section (item #7 of the section order), and before any
inventory-edit mods. Sort with BEEP and run its conflict detection.

## Install for testing

1. Copy `mods/beastforge-weaponry/` into
   `~/.local/share/Steam/steamapps/common/Kenshi/mods/`
   (structure stays `beastforge-weaponry/beastforge-weaponry.mod` + files).
2. Enable it in BEEP (`beepModManager/kenshi-mod-manager`) at the position above.
3. Never edit the game's `data/` or `save/` folders (AGENTS.md rule 1).

## FCS build checklist (human step)

1. Open the FCS (`forgotten construction set.exe`, runs under Proton). Keep
   `gamedata.base`, `Newwworld.mod`, `Dialogue.mod`, `rebirth.mod` ticked, then
   **Create new mod file** → `beastforge-weaponry`. Use the stable FCS, not the
   experimental build.
2. **Items** → create the 8 weapons from `records/weapons.json`: name, class,
   cut/blunt (and pierce for spears/javelins) multipliers, length (= reach),
   weight, value. Give each a unique **String ID** (`bfw_*`) — do not reuse vanilla
   IDs, and do not change an ID later: it invalidates existing saves.
3. **Buildings** → create or point to the benches from `records/benches.json`
   (reuse Beastforge's `Beast Armour Crafting` benches when Beastforge is installed;
   otherwise create the `Beast Weapon Crafting` fallbacks).
4. Add the **craft links**: on each bench, add a reference to the weapon item with
   the scrap item and count as the extra values.
5. Add the **research entries** in the `beastforge` research tab of a level-1
   research bench.
6. **Save** — writes to the active `.mod`.
7. **Test on a clean save.** String IDs and record edits invalidate existing saves;
   always verify on a fresh start (docs/mod-workflow.md step 4).

## Checks

```sh
./scripts/validate.sh        # repo structure check -> OK
./scripts/test-validate.sh   # fixture tests for the validator
./scripts/test-records.py    # records complete, scrap counts match the seed,
                             # every bench recipe points at a real weapon
```

Changelog: [CHANGELOG-beastforge-weaponry.md](../CHANGELOG-beastforge-weaponry.md)
(at the repo root, per the docs/mod-workflow.md layout convention).
