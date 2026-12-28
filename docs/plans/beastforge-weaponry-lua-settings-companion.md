# Plan — give beastforge-weaponry its KenshiLua settings reader, and first fix the validator that blocks it

## What and why (one paragraph)

`mods/beastforge-weaponry/` is records-complete but its `beastforge-weaponry_settings.txt`
is dead config: the CHANGELOG and the mod README both say "a KenshiLua init script reads
it — that script is still TODO", and `mods/beastforge-weaponry/` has no `scripts/`
directory at all. The mod brief's deliverables 1, 2, 3 and 5 are done; 4
(`scripts/init/*.lua`) is the only agent-doable deliverable left (meshes and the `.mod`
binary are human/artist work per AGENTS.md rule 2). Adding that script is currently
impossible: `scripts/validate.sh`, which AGENTS.md makes a hard pre-PR gate, rejects any
real Lua that has a comment or a string containing `end` or `do` — reproduced below. So
the next step is: pin the Lua rule with fixtures, fix the validator's tokeniser, write the
companion init script, and make the docs/record-test honest about what the script does
and does not do.

## Evidence (run, not read)

```
./scripts/validate.sh       -> OK (exit 0)
./scripts/test-validate.sh  -> 11 passed, 0 failed (exit 0)
./scripts/test-records.py   -> OK: 8 weapons, 12 benches, 13 settings (exit 0)
```

Validator behaviour reproduced in a throwaway repo containing one Lua file
(`bash scripts/validate.sh` from that repo). Re-run by this fold step, verbatim
output in brackets — a temp dir with `mods/m/scripts/init/a.lua` plus a copy of
`scripts/validate.sh`, one content per run:

| Lua file content | current output | verdict |
|---|---|---|
| `print("if")` | `FAIL ... (opens=1 ends=0)` | false positive |
| `-- an end here` | `FAIL ... (opens=0 ends=1)` | false positive |
| `--[[ end ]]` | `FAIL ... (opens=0 ends=1)` | false positive |
| `local s = "end end end"` | `FAIL ... (opens=0 ends=3)` | false positive |
| `if a then print("do") end` | `FAIL ... (opens=2 ends=1)` | false positive |
| `if a then` + `print("the end")` (genuinely unterminated) | `OK` | false negative |
| `repeat print(1) until x` | `OK` | correct, but an unterminated `repeat` is invisible |

All seven rows were re-run and confirmed (e.g. `-- an end here` -> `FAIL m: ...
block keywords unbalanced (opens=0 ends=1)`, exit 1; `if a then` + `print("the end")`
-> `OK`, exit 0). The `shortcut:` comment in validate.sh already admits this limit:
"strings and comments can still miscount ("end" inside a string) - upgrade path is a
real Lua tokenizer."

Toolchain verified here: `python3`, `jq`, `git`; **no** `lua`/`luajit`/`lua5.1`; no sudo.
Real working KenshiLua mods are installed at
`~/.local/share/Steam/steamapps/workshop/content/233860/`, including
`3806949810/scripts/init/automatic_gates.lua`, whose settings pattern is:
`local MOD_DATA_FOLDER = "mods/automatic-gates"` → `io.open(SETTINGS_FILE, "r")`,
per-key parse with `clampNumber(name, value, min, max)` that logs the clamp, and a
persistent log file in the same folder. Its own comment states the fact we need:
"Relative paths resolve against the Kenshi install folder".

KenshiLua's bindings reference (fetched and grepped, 1.1 MB, `docs/BindingsReference.md`)
shows what a script can and cannot do:
- exists: `UtilityT.readFile(path)`, `UtilityT.writeFile(path, content, append)`,
  `UtilityT.fileExistsASCII(file)`, `UtilityT.folderExists(folder)`, plus LuaJIT `io.*`.
- `Weapon` exposes `bleedDamage`, `modAttack`, `combatWeight`, `category`; `Sword`
  exposes `cutDamage`, `bluntDamage`, `minCutDamage`; `Gear` exposes `value`, `level`;
  `InventoryItemBase` exposes `quality`, `weight` — all on **live item instances**.
- There is **no** setter for a weapon record's cut/blunt multipliers, for a recipe's
  scrap count, or for a craft skill requirement. `CraftingBuilding` exposes only the
  runtime craft queue (`crafting`, `inItems`), not the recipe table.
- No API exposes the list of active mods, so "is Beastforge installed" cannot be
  checked reliably from a script.

Conclusion: the settings file's numeric tunables are **FCS-side** (the human types them
into the `.mod`); the script's honest job is to parse, clamp, report them, and write the
startup log — exactly the automatic-gates pattern the settings header already promises.

