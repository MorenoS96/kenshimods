# Plan — pin `scripts/test-records.py` with fixtures, and close the animal↔bench rule it is missing

## 1. What and why (one paragraph)

`scripts/test-records.py` is the check that the Beastforge Weaponry record specs are complete and
self-consistent, and it is run by `scripts/test.sh` on every push and pull request — but almost
none of its rules are pinned by any test. Of the 46 assertions in the whole suite, only three
(cases 42, 43a/43b) touch `test-records.py`, and they cover only its mesh-path resolution.
Everything else it enforces — settings-key coverage, settings ranges, `ENABLE_*` flags, duplicate
`string_id`, bench existence, zero-cost build entries, quote-stripped values — is unpinned, and
`docs/plans/settings-grammar-consistency.md` already names exactly that as its one remaining open
question ("`test-records.py`'s quote stripping is not pinned by a fixture of its own"). Writing
fixtures for those rules also reveals a real gap by measurement: a weapon may point at another
animal's bench and the check says `OK`. So this job (a) adds fixture cases 46–53 to
`scripts/test-validate.sh` that run `test-records.py` through the existing `run_records` helper,
(b) adds the missing rule to `test-records.py` — a weapon's scrap item and its bench must both
belong to the weapon's animal, and each animal's standalone fallback bench must exist — and
(c) records the change in the changelog, READMEs, AGENTS.md, a plan note, assumptions.md and
result.md, as every previous job did.

Why this is the logical next step, in the repo's own terms: there is no ROADMAP.md or TODO file,
and every `Still TODO` in `CHANGELOG-beastforge-weaponry.md` (lines 64, 129, 190, 278, 303, 324,
351, 376, 404, 423) is the `beastforge-weaponry.mod` binary in the FCS or real meshes — both
declared "Still TODO, **by a human**", which AGENTS.md rule 2 assigns to a person, not to an agent.
The last three agent-doable items are closed (0.10 Lua literals, 0.11 Workshop mesh resolution,
0.12 the brief gate). That leaves "behaviour with no tests" — rule 2 of the job prompt — and the
one unpinned surface in the repo is `test-records.py`.

## 2. Evidence (measured on this machine, not read)

Baseline, from the branch `machinist/t_858852f55090c3ab` at `2c3afb3`:

```
$ ./scripts/test.sh                                  -> 4 checks, 4 green        exit 0
$ ./scripts/test-validate.sh                         -> 46 passed, 0 failed      exit 0
$ KENSHIMOD_NO_SELFTEST=1 ./scripts/test-validate.sh -> 41 passed, 0 failed      exit 0
$ python3 scripts/test-records.py                    -> OK: 8 weapons, 12 benches, 13 settings
```

Each rule we want to pin, reproduced in a throwaway copy of the repo with
`KENSHI_GAME_DIR=/nonexistent KENSHI_WORKSHOP_DIR=/nonexistent` (so the fixtures do not need Kenshi
installed — precedent: case 43b):

| Mutation | Actual output today | Rule exists? |
|---|---|---|
| settings value quoted: `DAMAGE_SCALE = "1.50"` | `OK: 8 weapons, 12 benches, 13 settings`, exit 0 | yes, unpinned |
| `MIN_SMITHING_SKILL=120` | `FAIL  MIN_SMITHING_SKILL=120 outside 0-80`, exit 1 | yes, unpinned |
| `bfw_bone_club` renamed to `bfw_bone_spear` | `FAIL  missing or duplicate string_id bfw_bone_spear`, exit 1 | yes, unpinned |
| a bench `cost` entry `count` set to 0 | `FAIL  bench Bonedog Armour Crafting Bench: build cost has an empty or zero entry`, exit 1 | yes, unpinned |
| `LOG_FILE=` line deleted | `FAIL  mods/.../beastforge-weaponry.lua reads LOG_FILE, which the settings file does not define`, exit 1 | yes, unpinned |
| weapon bench renamed to a bench that does not exist | `FAIL  some weapon points at a bench that is not in records/benches.json`, exit 1 | yes, unpinned |
| `Bone Club` → `"bench": "Beakthing Armour Crafting Bench"` | **`OK: 8 weapons, 12 benches, 13 settings`, exit 0** | **rule missing** |

