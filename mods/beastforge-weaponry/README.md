# Beastforge Weaponry

Weapons made from animal scraps, built on top of [BBgoat's Beastforge](https://steamcommunity.com/workshop/filedetails/?id=3282759164)
(Steam Workshop id 3282759164). Beastforge gives you armour from the scraps of
beak things, bonedogs, garru, skimmers, swamp turtles and leviathans; this mod
adds the weapons those same scraps can make, crafted on the same benches,
researched in the same `beastforge` tab.

## Files

| File | What it is |
|---|---|
| `records/weapons.json` | The 8 weapon item records, full stats (this is the deliverable) |
| `records/benches.json` | The per-animal benches and the recipes added to them |
| `beastforge-weaponry_settings.txt` | User tunables, `KEY=value` (see below) |
| `AGENTS.md` | Mod brief — the idea and design constraints |

There is no `beastforge-weaponry.mod` yet: this environment has no Kenshi, no
FCS and no Lua runtime. A human opens the FCS, creates `beastforge-weaponry.mod`
with the core game files loaded, and types in the records from `records/*.json`
(items → weapons, buildings → benches). The JSON is written in FCS field names
so it maps 1:1 onto what you type in.

## How it works

1. Kill beak things, bonedogs, garru, skimmers, swamp turtles, leviathans →
   loot scraps (Beastforge's death drops, nothing new).
2. Research the six `Beast Weaponry` entries in the beastforge tab on a level 1
   research bench.
3. Build a bench from the **Beast Armour Crafting** building category (the same
   benches as the armour; the weapon recipes ride on them, and you scroll bench
   types with the arrows). Benches can be built indoors *and* outdoors, so a
   hunter crafts on the go.
4. Craft at the bench. Quality scales with the **Weapon Smith** skill, exactly
   as Beastforge armour scales with Armour Smith.

The weapons sit just below their vanilla analogue. A Bone Club is a cheaper,
lighter Iron Stick; a Leviathan Greatsword is an end-game Nodachi that needs
scraps from several leviathan kills. Nothing here is meant to break the economy.

## The weapons

Stats are FCS multipliers on the vanilla scale (Iron Club 0.10/0.70, Katana
1.00/0.00, Nodachi 1.20/0.00, Fragment Axe 0.30/1.80).

| Weapon | Scrap (count) | Skill | Cut | Blunt | Bleed | Weight | Reach | Durability | Value |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Bone Club | bone scraps (2) | 10 | 0.10 | 0.62 | 0.25x | 6 kg | 18 | 110 hp | 180 |
| Bone Spear | bone scraps (3) | 15 | 0.42 | 0.34 | 0.85x | 6 kg | 30 | 120 hp | 260 |
| Beak Bone Axe | thick bone scraps (3) | 20 | 0.30 | 1.25 | 0.85x | 13 kg | 19 | 150 hp | 420 |
| Tusk Hammer | tusk scraps (4) | 30 | 0.15 | 1.15 | 0.35x | 14 kg | 17 | 190 hp | 620 |
| Chitin Dagger | chitin scraps (2) | 12 | 0.72 | 0.05 | 1.05x | 2 kg | 14 | 90 hp | 240 |
| Chitin Javelin | chitin scraps (4) | 25 | 0.62 | 0.32 | 1.00x | 4 kg | 26 | 140 hp | 400 |
| Shell Mace | shell scraps (3) | 25 | 0.25 | 0.98 | 0.45x | 9 kg | 18 | 170 hp | 430 |
| Leviathan Greatsword | leviathan bone (8) | 45 | 1.28 | 0.12 | 1.25x | 13 kg | 24 | 280 hp | 1600 |

Skill = Weapon Smith level the recipe unlocks at. Strength required is the
Kenshi combat-speed threshold, `max(weight, 40 * blunt mult)`. Durability is the
item hit-point field; vanilla weapons don't visibly wear, so set it high if you
want beast weapons to be unbreakable.

## Tunables

`beastforge-weaponry_settings.txt` is read at game start (the automatic-gates
pattern: out-of-range numbers clamp to the nearest valid value, changes need a
restart).

| Key | Range | Meaning |
|---|---|---|
| `ENABLE_<ANIMAL>` | 0/1 | Turn a single animal's weapons on or off |
| `DAMAGE_SCALE` | 0.50–2.00 | Multiplier on every weapon's damage |
| `DURABILITY_SCALE` | 0.50–2.00 | Multiplier on item hit points |
| `SCRAP_COST_SCALE` | 0.50–3.00 | Multiplier on scrap counts (rounded, min 1) |
| `MIN_SMITHING_SKILL` | 0–80 | Global floor on recipe skill requirements |
| `RESEARCH_REQUIRED` | 0/1 | Require the beastforge research before benches work |
| `STANDALONE_MODE` | 0/1 | 1 = define our own scraps/benches when Beastforge is missing |
| `LOG_FILE` | filename | Where the init script logs; empty disables logging |

## Load order

Put `beastforge-weaponry.mod` in the **[Armor/weapons]** section of
`mods/mods.cfg`, **after** `BBGoatsBeastforge.mod`. Mods lower in the list
overwrite ones above them, so Beastforge must load first: our recipes reference
its scraps and benches. If you use BEEP's mod manager, add it right below
Beastforge in the same category and re-run conflict detection.

## Standalone mode

Beastforge's scrap and bench string IDs are not public, so if Beastforge is not
installed set `STANDALONE_MODE=1`. Then the mod ships its own scraps
(`bfw_scrap_<animal>`, dropped by the animals' corpses) and its own benches in a
`Beast Weapon Crafting` category — the `standalone_only` block in each bench
record. With Beastforge installed, keep it at 0 so we reuse its records instead
of duplicating them.

## Checks

```sh
./scripts/validate.sh        # repo structure check -> OK
./scripts/test-records.py    # records are complete, scrap costs match the seed,
                             # every bench recipe points at a real weapon
```
