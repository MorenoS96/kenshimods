# Plan — finish the Beastforge Weaponry records, and make validate.sh actually guard them

## What and why (one paragraph)

The repo has one mod (`mods/beastforge-weaponry/`), three commits of research and
scaffolding, no roadmap, and **no tests at all**: `scripts/validate.sh` is the repo's
only test command (AGENTS.md "Validate"), and it is both wrong in places and blind to
the repo's primary deliverable. AGENTS.md rule 2 says the agent deliverable is the
`records/*.json` spec — yet `mods/beastforge-weaponry/records/weapons.json` is a stub
(8 weapons, only name/animal/scrap/count/tier, with scrap names that do not match the
real Beastforge items) and `records/benches.json` (brief deliverable 2) and the mod
README with load-order placement (deliverable 5) do not exist. So the logical next
step is: **pin validate.sh with fixtures-first tests, fix the false positives it
produces, teach it to validate record JSON, then fill in the real record spec and the
mod README so a human can build the `.mod` in FCS from the repo alone.**

## Evidence gathered (verified by running things, not by reading only)

- `./scripts/validate.sh` on the current tree → `OK`, exit 0.
- Fixture re-run at this step (temp repo, the repo's own `scripts/validate.sh`):
  `if a then print(1) elseif b then print(2) end` → `FAIL ... block keywords unbalanced
  (opens=2 ends=1)` and `damage_scale = 1.5` → `FAIL ... not KEY=value`, both with exit 1,
  while `{ "weapons": [ }` in `records/bad.json` produced no FAIL at all.
  - `records/bad.json` containing `{ "weapons": [ }` → **no failure at all**: record JSON
    is never parsed.
  - Settings files are only globbed at the mod root (`"$dir"*settings*.txt`); nested ones
    are skipped.
  - AGENTS.md says validate.sh requires "a `.mod` or `scripts/init/*.lua`", but the script
    also accepts `records/*.json`. Docs and script disagree; the seed mod passes only
    because of its records.
- Tooling verified present: `python3`, `jq`, `git`. No `lua`/`luajit`, so Lua can only be
  checked structurally. FCS is a Windows GUI app under Proton — the `.mod` binary remains
  a human step (AGENTS.md rule 2).
- Real names from the Workshop mod
  (`workshop/content/233860/3282759164/BBGoatsBeastforge.mod`, `strings` dump):
  scraps `Bonedog Scraps`, `Beakthing Scraps`, `Garru Scraps`, `Skimmer Scraps`,
  `Swamp Turtle Scraps`, `Leviathan Scraps`; benches `Bonedog / Beakthing / Garru /
  Skimmer / Turtle / Leviathan Armour Crafting Bench`; building category
  `Beast Armour Crafting`; research is a `beastforge` tab on a level-1 research bench;
  benches are scrollable variants, placeable indoors and outdoors. Beastforge ships no
  weapons, so the mod premise (weapons from the same scraps) holds.
- FCS weapon records have **no durability field** (docs/fcs-guide.md + the weapons FCS
  wiki): craft cost, cut/blunt/pierce/bleed multipliers, armour penetration, animal/human
  multipliers, length (= reach), weight, value, footprint, `ATTACH_WEAPON` slot, mesh files.
  "Quality" scaling is the vanilla weapon-smithing mechanic, so no Lua is needed.
- Vanilla anchors for balancing (kenshi.wiki weapons/damage): Iron Stick 0.12/0.70, 14 kg;
  Flesh Cleaver 0.69/0.60, 12 kg; Katana 1.15/0, 2 kg, reach 21, value 21,000;
  Fragment Axe 0.35/1.80, 36 kg, reach 32; Plank 0.92/1.20, 24 kg.
- The Obsidian vault was searched for "kenshi"/"beastforge": only
  `PersonalNotes/kenshi-keyboard-mouse-fix.md`, nothing about this project. No vault
  requirements to honour.

## Design decisions

1. **Test harness is bash + python3 stdlib**, fixtures generated in a temp dir, asserting
   exit codes and the exact `FAIL`/`OK` lines. No new dependency, no CI, matches how the
   repo already tests (AGENTS.md only names `./scripts/validate.sh`).
2. **Tests are written first and are expected to fail before the fix** (red → green):
   subtask 1 lands the failing expectations, subtask 2 makes them pass. This keeps the
   behaviour change pinned rather than hand-waved.
3. **Lua block rule**: openers = `function`, `if`, `for`, `while`, bare `do`; a `for`/`while`
   with its `do` counts once. `elseif` is not an opener; `repeat...until` needs no `end`.
   Known limit (strings and comments still miscount) is documented with a `shortcut:`
   comment instead of writing a real tokenizer — KISS, and the mod ships no Lua yet.
4. **Record validation is generic + shallow**: every `records/*.json` must parse, must
   contain at least one non-empty array of record objects, and every record object must
   have non-empty `name` and `string_id`. Only the `weapons` array additionally requires
   the numeric craft/damage fields. Deep schema validation (mesh existence, enum
   checking) is out of scope.
5. **Every record carries a `string_id`** (`bfw_*` prefix), because FCS string IDs must be
   unique and changing them breaks saves (docs/fcs-guide.md). The record spec is the
   input a human types into FCS, so it must be complete: name, string id, class, damage
   multipliers, reach, weight, value, craft cost, bench, smithing skill.
6. **No `<modname>_settings.txt` in this job.** A records-only FCS mod cannot read a text
   file at runtime; honouring "damage scaling / scrap cost" tunables needs a KenshiLua
   companion script (deliverable 4 says Lua only if behaviour beyond records is needed).
   Shipping a settings file with no reader would be dead config that the validator
   happily blesses. Tunables live in the records instead.
7. **Standalone fallback is explicit in the data, not assumed**: `benches.json` lists both
   "reuse Beastforge's bench" and "mod-defined bench" variants so the human picks per
   install. Meshes: records reference vanilla meshes as placeholders and say so, since
   `.gitignore` excludes binaries and no art exists in the repo.

## Subtasks

| # | Title | Files touched | Depends on |
|---|---|---|---|
| 1 | Fixture tests for `scripts/validate.sh` | `scripts/test-validate.sh`, `README.md`, `AGENTS.md` | — |
| 2 | Fix and extend `scripts/validate.sh` | `scripts/validate.sh` | 1 |
| 3 | Real record spec: `weapons.json` + `benches.json` | `mods/beastforge-weaponry/records/*.json` | 2 |
| 4 | Mod README + changelog (load order, FCS build checklist) | `mods/beastforge-weaponry/README.md`, `CHANGELOG-beastforge-weaponry.md` | — |

Ordering rationale: 2 must follow 1 (the tests define the fixed behaviour, and they are
written to fail against the current script). 3 follows 2 because its records must satisfy
the new record checks. 4 is a docs-only seam and can run in parallel with 1 and 2.

## Open questions

None — every ambiguity found was resolved from the repo, the toolchain paths in AGENTS.md
or the Workshop mod itself (see below). No `answers.md` was staged by the pipeline, so
this step re-verified the evidence and auto-resolved every question instead of waiting
for human answers (see *Resolved (auto)*)

## Resolved (auto)

- **Resolved (auto): which step is "the logical next one"?** — finish the only mod's
  missing deliverables plus the validator that guards them (AGENTS.md lists deliverables
  2, 3, 5 as not existing; 1 is a stub; there is no ROADMAP/TODO and only 3 commits).
- **Resolved (auto): what test tooling is allowed?** — bash fixtures + python3 stdlib,
  because there is no CI, no Lua interpreter, and validate.sh is the repo's only test
  command.
- **Resolved (auto): what does "durability" mean in the brief?** — there is no FCS
  durability field for weapons; map it to value, craft cost and the vanilla
  weapon-smithing quality mechanic instead of inventing a field.
- **Resolved (auto): which scrap names are correct?** — the exact strings dumped from
  `BBGoatsBeastforge.mod` (e.g. `Bonedog Scraps`), so FCS references resolve.
- **Resolved (auto): ship a settings txt or not?** — no; it would be unreadable dead
  config without a KenshiLua companion. Tunables go in the records; the Lua companion is
  the next job.
- **Resolved (auto): which benches do the weapons use?** — Beastforge's existing
  `... Armour Crafting Bench` records, plus mod-defined standalone variants in
  `benches.json`, documented in the README.
- **Resolved (auto): what mesh/icon do new weapons use?** — reuse vanilla weapon meshes
  as placeholders and flag them as a TODO for a human artist; no asset files are added
  (`.gitignore` excludes big binaries).
- **Resolved (auto): load-order wording** — `~/Downloads/kenshi_sorted_load_order.txt`
  has an `[Armor & Weapons]` section but does not contain Beastforge (not installed), so
  the README says "in the [Armor & Weapons] section, immediately after
  `BBGoatsBeastforge.mod`" per docs/mod-basics.md section order.

## Assumptions

- "Records + validator" is the smallest next step; the mod's `.mod` binary stays a human
  FCS step (AGENTS.md rule 2) and must be stated in `result.md`.
- The record schema below is the contract for both subtasks 2 and 3, so they stay
  self-contained.
- Stats are balanced against vanilla anchors (Iron Stick → Flesh Cleaver tier for early
  game, Fragment Axe/Plank tier for the leviathan end-game weapon), not invented numbers.
- `scripts/validate.sh` is allowed to use `python3` (present on this machine) while
  staying dependency-free.

## Record schema (shared contract for subtasks 2 and 3)

`mods/beastforge-weaponry/records/weapons.json` (illustrative shape, not the file):
```text
{
  "mod": "beastforge-weaponry",
  "soft_dependency": "BBGoatsBeastforge.mod (Steam Workshop 3282759164)",
  "weapons": [
    {
      "name": "Bone Club",
      "string_id": "bfw_bone_club",
      "animal": "bone dog",
      "scrap": "Bonedog Scraps",
      "scrap_count": 2,
      "bench": "Bonedog Armour Crafting Bench",
      "skill": "weapon smithing",
      "tier": "early",
      "class": "club",
      "cut_mult": 0.20,
      "blunt_mult": 0.55,
      "reach": 18,
      "weight_kg": 8,
      "value": 2600
    }
  ]
}
```
Required per weapon: `name`, `string_id`, `animal`, `scrap`, `scrap_count` (integer ≥ 1),
`bench`, `skill`, `class`, `cut_mult`, `blunt_mult`, `reach`, `weight_kg`, `value`.
Optional: `tier`, `pierce_mult`, `bleed_mult`, `armor_pen`, `mesh`, `notes`.

`mods/beastforge-weaponry/records/benches.json`: top-level object with `mod`,
`soft_dependency`, `building_category`, and a `benches` array. Required per bench:
`name`, `string_id`, `category`, `cost` (array of `{"item": ..., "count": ...}`),
`research`. Optional: `standalone_only` (bool), `requires_mod`, `notes`.

## Verification

- `./scripts/validate.sh` → `OK`, exit 0.
- `./scripts/test-validate.sh` → all fixture cases pass, exit 0 (and it must have failed
  against the pre-fix validator for the elseif / spaces-around-`=` / bad-JSON cases).
- `jq` spot-checks on the two record files (valid JSON, 8 weapons, 6+ benches).

## plan.json

```json
{
  "task": "beastforge-weaponry-records-and-validator",
  "repo": "MorenoS96/kenshimods",
  "summary": "The repo's only test command, scripts/validate.sh, has no tests and two confirmed false positives (valid Lua with elseif is rejected; KEY = value settings lines are rejected), and it never parses the records/*.json files that AGENTS.md rule 2 names as the agent deliverable. Meanwhile the only mod in the repo has a stub records/weapons.json whose scrap names do not match the real Beastforge Workshop items, and is missing records/benches.json and its README with load-order placement. This job adds fixture-driven tests for validate.sh, fixes and extends it to validate record JSON, fills in the real weapon and bench record spec using the actual Beastforge names and vanilla-anchored stats, and documents the mod's load-order placement and FCS build checklist. The binary .mod stays a human FCS step.",
  "open_questions": [],
  "subtasks": [
    {
      "id": 1,
      "title": "Add fixture tests for scripts/validate.sh",
      "prompt": "Add a dependency-free test harness for scripts/validate.sh in a new file scripts/test-validate.sh (bash, may use python3 which is installed). It must build temp fixture mod directories under a temp dir, copy or point validate.sh at them (run validate.sh with cwd set to a temp repo containing mods/), and assert the exact FAIL/OK lines and exit codes for each case: (1) a mod dir with no .mod, no scripts/init/*.lua and no records/*.json -> FAIL naming the mod; (2) a mod with only a valid records/x.json -> OK exit 0; (3) a mod whose records/x.json is invalid JSON such as { \"weapons\": [ } -> currently passes, write the test expecting FAIL (this test is expected to fail until subtask 2 lands); (4) a records/weapons.json whose weapon object is missing required keys (bench, class, cut_mult, blunt_mult, reach, weight_kg, value, skill, string_id) -> FAIL (again expected red until subtask 2); (5) a settings file with a junk line like 'hello world' -> FAIL; (6) a settings file containing 'damage_scale = 1.5' (spaces around =) -> currently FAILs, write the test expecting OK; (7) a non-empty Lua file containing 'if a then print(1) elseif b then print(2) end' -> currently FAILs, write the test expecting OK; (8) a Lua file with a genuinely unbalanced block, e.g. 'function f() end\\nif a then' -> FAIL; (9) an empty .lua file -> skipped, no FAIL; (10) a settings file nested in a subdirectory of the mod dir -> currently skipped, write the test expecting it to be checked (FAIL on a junk line). Print one line per case ('PASS <case>' or 'FAIL <case>'), exit 0 only if all cases pass, and clean up the temp dir. Do NOT modify scripts/validate.sh, any mods/ content, or docs/. Also add a short 'Validate & test' section to README.md documenting both ./scripts/validate.sh and ./scripts/test-validate.sh, and update AGENTS.md's Validate section to mention the test script and correct the wording that a mod needs 'a .mod or scripts/init/*.lua' (records/*.json also counts). Run ./scripts/test-validate.sh to confirm the tests that describe current behaviour pass and the three intended-red tests fail; report which ones fail in result.md."
    },
    {
      "id": 2,
      "after": 1,
      "title": "Fix and extend scripts/validate.sh so the new tests pass",
      "prompt": "Edit only scripts/validate.sh so that ./scripts/test-validate.sh (added by the previous subtask, already in the repo) goes fully green, and ./scripts/validate.sh still prints OK for the existing mods/beastforge-weaponry mod. Three changes: (a) Lua block balance: count openers as function|if|for|while|do but count a for/while plus its do as ONE opener, and count 'end' as the closer; 'elseif' must not count as an opener and 'repeat' needs no end. Add one shortcut: comment noting strings and comments can still miscount, upgrade path = a real Lua tokenizer. (b) Settings lines: accept optional whitespace around '=', i.e. KEY = value is valid alongside KEY=value; keep '#' comments and blank lines valid; check every *settings*.txt anywhere under the mod directory (use find, not a root-only glob). (c) Validate every records/*.json under a mod dir with python3: it must parse; it must contain at least one non-empty array of record objects; every record object in any array must have non-empty string 'name' and 'string_id'; for an array keyed 'weapons' additionally require non-empty 'scrap', integer 'scrap_count' >= 1, non-empty 'bench' and 'skill', numeric 'cut_mult', 'blunt_mult', 'reach', 'weight_kg', 'value'. Emit a clear FAIL line naming the file and the offending record/field, set fail=1, and keep the script dependency-free and single-file. Do not add a test runner, do not add settings semantics beyond the regex, do not touch mods/ content or docs. Verify by running ./scripts/test-validate.sh and ./scripts/validate.sh and showing both outputs in result.md."
    },
    {
      "id": 3,
      "after": 2,
      "title": "Write the real record spec: records/weapons.json and records/benches.json",
      "prompt": "Rewrite mods/beastforge-weaponry/records/weapons.json and add mods/beastforge-weaponry/records/benches.json. Only touch those two files; do not create any .mod, .mesh, .dds or other asset files, and do not touch scripts/, docs/ or tests. Each weapon record must have: name, string_id (unique, prefix 'bfw_'), animal, scrap, scrap_count (integer >= 1), bench, skill ('weapon smithing'), tier, class, cut_mult, blunt_mult, reach, weight_kg, value, plus optional pierce_mult, bleed_mult, armor_pen, mesh and notes. Use the EXACT Beastforge scrap item names so FCS references resolve: 'Bonedog Scraps', 'Beakthing Scraps', 'Garru Scraps', 'Skimmer Scraps', 'Swamp Turtle Scraps', 'Leviathan Scraps' (verified from strings on /home/morenoschuenemann/.local/share/Steam/steamapps/workshop/content/233860/3282759164/BBGoatsBeastforge.mod). Keep the 8 weapons from the mod brief (Bone Club, Bone Spear, Beak Bone Axe, Tusk Hammer, Chitin Dagger, Chitin Javelin, Shell Mace, Leviathan Greatsword) and balance against vanilla anchors: early-game weapons near Iron Stick (cut 0.12, blunt 0.70, 14 kg) to Flesh Cleaver (cut 0.69, blunt 0.60, 12 kg); mid-tier near Mercenary Club (0.23/1.00, 20 kg); the Leviathan Greatsword end-game near Fragment Axe (0.35/1.80, 36 kg, reach 32) and heavier. Spears and javelins get a pierce_mult; 'reach' equals the FCS length field. Each bench record in benches.json must have name, string_id, category, cost (array of {item, count}) and research, with optional standalone_only, requires_mod and notes. List the six real Beastforge benches ('Bonedog Armour Crafting Bench', 'Beakthing Armour Crafting Bench', 'Garru Armour Crafting Bench', 'Skimmer Armour Crafting Bench', 'Turtle Armour Crafting Bench', 'Leviathan Armour Crafting Bench', category 'Beast Armour Crafting', research tab 'beastforge'), plus one standalone fallback entry per animal under a new 'Beast Weapon Crafting' category for installs without Beastforge; note in the JSON a 'standalone_fallback' explanation. Add a 'mesh' field pointing at a vanilla weapon mesh as a placeholder and a note saying a human artist must supply real meshes. Verify with ./scripts/validate.sh (must print OK) and jq (valid JSON, 8 weapons, >= 6 benches) and show both outputs in result.md."
    },
    {
      "id": 4,
      "title": "Mod README and changelog: load order and FCS build checklist",
      "prompt": "Create mods/beastforge-weaponry/README.md and CHANGELOG-beastforge-weaponry.md at the repo root (docs/mod-workflow.md names CHANGELOG-<modname>.md as the repo convention). Touch only those two files; do not modify README.md at the root, docs/, scripts/, mods/beastforge-weaponry/AGENTS.md or the records. The README must cover: what the mod adds (the 8 beast-scrap weapons and their benches), the soft dependency on BBGoatsBeastforge.mod (Steam Workshop 3282759164) and how the standalone fallback benches in records/benches.json are used when Beastforge is absent, load-order placement per docs/mod-basics.md (the Armor/weapons section, item #7, immediately AFTER BBGoatsBeastforge.mod, because mods lower in the list win), the install-for-testing step (copy mods/beastforge-weaponry/ into ~/.local/share/Steam/steamapps/common/Kenshi/mods/ and enable in BEEP; never touch data/ or save/ per AGENTS.md rule 1), and a step-by-step FCS build checklist a human must run: create the mod file in FCS keeping gamedata.base/Newwworld.mod/Dialogue.mod/rebirth.mod ticked, create the item records from records/weapons.json with unique string IDs, create/point to the benches from records/benches.json, add craft links, add the research entries in the beastforge tab, save, then test on a clean save (string IDs and record edits invalidate existing saves). State clearly that the binary .mod is produced by a human in FCS (AGENTS.md rule 2) and that meshes are placeholders. The changelog records the version 0.1 record spec. Keep both short and consistent with docs/mod-workflow.md."
    }
  ]
}
```
