# Plan — make the Beastforge settings grammar one grammar (gate ↔ reader ↔ record test)

## What and why (one paragraph)

`mods/beastforge-weaponry/beastforge-weaponry_settings.txt` is the mod's only user-facing
interface, and three parts of the repo disagree about its grammar. `scripts/validate.sh` — the
hard pre-PR gate in AGENTS.md rule 4 — accepts a trailing inline comment after a value
(`DAMAGE_SCALE=1.5 # doubled by the smith`), while `scripts/test-records.py` fails the same
file and the in-game reader silently drops the value and keeps the default. A user can
therefore ship a settings file that passes the gate, fails the record test and, on a real
install, quietly does nothing. The settings file also tells the user `set LOG_FILE to "" to
disable logging`, which the reader does not honour: it writes a file literally named `""`.
Every roadmap item the repo names for this mod is done or explicitly human-only (records,
settings, init script, README all marked done; CHANGELOG 0.4 lists the `.mod` binary and
meshes as "Still TODO, by a human"), so per the job's rule 2 the next agent-doable step is
this reproducible consistency bug. Fix it by making the gate reject exactly the grammar the
reader implements, honour the documented empty/quoted `LOG_FILE`, pin both with tests, and
document the settings grammar plus the already-existing-but-unmentioned `scripts/test-lua-settings.py`.

## Evidence (run, not read)

Baseline in the workspace:

```
./scripts/validate.sh         -> OK                 exit 0
./scripts/test-validate.sh    -> 17 passed, 0 failed exit 0
./scripts/test-records.py     -> OK: 8 weapons, 12 benches, 13 settings exit 0
./scripts/test-lua-settings.py-> 10 passed, 0 failed exit 0   (lupa 2.9 installed)
```

Bug 1 — gate blesses what the reader and the record test reject (throwaway repo with one
settings file containing `DAMAGE_SCALE=1.5 # doubled by the smith`):

```
bash scripts/validate.sh      -> OK   exit 0
python3 scripts/test-records.py -> FAIL ... DAMAGE_SCALE=1.5 # doubled by the smith is not a number
```

and running the actual init script in lupa against the same file logs:

```
WARN [BeastforgeWeaponry] settings: DAMAGE_SCALE=1.5 # doubled by the smith is not a number, keeping 1.0
[BeastforgeWeaponry] DAMAGE_SCALE=1.0
```

Bug 2 — the settings file's own instruction `LOG_FILE=""` (reproduced in lupa):

```
[BeastforgeWeaponry] LOG_FILE=""
[BeastforgeWeaponry] startup report written to mods/beastforge-weaponry/""
```
and the mod folder then contains a file named `""`. (`LOG_FILE=` with nothing after it already
works.) `ENABLE_GARRU=yes` -> `WARN ... is not 0 or 1, keeping 1` is correct per the docs and
is worth pinning so it cannot regress.

No value in the shipped settings file contains `#` (checked with grep: 0 matches), so
tightening the gate breaks nothing that is already in the repo.

Reference grammar: the installed community mod
`~/.local/share/Steam/steamapps/common/Kenshi/mods/automatic-gates/automatic-gates_settings.txt`
says "Each setting is a line like SETTING_NAME=value" and "Lines starting with '#' are
explanations only" — i.e. whole-line comments only, no inline comments. Our reader matches
that; our gate does not.

## Design decisions

- **Invariant chosen:** the settings grammar is whatever the in-game reader implements.
  `validate.sh` is a gate, so it must not bless lines the reader cannot parse. We therefore
  narrow the gate (`KEY = value` with no `#` inside the value), rather than teach the reader to
  strip inline comments. This is the smaller diff (one regex + fixtures vs two behaviour
  changes), matches the Kenshi convention above, and cannot break the shipped settings file.
- **Quotes are allowed, and `""` means empty.** The settings file already promises
  `LOG_FILE=""`. One `unquote` helper in the reader strips a surrounding pair of `"` from any
  value before parsing, so `LOG_FILE=""` disables logging and `LOG_FILE="report.txt"` writes
  `report.txt`. Documented in the settings header.
- Clamp ranges and the 13 keys are unchanged. `test-records.py` already asserts the settings
  keys equal the keys the init Lua reads and that each key is in range, so no new keys may be
  introduced. Ranges stay DAMAGE/DURABILITY 0.50–2.00, SCRAP_COST 0.50–3.00, MIN_SMITHING_SKILL
  0–80, flags 0/1.
- Tests are written before the behaviour change (the repo has fixture-style tests for
  validate.sh and a lupa behaviour test for the Lua), per the job's "write the missing tests
  first".