## Design decisions

1. **Fixtures before the fix, inside one subtask.** Subtask 1 adds the new fixture cases
   and then changes `validate.sh` so they pass, in the same commit. Splitting red and
   green across two PRs would hand the reviewer a PR whose own test command fails, which
   AGENTS.md forbids ("validate.sh MUST pass before any PR"). The subtask reports the
   pre-fix FAIL lines in `result.md` as proof the cases were red.
2. **Tokeniser-lite, stdlib only.** Strip `--` line comments, `--[[ ]]` block comments and
   string literals (`"..."`, `'...'`, `[[...]]`) before counting `function|if|for|while|do`
   openers and `end` closers, keeping the existing for/while+`do` and `elseif` rules, and
   add a `repeat`/`until` balance check. Implemented with python3 (already a validate.sh
   dependency) instead of grep, still one file. Remaining limit documented in a `shortcut:`
   comment: unmatched quotes / `[[` inside a string still miscount; upgrade path is a real
   Lua lexer.
3. **The companion script is deliberately small (~60 lines, LuaJIT 5.1 syntax only).** It
   reads `mods/beastforge-weaponry/beastforge-weaponry_settings.txt` with `io.open`,
   mirrors validate.sh's accepted grammar (`KEY=value`, optional spaces around `=`, `#`
   comments, blank lines), clamps each numeric key to the range the README declares, logs
   the effective config, and states in its header which keys are FCS-side record knobs it
   cannot apply. It does **not** try to mutate game state: the bindings have no setters for
   the tunables, so promising that would be a lie.
4. **No `lua` dependency, no CI.** The script's logic is not executable here (AGENTS.md
   rule 2 accepts this). The only runnable guard is the key-coverage test added to
   `test-records.py`: every key in the settings file must appear in the Lua reader and
   vice versa, so the two files cannot drift. `lupa` happens to be importable on this
   machine but is not a repo dependency, so the test does not use it.
5. **Docs must stop promising what the bindings cannot do.** The mod README's Tunables
   table stays, but each row is labelled "applied in the FCS record" or "applied by the
   init script", and the "script is still TODO" sentences are removed.
6. **Mesh paths are asserted, not assumed.** All 8 weapon placeholder meshes verified to
   exist under `data/items/weapons/mesh/` in the installed game. The bench records point
   at BBgoat paths that do not resolve on this machine (Beastforge is not installed), so
   the assertion covers weapon meshes only and skips when the game folder is absent.

## Subtasks

| # | Title | Files | Depends on |
|---|---|---|---|
| 1 | Fix `validate.sh`'s Lua checker (fixtures first) | `scripts/validate.sh`, `scripts/test-validate.sh` | — |
| 2 | Write the KenshiLua companion init script | `mods/beastforge-weaponry/scripts/init/beastforge-weaponry.lua` (new) | 1 |
| 3 | Key-coverage test + honest docs | `scripts/test-records.py`, `mods/beastforge-weaponry/README.md`, `mods/beastforge-weaponry/AGENTS.md`, `CHANGELOG-beastforge-weaponry.md`, `README.md` | 2 |

Ordering rationale: 2 needs 1, because a script with real comments cannot pass the gate.
3 needs 2, because the coverage test reads the Lua file. 1 and 2 touch disjoint files and
1 is independent of 3.

## Verification the finished job must show

```sh
./scripts/validate.sh         # OK, exit 0 (the new .lua is now in the mod and passes)
./scripts/test-validate.sh    # 15 fixture cases, all PASS, exit 0
./scripts/test-records.py     # OK: 8 weapons, 12 benches, 13 settings, key coverage, exit 0
```

Subtask 1 must also paste the pre-fix FAIL lines it reproduced, and subtask 2 must paste
`./scripts/validate.sh` output showing the new Lua file passes.

## Open questions

None. Every ambiguity was resolved from the repo, the installed mods or the KenshiLua
bindings reference (see below).

## Resolved (auto)

- **Resolved (auto): human answers to fold?** — no `answers.md` exists in the control
  directory, so there were no human answers to fold. This step instead re-checked every
  open question the draft raised against the repo and the installed game, and each one
  below is grounded in something read or run here. `open_questions` is empty.
- **Resolved (auto): which step is next?** — deliverable 4 (the Lua settings reader); the
  CHANGELOG, mod README and the previous job's plan all name it as the remaining TODO,
  and meshes/`.mod` are human steps.