The shipped records already satisfy the proposed rule: every weapon's `scrap` is
`<Animal> Scraps` and its `bench` is that animal's `<Token> Armour Crafting Bench` (note the
`swamp turtle` → `Turtle Armour Crafting Bench` naming, taken from the real Beastforge bench names
in `mods/beastforge-weaponry/README.md:15-22`), and benches.json holds exactly one
`<Token> Armour Crafting Bench` and one `<Token> Weapon Crafting Bench` per animal.

## 3. Design decisions

- **New fixtures go in `scripts/test-validate.sh`, not a fifth script.** Case 36 pins that every
  check script in `scripts/` is run by `test.sh`; a new script would force a `test.sh` change plus
  another fixture. Precedent: 0.8, 0.9, 0.11, 0.12 all added cases to the same file.
- **Fixtures first, rule second** (red → green), matching every plan note in `docs/plans/`. Only
  case 53a is genuinely red before the code change; 46–52 pin behaviour that is already correct,
  exactly as the 0.8 job did. The changelog must show 53a's red output.
- **One table, not a new abstraction.** `test-records.py` is already a set of hardcoded tables for
  this mod (`SEED_SCRAPS`, `ANIMALS`, `SETTINGS_RANGE`). The rule extends that style: replace the
  `ANIMALS` set with `ANIMAL_RECORDS = {animal: (scrap item, armour bench, fallback bench)}` and
  check all three per weapon/animal. Four lines of logic.
- **Do not make `test-records.py` generic.** Its rules are data tables for one mod (the 8/12
  counts, the seed scrap table, the Beastforge bench names). Generalising it is a rewrite and is
  not what "the smallest item that moves the project forward" means. Rejected alternative noted in
  the plan note.
- **Do not add settings ranges to `validate.sh`.** The gate checks grammar; `test-records.py`
  checks semantics against the shipped file. An empty value is legal (`LOG_FILE=""` disables
  logging, pinned by a lupa case), so putting ranges in the gate would break that.
- **Machines without Kenshi must still pass.** Every new `run_records` case passes
  `KENSHI_GAME_DIR=/nonexistent KENSHI_WORKSHOP_DIR=/nonexistent`, so CI (no Kenshi) and this
  machine agree. `RUNNER` must be set to `run_records` before the new cases and reset to
  `run_validate` afterwards, as cases 42/44 already do.
- **`tier` vocabulary is left unchecked** on purpose (smaller diff); recorded as a follow-up.

## 4. Subtasks

**Subtask 1 — fixtures + the new rule** (files: `scripts/test-validate.sh`, `scripts/test-records.py`).
Add cases 46–53, then implement the rule; verify red-then-green and measure the new counts.
50a/50b and 53a/53b are `check_two` pairs. Expected: 53 case numbers, 54 assertions — but the
implementing job must *measure* the numbers, not assume them.

**Subtask 2 — record the change** (files: `CHANGELOG-beastforge-weaponry.md`, `README.md`,
`AGENTS.md`, `mods/beastforge-weaponry/README.md`, `docs/mod-workflow.md`, new
`docs/plans/test-records-fixtures.md`, `assumptions.md`, `result.md`). Runs **after 1** because it
must quote 1's measured counts and its red/green output. It also fixes the stale layout block in
`docs/mod-workflow.md` (and the layout block in root `AGENTS.md`, which is already correct — 1.
`AGENTS.md` layout does list `records/*.json`; `docs/mod-workflow.md` does not) so the docs name
`records/*.json` and the per-mod `AGENTS.md` brief.

Neither subtask may touch the game install, `mods/**/records/*.json`, the settings file, any `.lua`,
`.github/**`, `scripts/validate.sh`, `scripts/test.sh` or `scripts/test-lua-settings.py`.

## 5. Resolved (auto) — no open questions block implementation

- Resolved (auto): is there a roadmap item to continue? No ROADMAP.md/TODO exists; every remaining
  changelog TODO is human-only (the FCS `.mod` binary, real meshes) per AGENTS.md rule 2, so the
  job follows the prompt's rule 2 — pin untested behaviour.
- Resolved (auto): the new rule is *missing*, not merely untested — proven by the mutation table
  above (`OK`, exit 0) with the validator/records as shipped.
- Resolved (auto): new fixtures live in `scripts/test-validate.sh`, because case 36 pins the set of
  check scripts that `test.sh` runs.
- Resolved (auto): the rule checks scrap **and** bench name equality, plus the fallback bench's
  existence, using the exact Beastforge names, because the bench token for `swamp turtle` is
  `Turtle`, not `Swamp Turtle`.