- Docs: `scripts/test-lua-settings.py` exists and passes but is named in neither root
  `README.md`, root `AGENTS.md` nor the mod README's Checks block — a stale-doc fix folded into
  the same step.

Resolved (auto): inline comments after a value — decision: **invalid**, rejected by
`validate.sh` (the gate must agree with the reader, which cannot parse them; the reference
Kenshi mod uses whole-line comments only).
Resolved (auto): `LOG_FILE=""` — decision: honour it as empty, by stripping a surrounding
quote pair from values, because the settings file itself promises that syntax.
Resolved (auto): which tests count as "the repo's tests" — decision:
`validate.sh`, `test-validate.sh`, `test-records.py`, `test-lua-settings.py` (the last skips
with exit 0 when lupa is absent).
Resolved (auto): should the Lua reader also strip inline comments as a safety net — decision:
no; it warns and keeps the default, which is the correct failure mode, and a lupa test pins it.

## Subtasks

All three touch disjoint files, so they run in parallel; none needs another's output.

1. **Honour `LOG_FILE=""` and pin the reader's grammar in lupa tests** — files:
   `mods/beastforge-weaponry/scripts/init/beastforge-weaponry.lua`,
   `scripts/test-lua-settings.py`,
   `mods/beastforge-weaponry/beastforge-weaponry_settings.txt`.
2. **Narrow `validate.sh`'s settings rule to the reader's grammar, with fixtures** — files:
   `scripts/validate.sh`, `scripts/test-validate.sh`.
3. **Document the grammar and the missing test command** — files: `README.md`, `AGENTS.md`,
   `CHANGELOG-beastforge-weaponry.md`, `mods/beastforge-weaponry/README.md`,
   `mods/beastforge-weaponry/AGENTS.md`, `assumptions.md`,
   `docs/plans/settings-grammar-consistency.md` (new).

## Status — what landed

One grammar now, in the gate, the record test and the reader: a settings line is blank, a
whole-line `#` comment, or `KEY = value` (spaces around `=` optional, a value may be wrapped in
`"`), and the value may not contain `#`. `validate.sh`'s regex rejects inline comments
(fixture cases 18a/18b and 19 pin it — re-run here: a file containing only
`DAMAGE_SCALE=1.5 # doubled` FAILs the gate, exit 1). Subtask 1 landed in the review-fix step
after the first docs commit: `unquote` in the init script strips one surrounding pair of `"`
before parsing, and `test-records.py` strips the same pair and now accepts spaces around `=`,
so all three checkers agree. Re-run with real input (a throwaway copy of the mod whose settings
file says `DAMAGE_SCALE = "1.5"` and `LOG_FILE=""`): `validate.sh` OK, `test-records.py` OK, and
the lupa run reports `DAMAGE_SCALE=1.5` and writes no report file — before the fix that same
file logged `DAMAGE_SCALE="1.5" is not a number, keeping 1.0` and created a file literally named
`""`. The lupa cases (10 before this job, 19 after both branches merged) pin quoted values, `LOG_FILE=""`, the
inline-comment warning and a bad flag keeping its default. The docs name the grammar in the
mod README's Tunables section and the mod AGENTS.md deliverable 3, and `./scripts/test-lua-settings.py`
is now listed in README.md, AGENTS.md and the mod README's Checks block (it prints `SKIP` and
exits 0 when lupa is absent). Human follow-ups are unchanged: build `beastforge-weaponry.mod` in
the FCS and replace the placeholder meshes.

## Open questions

None. The grammar decision (no inline comments; quoted values allowed; `""` disables logging)
is grounded in the reader's code, the reference mod and the reproduced runs above, and is now
implemented in all three checkers. `test-records.py`'s quote stripping is not pinned by a
fixture of its own — the shipped settings file contains no quotes — so a settings file using
quotes is covered by the gate (fixture 19) and the reader (lupa cases) but not by a record-test
case.

Human-only follow-ups, unchanged by this job: build `beastforge-weaponry.mod` in the FCS and
replace the placeholder meshes (AGENTS.md rule 2).

## plan.json