- **Resolved (auto): should the script implement DAMAGE_SCALE / SCRAP_COST_SCALE?** — no;
  KenshiLua's bindings expose no item-record or recipe setters (grep of
  `docs/BindingsReference.md`), so the script parses/clamps/reports and the README says the
  numeric knobs are applied in the FCS record.
- **Resolved (auto): how does the script find the settings file?** — `io.open` on
  `mods/beastforge-weaponry/beastforge-weaponry_settings.txt`, the path form proven by
  `automatic_gates.lua` (relative paths resolve against the Kenshi install folder), with a
  `UtilityT.readFile` fallback if `io.open` is sandbox-blocked. Workshop-installed mods do
  not live under `mods/`, so the script tries both roots and logs which one it read.
- **Resolved (auto): does the script detect whether Beastforge is installed?** — no. No
  binding exposes the active-mod list (`ModInfo` exists but is not enumerable), so the
  script logs the `STANDALONE_MODE` value and the README tells the human which bench set to
  build.
- **Resolved (auto): tests written as a separate red PR?** — no; red fixtures in their own
  PR would leave a merged PR failing AGENTS.md's gate. Tests and fix land together.
- **Resolved (auto): is a settings→records generator better than Lua?** — no. It would
  rewrite `records/*.json`, which `test-records.py` pins against the seed scrap counts, and
  the repo's own plan names the Lua companion as the next job.
- **Resolved (auto): enforce AGENTS.md rule 3 ("every mod dir has an AGENTS.md") in
  validate.sh?** — no. Eight of the eleven existing fixtures have no AGENTS.md, and the
  rule is a review item, not a structural one. Left as a human check.
- **Resolved (auto): vault** — searched `/home/morenoschuenemann/obsidian/VaultForPi/ObsidianPi`
  for "kenshi"/"beastforge": only `PersonalNotes/kenshi-keyboard-mouse-fix.md`. No vault
  requirements to honour.

## Assumptions

- The Lua script cannot be executed here (no Lua interpreter, AGENTS.md rule 2); its
  API calls are taken verbatim from the KenshiLua bindings reference and the installed
  `automatic_gates.lua`. `result.md` must state that a human runs it in the in-game Script
  Editor (`Ctrl+Shift+L`) on a clean save.
- Clamp ranges are the ones already documented in the mod README and settings comments
  (`DAMAGE_SCALE`/`DURABILITY_SCALE` 0.5–2.0, `SCRAP_COST_SCALE` 0.5–3.0,
  `MIN_SMITHING_SKILL` 0–80, flags 0/1); they are not invented.
- The settings file's 13 keys stay unchanged, so `test-records.py`'s existing expectations
  remain valid.

## plan.json