- Resolved (auto): subtask 2 is chained after 1 rather than parallel, because repo convention is to
  quote measured counts, which only exist after 1 lands.

## 6. Human-only follow-ups (unchanged, must appear in result.md)

Build `mods/beastforge-weaponry/beastforge-weaponry.mod` in the FCS (Windows GUI app under Proton,
cannot be driven headlessly), and replace the placeholder vanilla meshes with real Beastforge art;
the records' `mesh` fields point at vanilla game meshes and at
`./mods/BBGoatsBeastforge/Buildings/Meshes/*.mesh` in the Workshop download (id 3282759164).

## plan.json

```json
{
  "task": "test-records-fixtures-and-animal-bench-rule",
  "repo": "MorenoS96/kenshimods",
  "summary": "scripts/test-records.py is the record-consistency check that CI runs on every push, but only three of the suite's 46 assertions touch it, and those cover only mesh resolution; docs/plans/settings-grammar-consistency.md names its quote-stripping rule as the repo's one remaining unpinned behaviour. Pin those rules with fixture cases 46-53 in scripts/test-validate.sh (run through the existing run_records helper, with KENSHI_GAME_DIR=/nonexistent KENSHI_WORKSHOP_DIR=/nonexistent so CI without Kenshi agrees), and measured reproduction shows one rule is genuinely absent: a weapon pointed at another animal's bench prints OK, exit 0. Add that rule to test-records.py in its existing hardcoded-table style (animal -> scrap item, armour bench, standalone fallback bench), then record the change in CHANGELOG 0.13, README.md, AGENTS.md, the mod README, a new docs/plans/test-records-fixtures.md, assumptions.md and result.md, and correct the stale layout block in docs/mod-workflow.md. Every other remaining TODO in the changelog is human-only (the FCS .mod binary and real meshes, AGENTS.md rule 2). Measured baseline: 46 passed / 0 failed (41 with KENSHIMOD_NO_SELFTEST=1), test.sh 4 checks 4 green.",
  "open_questions": [],
  "subtasks": [
    {
      "id": 1,
      "title": "Pin test-records.py with fixtures 46-53 and add the animal->bench rule",
      "prompt": "Repo: MorenoS96/kenshimods (branch you are given). Task: pin scripts/test-records.py's record-consistency rules with fixture cases, and close the one rule those fixtures reveal is missing.\n\nTouch ONLY scripts/test-validate.sh and scripts/test-records.py. Do NOT touch scripts/validate.sh, scripts/test.sh, scripts/test-lua-settings.py, mods/**/records/*.json, mods/beastforge-weaponry/beastforge-weaponry_settings.txt, any .lua, .github/**, the docs, or the game install.\n\nRead the existing helpers at the top of scripts/test-validate.sh first: repo_copy <case> copies this repo's scripts/ and mods/ into $TMP/<case>; run_records <case> [ENV=VAL ...] runs test-records.py with cwd in that case dir; check <case> <exit> <regex> [regex2] and check_two <caseA> <exitA> <regexA> <caseB> <exitB> <regexB> [ENV for B] use the global RUNNER, which is run_validate by default and was switched to run_records for cases 42/43 and back to run_validate before case 45. Add your new cases AFTER case 45, set RUNNER=run_records before them, and put them before the final 'echo \"$pass passed, $fail failed\"' block.\n\nAdd cases 46-53. Each one starts from its own repo_copy (so mutations do not leak between cases) and passes KENSHI_GAME_DIR=/nonexistent KENSHI_WORKSHOP_DIR=/nonexistent, exactly as case 43b does, so the suite passes on machines with no Kenshi. Mutate one field per case so a passing case still prints exactly 'OK: 8 weapons, 12 benches, 13 settings'.\n  46. quoted settings value (sed 's/^DAMAGE_SCALE=1.00/DAMAGE_SCALE = \"1.50\"/' on mods/beastforge-weaponry/beastforge-weaponry_settings.txt) -> exit 0, matches '^OK: 8 weapons, 12 benches, 13 settings$'. This closes the open question in docs/plans/settings-grammar-consistency.md.\n  47. delete the LOG_FILE= line -> exit 1, output matches 'reads LOG_FILE, which the settings file does not define'.\n  48. append FOO_FLAG=1 to the settings file -> exit 1, output matches 'settings key FOO_FLAG is never read by'.\n  49. MIN_SMITHING_SKILL=120 -> exit 1, output matches 'MIN_SMITHING_SKILL=120 outside 0-80'.\n  50a/50b via check_two: 50a rename a weapon's string_id so two weapons share it -> exit 1 matching 'missing or duplicate string_id'; 50b an unmutated copy -> exit 0 matching '^OK: 8 weapons, 12 benches, 13 settings$'.\n  51. rename every 'Bonedog Armour Crafting Bench' in records/weapons.json to 'Bogus Bench' -> exit 1 matching 'some weapon points at a bench that is not in records/benches.json'.\n  52. set one bench cost entry's count to 0 in records/benches.json -> exit 1 matching 'build cost has an empty or zero entry'.\n  53a/53b via check_two: 53a change Bone Club's bench from 'Bonedog Armour Crafting Bench' to 'Beakthing Armour Crafting Bench' -> exit 1, output must name the animal/bench mismatch; 53b an unmutated copy -> exit 0 matching '^OK: 8 weapons, 12 benches, 13 settings$'.\n\nRED FIRST: before editing test-records.py, run the suite and capture the real FAIL line for 53a (and paste it into your result notes / commit message). 46-52 are green immediately because they pin behaviour that already exists; only 53a is red before the change. Verify this claim by running the suite, not by reading the code.\n\nThen implement the new rule in scripts/test-records.py, in the file's existing hardcoded-table style. Replace the ANIMALS set with a table of the exact Beastforge names:\n  ANIMAL_RECORDS = {\n    \"bone dog\": (\"Bonedog Scraps\", \"Bonedog Armour Crafting Bench\", \"Bonedog Weapon Crafting Bench\"),\n    \"beak thing\": (\"Beakthing Scraps\", \"Beakthing Armour Crafting Bench\", \"Beakthing Weapon Crafting Bench\"),\n    \"garru\": (\"Garru Scraps\", \"Garru Armour Crafting Bench\", \"Garru Weapon Crafting Bench\"),\n    \"skimmer\": (\"Skimmer Scraps\", \"Skimmer Armour Crafting Bench\", \"Skimmer Weapon Crafting Bench\"),\n    \"swamp turtle\": (\"Swamp Turtle Scraps\", \"Turtle Armour Crafting Bench\", \"Turtle Weapon Crafting Bench\"),\n    \"leviathan\": (\"Leviathan Scraps\", \"Leviathan Armour Crafting Bench\", \"Leviathan Weapon Crafting Bench\"),\n  }\nUse its keys wherever ANIMALS was used (the 'unknown animal' check and the 'cover all six animals' check). In the weapon loop check w[\"scrap\"] equals that animal's scrap item and w[\"bench\"] equals that animal's armour bench, with a message naming the weapon, its animal, the bench it points at and the bench it should point at. After the benches are loaded, check that each animal's standalone fallback bench is present in bench_names. Keep the existing error style (check(cond, msg), printed indented under FAIL). Do not touch the mesh resolver, the settings parser, the key-coverage logic or the endgame-tier check. Do not add a settings-range check to validate.sh - the gate checks grammar and an empty value is legal (LOG_FILE=\"\" disables logging).\n\nVerify and report the measured numbers in your commit message:\n  ./scripts/test.sh                       -> '4 checks, 4 green', exit 0\n  ./scripts/test-validate.sh              -> all PASS, exit 0; count the case numbers and PASS lines yourself and state them (baseline was 45 case numbers / 46 assertions, so expect 53 / 54, but measure it)\n  KENSHIMOD_NO_SELFTEST=1 ./scripts/test-validate.sh -> all PASS; report the measured count\n  python3 scripts/test-records.py         -> 'OK: 8 weapons, 12 benches, 13 settings', exit 0\nAll 54 assertions must pass. Do not merge to main; commit on the task branch."
    },
    {
      "id": 2,
      "after": 1,
      "title": "Record the change: changelog 0.13, READMEs, AGENTS.md, plan note, assumptions, result",
      "prompt": "Repo: MorenoS96/kenshimods. Subtask 1 is already merged on the task branch: scripts/test-records.py now checks that each weapon's scrap item and bench belong to the weapon's animal and that each animal's '<Token> Weapon Crafting Bench' fallback exists, and scripts/test-validate.sh has new cases 46-53 (46 quoted settings value, 47 missing LOG_FILE key, 48 settings key the Lua never reads, 49 MIN_SMITHING_SKILL out of range, 50a/50b duplicate string_id pair, 51 bench pointing at a nonexistent bench, 52 zero-count build cost, 53a/53b animal/bench mismatch pair). Your job is documentation only.\n\nFiles you may touch: CHANGELOG-beastforge-weaponry.md, README.md, AGENTS.md, mods/beastforge-weaponry/README.md, docs/mod-workflow.md, docs/plans/test-records-fixtures.md (new), assumptions.md, result.md. Do NOT touch scripts/**, mods/**/records/, the settings file, any .lua, .github/**, or any mods/*/AGENTS.md brief.\n\nRun the suite yourself on the branch and quote only numbers you measured. Run at least: ./scripts/test.sh, ./scripts/test-validate.sh, KENSHIMOD_NO_SELFTEST=1 ./scripts/test-validate.sh, python3 scripts/test-records.py. Quote the actual 'N passed, 0 failed' lines and the suite time.\n\nWrite, in each file's existing voice and structure:\n1. CHANGELOG-beastforge-weaponry.md: a new '## 0.13 - test-records.py is now pinned by fixtures, and checks the animal/bench pairing (2026-12-31)' entry at the top, in the shape of the 0.10/0.11/0.12 entries: the gap (test-records.py runs in CI but only cases 42 and 43a/43b tested any of its rules, and docs/plans/settings-grammar-consistency.md already flagged its quote stripping as unpinned), the reproduction of the missing rule (change Bone Club's bench to 'Beakthing Armour Crafting Bench' in a throwaway copy with KENSHI_GAME_DIR=/nonexistent KENSHI_WORKSHOP_DIR=/nonexistent -> 'OK: 8 weapons, 12 benches, 13 settings', exit 0), red-first (case 53a failing against the unpatched test-records.py, with its real FAIL line pasted from your own run), what is now pinned (cases 46-53, one field mutated per case, each passing its own repo_copy and overriding the Kenshi roots so CI without the game agrees), the verification output, and the 'Still TODO, by a human' bullet carried forward unchanged (the .mod binary in FCS, real meshes). Also note the deliberately unchecked tier vocabulary as a follow-up.\n2. README.md (root): update the sentence 'All 45 case numbers - 46 assertions - currently pass' to the measured numbers, name cases 46-53 next to the mentions of 33-36, 37-41, 42/43a/43b and 44/45a/45b, and add one sentence to the test-records.py paragraph saying it also checks that each weapon's scrap and bench belong to its animal and that the standalone fallback bench exists.\n3. AGENTS.md (root): update the 'All 45 case numbers - 46 assertions' sentence in 'Validate & test' to the measured numbers, and correct the sentence that says test-validate.sh pins only test-records.py's mesh resolution so it names the new rule and cases 46-53.\n4. mods/beastforge-weaponry/README.md: in the Checks block, extend the test-records.py description to name the animal/bench and fallback-bench checks, and reference the fixture cases.\n5. docs/mod-workflow.md: its 'Repo layout convention' block omits records/*.json and the per-mod AGENTS.md brief that validate.sh now requires (AGENTS.md rule 3); add them.\n6. docs/plans/test-records-fixtures.md: a new plan note in the same shape as docs/plans/beastforge-bench-mesh-resolution.md and docs/plans/mod-brief-gate.md: goal, why this was the next step (every remaining changelog TODO is human-only per AGENTS.md rule 2; the only named unpinned behaviour was test-records.py's), the measured evidence table (each mutation and its real output, including the wrong-animal-bench case printing OK before the change), the decisions (fixtures in test-validate.sh rather than a fifth script because case 36 pins which scripts test.sh runs; one table ANIMAL_RECORDS rather than a generalised checker; Kenshi roots overridden to /nonexistent so CI agrees; RUNNER switched to run_records and reset to run_validate), the alternatives rejected (generalising test-records.py for a second mod; adding settings ranges to validate.sh, which would break LOG_FILE=\"\"; a separate fixtures script), and the human-only follow-ups.\n7. assumptions.md: append one line per decision you made, in the existing 'Resolved (auto): ... (why)' form.\n8. result.md: name the chosen step and why it was the logical next one (no ROADMAP/TODO exists; all remaining changelog TODOs are human-only FCS/mesh work; test-records.py is the only check that runs in CI with almost no coverage of its own rules), the measured baseline and the measured post-change output, the red-first proof for case 53a, and per AGENTS.md rule 2 a note that the binary .mod still needs a human in the FCS.\n\nVerify before committing: ./scripts/test.sh prints '4 checks, 4 green' and exits 0. Commit on the task branch; do not merge or push to main."
    }
  ]
}
```