```json
{
  "task": "settings-grammar-consistency",
  "repo": "MorenoS96/kenshimods",
  "summary": "The mod's user-facing settings file is parsed inconsistently: scripts/validate.sh (the hard pre-PR gate) accepts an inline comment after a value while scripts/test-records.py fails on the same line and the in-game KenshiLua reader silently drops the value and keeps the default; the settings file also instructs 'set LOG_FILE to \"\" to disable logging' but the reader writes a file literally named \"\". Reproduced with real runs. Next step per the repo's own plans (all roadmap items for this mod are done or human-only): make the gate's settings rule match the reader's grammar (no '#' inside a value), honour quoted/empty LOG_FILE, pin both with fixture and lupa tests written first, and document the grammar plus the existing but unlisted scripts/test-lua-settings.py in the READMEs, AGENTS files and CHANGELOG.",
  "open_questions": [],
  "subtasks": [
    {
      "id": 1,
      "title": "Init script: honour LOG_FILE=\"\" and pin the settings grammar with lupa tests",
      "prompt": "Repo: MorenoS96/kenshimods (Kenshi mod repo, follow AGENTS.md).\n\nTouch ONLY these files:\n- mods/beastforge-weaponry/scripts/init/beastforge-weaponry.lua\n- scripts/test-lua-settings.py\n- mods/beastforge-weaponry/beastforge-weaponry_settings.txt\nDo not touch scripts/validate.sh, scripts/test-validate.sh, scripts/test-records.py, records/*.json or any README/AGENTS/CHANGELOG file (another subtask owns those).\n\nProblem, reproduced on this machine by running the real init script in lupa (lupa 2.9 is installed): a settings line `LOG_FILE=\"\"` — exactly the syntax the settings file's own comment tells the user to use — makes the script create a file literally named `\"\"` in the mod folder and log `startup report written to mods/beastforge-weaponry/\"\"`. Also, a line with an inline comment after the value (`DAMAGE_SCALE=1.5 # doubled`) currently warns 'is not a number, keeping 1.0'; that is the intended behaviour but nothing pins it.\n\nDecided grammar (do not re-decide it): a settings line is either blank, a whole-line '# comment', or KEY = value. An inline '#' after the value is NOT allowed (validate.sh is being tightened to reject it by another subtask). A value may be wrapped in double quotes; stripping the surrounding quotes happens before parsing, so `LOG_FILE=\"\"` means empty (logging disabled) and `LOG_FILE=\"report.txt\"` writes report.txt. The 13 keys and their clamp ranges stay exactly as they are.\n\nWrite the tests first (red), then fix (green):\n1. In scripts/test-lua-settings.py, following the existing check()/run() helper style and the existing temp-dir install layout, add cases that:\n   - `LOG_FILE=\"\"` produces NO report file and no 'startup report written to' line;\n   - `LOG_FILE=\"custom-report.txt\"` writes the report to mods/beastforge-weaponry/custom-report.txt;\n   - `DAMAGE_SCALE=\"1.5\"` is accepted and reported as DAMAGE_SCALE=1.5;\n   - `DAMAGE_SCALE=1.5 # doubled` warns 'is not a number, keeping 1.0' and reports DAMAGE_SCALE=1.0 (pin the inline-comment rejection);\n   - `ENABLE_GARRU=yes` warns 'is not 0 or 1, keeping 1' (pin the flag behaviour).\n   Run ./scripts/test-lua-settings.py and confirm the new cases FAIL before the fix.\n2. In the init script, strip a surrounding pair of double quotes from the parsed value before it is used (one small local helper, e.g. unquote(s) returning s:match('^\"(.*)\"$') or s), applied to every value including LOG_FILE, so an empty LOG_FILE disables the report as documented. Keep the KenshiLua/LuaJIT 5.1 idioms already used in the file and keep its existing 'shortcut:' comment style if you add a limit note.\n3. In beastforge-weaponry_settings.txt, add one header comment line stating the grammar the reader implements: 'KEY=value or KEY = value, one per line; # lines are comments; do not put a # after a value; a value may be quoted, LOG_FILE=\"\" disables logging.' Do not change any of the 13 keys, their values or the clamp ranges written in the comments.\n\nVerify, and paste the exact commands and output into a result.md you commit on the branch (per AGENTS.md rule 2, also state in result.md that a human must run this script in the in-game Script Editor, Ctrl+Shift+L, since there is no Lua runtime here):\n- ./scripts/validate.sh -> OK\n- ./scripts/test-lua-settings.py -> all cases PASS, exit 0\n- ./scripts/test-records.py -> OK exit 0\n- ./scripts/test-validate.sh -> all PASS exit 0"
    },
    {
      "id": 2,
      "title": "validate.sh: settings rule must reject what the reader cannot parse",
      "prompt": "Repo: MorenoS96/kenshimods. Touch ONLY scripts/validate.sh and scripts/test-validate.sh.\n\nDecided grammar (do not re-decide it): settings lines must be blank, a whole-line '# comment', or KEY = value where the value contains no '#'. Today scripts/validate.sh accepts inline comments after a value: its regex is\n  '^[[:space:]]*(#.*|[A-Za-z0-9_]+[[:space:]]*=[[:space:]]*.*)$'\nReproduced: a settings file containing only 'DAMAGE_SCALE=1.5 # doubled by the smith' passes validate.sh (OK, exit 0) while scripts/test-records.py FAILs on it and the in-game reader logs 'is not a number, keeping 1.0'. Tighten the regex so a '#' inside a value is rejected, keeping the same error message wording ('has lines that are not KEY=value or # comments'). Values may still be quoted (e.g. LOG_FILE=\"\"), and spaces around '=' are still fine. Verify that the shipped mods/beastforge-weaponry/beastforge-weaponry_settings.txt still passes ./scripts/validate.sh (no value in it contains '#').\n\nWrite the fixtures before changing the regex, in the existing fixture/check style of scripts/test-validate.sh (cases 1-17 exist; add case 18, and case 19 only if you need a second distinct expectation):\n- 18: settings file whose value has an inline '# comment' -> FAIL, exit 1, message names the file. Also confirm the same file with the inline comment removed -> OK (use check_two like case 15a/15b).\n- 19: a quoted value such as LOG_FILE=\"\" -> OK, so quoting stays legal.\nRun ./scripts/test-validate.sh and show that the new cases fail before the regex change and pass after it.\n\nVerify and report the exact output in your commit: ./scripts/test-validate.sh all PASS exit 0, ./scripts/validate.sh OK exit 0, ./scripts/test-records.py OK exit 0."
    },
    {
      "id": 3,
      "title": "Docs: settings grammar, the .mod human step, and the unlisted lupa test",
      "prompt": "Repo: MorenoS96/kenshimods. Touch ONLY README.md, AGENTS.md, CHANGELOG-beastforge-weaponry.md, mods/beastforge-weaponry/README.md, mods/beastforge-weaponry/AGENTS.md, assumptions.md and the new docs/plans/settings-grammar-consistency.md. Do not touch scripts/*.py, scripts/*.sh, mods/beastforge-weaponry/scripts/**, records/*.json or mods/beastforge-weaponry/beastforge-weaponry_settings.txt (other subtasks own those).\n\nWhat is being changed by the other subtasks (state it as fact, do not re-implement it):\n- The settings grammar is now one rule enforced by validate.sh and implemented by the reader: blank line, whole-line '# comment', or KEY = value with no '#' in the value. A value may be quoted; LOG_FILE=\"\" disables the startup report.\n- scripts/test-lua-settings.py is a lupa behaviour test for mods/beastforge-weaponry/scripts/init/beastforge-weaponry.lua (parsing, clamping, the report). It exists and passes (10 cases before this job) but is not named in README.md, AGENTS.md or mods/beastforge-weaponry/README.md.\n\nDo this, in the writing style already used in each file, keeping each file's structure intact:\n1. README.md 'Validate & test' block and AGENTS.md 'Validate & test' section: add ./scripts/test-lua-settings.py with one line saying what it checks and that it prints SKIP and exits 0 when lupa is not installed.\n2. mods/beastforge-weaponry/README.md: in the Tunables section state the settings grammar (one KEY=value per line, # comment lines only, no inline comments, quoted values allowed, LOG_FILE=\"\" disables logging) and add ./scripts/test-lua-settings.py to the Checks block.\n3. mods/beastforge-weaponry/AGENTS.md: in deliverable 3, note that the settings grammar is enforced by ./scripts/validate.sh and parsed by scripts/init/beastforge-weaponry.lua; keep the deliverable numbering unchanged.\n4. CHANGELOG-beastforge-weaponry.md: add a 0.5 entry dated 2026-12-28 for the grammar consistency fix (validate.sh now rejects inline comments, the reader honours quoted/empty LOG_FILE, new fixture and lupa tests) and keep the existing 'Still TODO, by a human' note about the .mod binary and meshes.\n5. assumptions.md: append one line per decision made here (grammar narrowed rather than the reader made lenient; quoted values supported; the lupa test counts as a repo test).\n6. docs/plans/settings-grammar-consistency.md: a plan note in the same shape as docs/plans/beastforge-weaponry-lua-settings-companion.md — what and why, the reproduced evidence (validate.sh OK on 'DAMAGE_SCALE=1.5 # doubled' while test-records.py FAILs on the same file and the lupa run logs 'is not a number, keeping 1.0'; LOG_FILE=\"\" creating a file named '\"\"'), the decision (gate follows the reader, not the reverse), and the human follow-up (build the .mod in FCS, real meshes).\n\nVerify and report in your commit message: ./scripts/validate.sh OK, ./scripts/test-validate.sh all PASS, ./scripts/test-records.py OK, ./scripts/test-lua-settings.py all PASS."
    }
  ]
}
```