```json
{
  "task": "beastforge-weaponry-lua-settings-companion",
  "repo": "MorenoS96/kenshimods",
  "summary": "mods/beastforge-weaponry/beastforge-weaponry_settings.txt has 13 tunables that nothing reads: the CHANGELOG, the mod README and the previous job's plan all name 'the KenshiLua init script' as the remaining TODO, and the mod has no scripts/ directory at all. Adding it is blocked by scripts/validate.sh, AGENTS.md's hard pre-PR gate, which mis-counts Lua keywords inside comments and strings (reproduced: '-- an end here' FAILs, 'if a then print(\"the end\")' falsely PASSes). This job pins the Lua rule with fixture cases, replaces the grep-based keyword count in validate.sh with a comment/string-stripping tokeniser plus a repeat/until balance check, writes the ~60-line KenshiLua companion that reads and clamps the settings file and writes a startup log (modelled on the installed automatic-gates mod), and extends test-records.py so the settings keys and the Lua reader cannot drift, with docs updated to say plainly that the numeric tunables are applied in the FCS record because KenshiLua exposes no item-record or recipe setters.",
  "open_questions": [],
  "subtasks": [
    {
      "id": 1,
      "title": "Fix scripts/validate.sh's Lua checker (fixtures first)",
      "prompt": "Work only in scripts/validate.sh and scripts/test-validate.sh. Do not touch mods/, docs/, scripts/test-records.py or any other file.\n\nFirst reproduce the bug and record the output: create a temp dir with mods/testmod/scripts/init/x.lua containing exactly `-- an end here\\nlocal s = \"the end\"\\nif a then print(\"do\") end\\n`, run `bash scripts/validate.sh` with cwd set to that temp dir, and note the FAIL line. Then add fixture cases to scripts/test-validate.sh (follow its existing `fixture`/`run_validate`/`check` helpers, keep the existing 11 cases unchanged) that pin the fixed behaviour:\n  12. Lua with a `--` line comment containing the word `end` and a string containing `end` -> expect exit 0, `OK` (currently FAILs).\n  13. Lua with a `--[[ block comment ]]` containing `end` and `do`, plus a balanced `for i = 1, 3 do print(i) end` -> expect exit 0, `OK` (currently FAILs).\n  14. Lua with a genuinely unterminated block, `if a then` followed by `print(\"the end\")` and no `end` -> expect exit 1 with a FAIL naming the file (currently passes).\n  15. Lua with `repeat print(1) until x` and a balanced `if` -> expect exit 0; and Lua with `repeat print(1)` and no `until` -> expect exit 1.\nThen change scripts/validate.sh so all 15 cases pass: replace the grep keyword count with a python3 heredoc (python3 is already a validate.sh dependency) that, per .lua file, strips `--[[...]]` block comments, `--` line comments and string literals (`\"...\"`, `'...'`, `[[...]]`), then counts openers function|if|for|while|do where a for/while and the `do` it belongs to count as ONE opener, `elseif` is not an opener, `end` is the closer, and additionally checks `repeat` and `until` occur the same number of times. Keep the check inside the existing while-read loop over `find \"$dir\" -name '*.lua' -size +0`, emit the same style of FAIL line (`FAIL <mod>: <file> ...`), keep the script single-file and dependency-free, and replace the existing `shortcut:` comment with one stating the remaining limit (unbalanced quotes or `[[` inside a string still miscounts) and the upgrade path (a real Lua lexer).\n\nVerify and paste the output in result.md: `./scripts/test-validate.sh` -> '15 passed, 0 failed' exit 0; `./scripts/validate.sh` -> OK exit 0; and the reproduction FAIL line from the temp dir proving case 12 was red before the fix."
    },
    {
      "id": 2,
      "after": 1,
      "title": "Write the KenshiLua companion init script",
      "prompt": "Create exactly one new file: mods/beastforge-weaponry/scripts/init/beastforge-weaponry.lua (the mod currently has no scripts/ directory). Touch nothing else: not records/*.json, not beastforge-weaponry_settings.txt, not scripts/validate.sh, not docs, not README/CHANGELOG.\n\nIt is a KenshiLua (RE_Kenshi, LuaJIT 5.1 semantics) script auto-run on game start. Model it on the installed working mod /home/morenoschuenemann/.local/share/Steam/steamapps/workshop/content/233860/3806949810/scripts/init/automatic_gates.lua — read that file first and copy its idioms: a MOD_DATA_FOLDER constant, io.open-based settings reading, a trim helper, a clampNumber(name, value, min, max) that logs when it clamps, and a startup summary log line.\n\nScope, deliberately small (about 60 lines):\n- Locate the settings file: try `mods/beastforge-weaponry/beastforge-weaponry_settings.txt` first (relative paths resolve against the Kenshi install folder — this is how automatic-gates does it); if io.open fails, try the same file under the mod's own scripts/ parent using UtilityT.readFile, and if that also fails, log a warning and use the defaults. Log which path was read.\n- Parse exactly the grammar scripts/validate.sh accepts: `KEY=value` with optional whitespace around `=`, `#` comment lines, blank lines.\n- Keys and their clamp ranges (taken from the settings file comments and mods/beastforge-weaponry/README.md, do not invent others): ENABLE_BONE_DOG, ENABLE_BEAK_THING, ENABLE_GARRU, ENABLE_SKIMMER, ENABLE_SWAMP_TURTLE, ENABLE_LEVIATHAN, RESEARCH_REQUIRED, STANDALONE_MODE (all 0 or 1, anything else logs a warning and keeps the default 1/1/0 respectively); DAMAGE_SCALE and DURABILITY_SCALE clamped to 0.50-2.00; SCRAP_COST_SCALE clamped to 0.50-3.00; MIN_SMITHING_SKILL clamped to 0-80; LOG_FILE a string (empty disables logging).\n- Write a one-line-per-key startup report to LOG_FILE in the same folder (the automatic-gates pattern: open with mode \"w\", flush each write), and also print the same report via KenshiLua.log / KenshiLua.logWarn if those globals exist (guard with `if KenshiLua and KenshiLua.log then ... end` so the script cannot error if they are absent).\n- The script MUST NOT try to change item stats, recipe scrap counts or skill requirements. A header comment states why: KenshiLua exposes no setters for FCS item records or craft recipes (only live-instance fields such as Weapon.bleedDamage and Gear.value), so DAMAGE_SCALE, DURABILITY_SCALE, SCRAP_COST_SCALE, MIN_SMITHING_SKILL and RESEARCH_REQUIRED are record-level knobs the human applies in the FCS; the script reports the effective values so the human knows what to type in, and STANDALONE_MODE only affects which bench set the README tells them to build. Put a `shortcut:` comment noting the upgrade path (apply the scales to a live item instance once KenshiLua exposes item-record setters).\n- Every key in beastforge-weaponry_settings.txt must appear in this script, and no key may appear that is absent from it (a later subtask adds a test for this).\n- Use only Lua 5.1/LuaJIT syntax: no goto labels, no `//`, no integer division.\n\nVerify and paste the output in result.md: `./scripts/validate.sh` prints OK exit 0 with the new .lua present (subtask 1 fixed the false positives, so a commented, string-heavy script passes); `./scripts/test-validate.sh` and `./scripts/test-records.py` still exit 0. State in result.md, per AGENTS.md rule 2, that the script cannot be executed here (no Lua interpreter, FCS is a Windows GUI app) and must be run in the in-game Script Editor (Ctrl+Shift+L) on a clean save."
    },
    {
      "id": 3,
      "after": 2,
      "title": "Drift test + honest docs for the settings reader",
      "prompt": "Touch only: scripts/test-records.py, mods/beastforge-weaponry/README.md, mods/beastforge-weaponry/AGENTS.md, CHANGELOG-beastforge-weaponry.md and the root README.md. Do not modify scripts/validate.sh, scripts/test-validate.sh, mods/beastforge-weaponry/records/*.json, mods/beastforge-weaponry/beastforge-weaponry_settings.txt, or the new mods/beastforge-weaponry/scripts/init/beastforge-weaponry.lua.\n\n1. Extend scripts/test-records.py (stdlib only, same check()/errors-list style it already uses) with:\n   - Key-coverage: read mods/beastforge-weaponry/scripts/init/beastforge-weaponry.lua; the set of settings keys it references must equal the set of KEY lines in beastforge-weaponry_settings.txt. Report any key the script does not read and any key it reads that the settings file does not define.\n   - Mesh existence for weapon placeholder meshes: for each weapon `mesh` in records/weapons.json, normalise the backslash path and check the file exists under /home/morenoschuenemann/.local/share/Steam/steamapps/common/Kenshi/ (all eight were verified to exist, e.g. data/items/weapons/mesh/club03.mesh). Add a `shortcut:`-style comment: this check is skipped silently when that game folder does not exist, so the test still passes on machines without the game installed. Do not apply this check to bench meshes (they point at BBgoat paths that do not resolve on this machine because Beastforge is not installed).\n   - Replace the fragile `max(weapons, key=lambda w: w[\"tier\"] == \"endgame\")` line with an explicit filter asserting exactly one weapon has tier \"endgame\" and it is the Leviathan Greatsword.\n2. Update mods/beastforge-weaponry/README.md: remove the \"that script is still TODO\" sentence in Tunables and the \"Lua companion scripts\" TODO in the blockquote; describe scripts/init/beastforge-weaponry.lua as the settings reader; annotate the Tunables table so each row says whether the value is applied in the FCS record (DAMAGE_SCALE, DURABILITY_SCALE, SCRAP_COST_SCALE, MIN_SMITHING_SKILL, RESEARCH_REQUIRED, ENABLE_* — KenshiLua has no item-record or recipe setters) or only reported by the script (LOG_FILE, STANDALONE_MODE). Add `./scripts/test-records.py` to the Checks block with the new coverage wording. Fix the stale line that says test-records.py checks 'every bench recipe points at a real weapon' — it actually checks each weapon's bench exists in records/benches.json.\n3. mods/beastforge-weaponry/AGENTS.md: mark deliverable 4 as done (the init script exists, and records-level tunables stay in the records), keeping the deliverable list intact.\n4. CHANGELOG-beastforge-weaponry.md: add a 0.4 entry (date 2026-12-28) for the init script, the validator Lua tokeniser fix, and the test/docs changes; state that the .mod binary and meshes remain human TODOs.\n5. Root README.md: add one line under 'Validate & test' describing what test-records.py now also checks (settings/Lua key coverage, weapon placeholder meshes). Do not restructure the README.\n\nVerify and paste in result.md: `./scripts/validate.sh` OK, `./scripts/test-validate.sh` all PASS exit 0, `./scripts/test-records.py` OK exit 0; also show that the coverage test fails if you temporarily delete a key from the Lua file (run it once against a modified copy in /tmp, do not commit that change)."
    }
  ]
}
```
