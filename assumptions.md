# assumptions

- No Kenshi, no FCS, no Lua runtime here (AGENTS.md rule 2), so the deliverable
  is the JSON record spec; a human types it into the FCS to produce the `.mod`.
- Kenshi weapon "damage" is a multiplier, not a flat number, so stats are given
  as FCS cut/blunt/pierce multipliers on the vanilla scale, anchored to vanilla
  gear (Iron Stick, Mercenary Club, Fragment Axe, Nodachi).
- Recipes gate on the Kenshi **weapon smithing** skill, mirroring Beastforge's
  armour recipes; the `tier` field (early/mid/endgame) sets the unlock order a
  human types into the FCS.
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
- Review fix: the settings file has one candidate path (`mods/beastforge-weaponry/...`);
  `UtilityT.readFile` is the fallback for that same path, since a KenshiLua script
  cannot know its own folder and a bare filename also resolves to the install root.
- The startup report reads `config`, not the default tables, so it shows the values
  the settings file actually set.
- `scripts/test-lua-settings.py` runs the init script in `lupa` (installed here) as a
  behaviour check; it skips with exit 0 if lupa is missing. Still not the game's LuaJIT.
- Key coverage is read from the Lua source as all-caps identifiers with comments
  stripped, minus identifiers introduced by `local X =` (MOD_NAME, SETTINGS_PATH,
  FLAGS, NUMERIC), so the script's own variables are not mistaken for tunables.
- The mesh check uses the absolute game path from AGENTS.md and is skipped when that
  folder does not exist, so the test still passes without the game installed. As of 0.11 both
  roots are overridable with `KENSHI_GAME_DIR` / `KENSHI_WORKSHOP_DIR`.
- Weapon meshes and the six standalone bench meshes are checked; the six armour bench meshes
  point at `./mods/BBGoatsBeastforge/Buildings/Meshes/`, which lives in the Steam Workshop download
  (id 3282759164) rather than under the game's `mods` folder, so they used to be skipped. Since
  0.11 they are resolved against that download and checked like the others.
- The review asked for the wrong bench-mesh justification to be corrected in
  assumptions.md as well as the code comment and CHANGELOG, so this step touched that
  file even though the original step listed a narrower file set.
- The CHANGELOG 0.3 line "that script is still TODO" was pointed at 0.4, since the
  init script now exists.
- Settings grammar now rejects a `#` inside a value (`DAMAGE_SCALE=1.5 # note`), matching
  the in-game reader and scripts/test-records.py; quoted values like `LOG_FILE=""` stay legal.
- Case 19 was added because it pins a distinct expectation (quoting stays legal) that
  case 18 alone would not cover.
- The grammar was narrowed in `validate.sh` rather than making the Lua reader lenient about
  inline comments: the reader is the thing that runs in the game, so the gate follows it
  (documented in docs/plans/settings-grammar-consistency.md).
- Quoted values are part of the grammar (`LOG_FILE=""` disables the report, `LOG_FILE="report.txt"`
  writes report.txt); this is stated in the mod README and CHANGELOG 0.5 rather than left to the
  settings file header alone.
- `scripts/test-lua-settings.py` counts as a repo test even though `lupa` is not a declared
  dependency: it prints `SKIP` and exits 0 when `lupa` is absent, so it never blocks a PR.
- This docs step verified the gate side only (a throwaway settings file containing
  `DAMAGE_SCALE=1.5 # doubled` now FAILs validate.sh, exit 1).
- Review fix: the reader did not strip quotes on this branch (a lupa run with `LOG_FILE=""`
  created a file named `""` and `DAMAGE_SCALE="1.5"` warned "is not a number, keeping 1.0"), so
  the docs' quoting promise was untrue. Rather than weakening the docs, this step landed the
  missing `unquote` in `scripts/init/beastforge-weaponry.lua` and the matching strip in
  `scripts/test-records.py`, and added the lupa cases that pin it. Those files belonged to the
  sibling subtask, which never landed; the review named landing them here as the fix.
- `test-records.py`'s settings regex now allows spaces around `=` (`KEY = value`), which the gate
  and the reader already accepted, so all three checkers read the same grammar.
- The lupa key-parity check reads the logged report lines instead of the report file, so it still
  holds when `LOG_FILE=""` turns the report off.
- Merge resolution: the two branches differed only in test plumbing (report read from the
  default log file vs from every file the script wrote; key parity read from the report file
  vs from the KenshiLua log). Kept both: `run()` returns every written path with its contents,
  the report is their concatenation, and parity is read from the log lines so it survives
  `LOG_FILE=""`. 19 lupa cases after the merge; CHANGELOG and the plan were updated to say 19.
- `shopt -s nullglob` was chosen over an explicit `[ -d mods ]` guard because it fixes
  the glob itself and leaves every other line of validate.sh untouched; `mods/scripts`
  is still skipped by the existing name check.
- An empty `mods/` directory is treated as "no structure violation" (OK, exit 0), per
  the step's requirement, so a CI checkout with no mods passes.
- `result.md` and this file are rewritten by each step; earlier reports stay in git
  history (commit 62670be and before for the harness report, 08cd012 for the
  nullglob report). The merge kept both sides' bullets and updated the fixture
  count to the merged state.

## scripts/test.sh + CI workflow

- `scripts/test.sh` cds to the repo root instead of making `validate.sh`
  cwd-independent, because `test-validate.sh` runs `validate.sh` with cwd inside
  each fixture temp dir and all 21 fixtures depend on that behaviour.
- Checks are executed by their own shebang (`./scripts/validate.sh`), not with
  `bash`/`python3`, since every script in `scripts/` is already 755.
- `pip install lupa` in the workflow is `continue-on-error: true`: proved on this
  machine that `test-lua-settings.py` prints `SKIP: lupa is not installed` and
  exits 0 when the import fails, so CI must not fail if lupa cannot be built.
- No fixture test was added for `scripts/test.sh` itself — the step's file list
  excluded anything new under `scripts/` besides `test.sh`, and its pass and fail
  paths are demonstrated by the four runs in `result.md`.

## Docs step: naming `./scripts/test.sh` as the single gate

- `test.sh` does the `cd` to the repo root, not `validate.sh`, because
  `test-validate.sh` runs `validate.sh` with cwd inside each fixture temp dir; making
  the gate cwd-independent would break all 21 fixtures.
- CI does not fail when `lupa` is missing: the workflow's `pip install lupa` is
  best-effort and `test-lua-settings.py` prints `SKIP` and exits 0 on its own.
- `test.sh` has no fixture suite of its own because every check it runs is already
  pinned (21 validator fixtures, the record test, 19 `lupa` cases); it was verified by
  running it from the repo root and from `/tmp`.

## Docs step: recording the validate.sh long-comment/long-string fix

- Only level ≥ 1 was broken: the level-0 forms (`--[[ ]]`, `[[ ]]`) already matched and are
  pinned by fixture 13, so the fix extends the two existing regex alternatives rather than
  rewriting the tokeniser.
- No Lua lexer was added: `lupa` or a hand-written tokeniser is heavier than a block count
  needs, and the `shortcut:` comment keeps the upgrade path named for whoever wants it.
- The unterminated-quote gap stays a shortcut on purpose — Lua allows literal newlines
  inside `"..."`, so greedy matching matches a lexer on well-formed input, and an
  unterminated quote is a syntax error the game's Lua rejects too.
- Four fixture files chosen to cover both new forms plus a guard pair (22 long comment, 23
  long string, 24a/24b), and 24a/24b share one `check_two`, so the suite counts three new
  assertions and reads `24 passed, 0 failed`.
- Records-schema rules in `validate.sh` got no fixtures in this step: unrelated second
  improvement, kept as a follow-up in the plan note.
- `docs/plans/validate-lua-long-comments.md` already existed as the planning record (commit
  `d59193b`); this step rewrote it into the landed-record shape of
  `docs/plans/repo-test-harness.md`, keeping the decisions and the plan.json pointer.
- No `.mod` binary is produced: the FCS is a Windows GUI app under Proton and cannot be
  driven headlessly (AGENTS.md rule 2), so the human still builds the `.mod` and the meshes.
- This step touched only the three `.md` files; `./scripts/test.sh` was re-run afterwards and
  printed `4 checks, 4 green` with exit 0 (lupa 2.9 installed, so `test-lua-settings.py`
  ran 19 cases instead of printing `SKIP`).

## Docs step: recording fixture cases 25–32 for the records rules

- Fixtures only, `scripts/validate.sh` untouched: record validation stays "generic + shallow"
  per decision 4 of `docs/plans/beastforge-weaponry-records-and-validator.md`; duplicate
  `string_id` detection and bench `cost`/`research` checks were considered and left out as
  features nobody asked for.
- Eleven fixture files (25, 26, 27a, 27b, 28, 29a, 29b, 30, 31, 32a, 32b), counted as eight
  assertions: 27a/27b, 29a/29b and 32a/32b each share one `check_two`, following 15a/15b,
  18a/18b and 24a/24b, so the suite reads `32 passed, 0 failed` rather than 35.
- `check`'s third argument is an extended regex for `grep -qE`, so the brackets in
  `weapons\[0\]:` and `notes\[0\]` must be escaped; verified by piping a validator line
  through `grep -qE 'weapons\[0\]: missing or empty .name.$'` (matches) and the unescaped
  form (does not match).
- An array of strings inside a records object (`{"notes":["a","b"]}`) stays a violation, not
  a tolerated extra field: fixture 26 pins the existing `notes[0] is not a record object` FAIL,
  so any future loosening is a deliberate change. Its top level is still an object; fixture 25
  (`[{"name":"x","string_id":"y"}]`) is the separate top-level-array case.
- Each new fixture carries only a `records/*.json` (no `.mod`, no Lua, no settings), so the
  verdict can only come from the records rule.
- `scripts/test.sh` now has a fixture suite of its own: cases 33–36 of `scripts/test-validate.sh`
  (this job), closing the follow-up named in `docs/plans/repo-test-harness.md`.
- Case 34 uses a separate `mods/broken/` directory instead of editing the Beastforge settings
  file: editing the real settings file makes three checks red and turns `FAILED:` into a list,
  which weakens the assertion.
- Case 34 counts as two assertions (34a and 34b), so the suite reads `37 passed` for 36 case
  numbers, following the 15a/15b, 18a/18b and 24a/24b precedent.
- `test.sh` is pinned, not changed: a missing check script already reports RED with exit 1
  (pinned by case 35), and `validate.sh` stays cwd-dependent so the existing fixtures keep working.

## Docs step: recording the validate.sh Lua literal fix

- The scanner lives in `validate.sh`'s existing `python3` heredoc rather than adding `lupa` to
  the gate: the gate is stdlib-only by design and CI installs `lupa` best-effort, so a
  `lupa`-based check would need a second code path. Full syntax checking stays in
  `scripts/test-lua-settings.py`, where the dependency is optional.
- A raw newline ends a short Lua string — verified with `lupa` 2.9 (`local s = "a\nb"` gives
  `unfinished string near '"a'`), so the scanner stops at the newline. The older note in
  `docs/plans/validate-lua-long-comments.md` ("Lua allows literal newlines inside `"..."`") is
  wrong and the new plan record says so.
- Exactly one error per file: the scanner returns at the first unfinished literal and the heredoc
  exits before the block count, so a broken quote never also prints `block keywords unbalanced`.
- Fixture cases 37, 38a/38b, 39, the 40a/40b level-0 pair and the 41a/41b raw-newline pair
  (added in review round 3) landed in the same commit(s) as the scanner, so `./scripts/test.sh`
  was never red on the branch.
- The `scripts/test-records.py` bench-mesh check is no longer deliberately out of scope: the 0.11
  job resolves the six Beastforge bench meshes against the Workshop download (id 3282759164).
  The decisions taken there are recorded in "Docs step: recording the bench-mesh fix (0.11)" below.
- The counts in AGENTS.md, README.md and CHANGELOG 0.10 are the ones measured on this branch:
  `42 passed, 0 failed` — 41 case numbers, 42 assertions — because the level-0 long-string case
  (40a/40b) and the raw-newline pair (41a/41b) also landed; the plan's expected 39/40 is
  superseded by the actual run. The 0.11 job measures `44 passed, 0 failed` — 43 case numbers, 44
  assertions — and the README/AGENTS counts now say so.
- This step changed no scripts: `./scripts/test.sh` was re-run afterwards and printed
  `4 checks, 4 green` with exit 0.
- Assertion counting follows the suite's own output: a `check_two` pair prints one `PASS` line, so
  38a/38b, 40a/40b and 41a/41b count as one assertion each, while case 34 is two `check` calls and
  counts as two — hence 41 case numbers, 42 assertions as of 0.10, and 43 / 44 as of 0.11. The
  CHANGELOG 0.9 entry now states it the same way.
- The plan record's lupa block lists five snippets (the four failing files plus the raw-newline
  case), so its wording says "those four snippets, plus the raw-newline case" rather than "the same four".

## Docs step: recording the bench-mesh fix (CHANGELOG 0.11)

- The "deliberately out of scope" assumption above is retired: all twelve bench meshes are now
  checked, and this step changed documentation only — no script, record, settings or Lua file.
- The Workshop id is hardcoded in `WORKSHOP_MODS = {"BBGoatsBeastforge": "3282759164"}` instead of
  searching the ~250 Workshop download folders; the id is already in AGENTS.md, the mod README and
  the changelog, and `find` shows exactly one download holds `BBGoatsBeastforge.mod`.
- The roots are named `KENSHI_GAME_DIR` and `KENSHI_WORKSHOP_DIR` (no precedent in the repo; the
  defaults are the two absolute paths AGENTS.md documents) so the fixtures can point the resolver at
  a temp tree and CI, which has neither Kenshi nor Workshop content, still runs.
- The new fixtures live in `scripts/test-validate.sh` (cases 42, 43a/43b) rather than in a fifth
  check script: case 36 requires every file in `scripts/` to appear in a `run_check` line of
  `test.sh`, so a new script would force edits to `test.sh`, cases 33/34a and four docs.
- The mesh check is skipped when neither the game install nor the Workshop tree exists, so CI stays
  green; the `shortcut:` comment names vendoring the meshes into the mod folder as the upgrade path.
- Counts are the measured ones, not the plan's estimate: 44 `PASS` lines over 43 case numbers (case
  34 prints `PASS 34a` and `PASS 34b`; 15a/15b, 18a/18b, 24a/24b, 27a/27b, 29a/29b, 32a/32b, 38a/38b,
  40a/40b, 41a/41b and 43a/43b each print one `check_two` line), and 39 passed with
  `KENSHIMOD_NO_SELFTEST=1`.
- `mods/beastforge-weaponry/AGENTS.md` was not touched: it does not mention mesh checking.
- No Kenshi, FCS or game Lua runtime was needed: the resolver is stdlib Python and the fixtures are
  shell. The `.mod` binary remains a human step in the FCS (AGENTS.md rule 2).

## Docs step: recording the brief gate (CHANGELOG 0.12)

- Resolved (auto): README.md does not satisfy rule 3 — the rule names AGENTS.md, so the gate
  checks `AGENTS.md` only (`mods/beastforge-weaponry/` has both; only the brief counts).
- Resolved (auto): a zero-byte AGENTS.md is not a brief (case 45b pins `[ ! -s ]`), and no
  minimum length or heading is required — that would be a second rule nobody wrote.
- Resolved (auto): the brief cases go into `scripts/test-validate.sh` (cases 44, 45a/45b) rather
  than a fifth check script, because case 36 requires every file in `scripts/` to appear in a
  `run_check` line of `test.sh`.
- Resolved (auto): `fixture()` writes a one-line brief into every fixture mod dir, so the 44
  older assertions stay green; cases 44 and 45b use plain `mkdir` on purpose, and `RUNNER` is
  reset to `run_validate` before 45a/45b because case 42 leaves it pointing at `run_records`.
- Resolved (auto): counts are the measured ones, not the plan's estimate — `./scripts/test.sh`
  `4 checks, 4 green` exit 0; `./scripts/test-validate.sh` `46 passed, 0 failed` (45 case
  numbers, 46 PASS lines) and `41 passed, 0 failed` with `KENSHIMOD_NO_SELFTEST=1`; the timing
  measured here is ~7 s → ~8 s for `test-validate.sh`, the same order as the plan's ~5 s → ~8 s.
- Resolved (auto): this step changed documentation only — no script, record, settings or `.lua`
  file, and no mod's AGENTS.md brief (the only mod dir already has one, so the gate is green on
  the real repo without writing anything new).
- Resolved (auto): the reproduction of the gap uses the validator as of commit `9795e6f` in a
  throwaway tree (`/tmp/brief-gap`), so nothing in the repo was broken to demonstrate it.
- No Kenshi, FCS or Lua runtime was needed: the gate is bash and coreutils. The
  `beastforge-weaponry.mod` binary and real meshes remain human steps (AGENTS.md rule 2).

## Docs step: recording the crash-is-FAIL fix (CHANGELOG 0.13)

- Resolved (auto): stderr is captured on **both** heredocs (`2>&1` on the Lua and the records
  substitution), not only on the Lua one — the defect is "a check that crashes counts as passing",
  so a crash in either check has to FAIL, and `2>&1` catches every uncaught Python exception, not
  just the `IsADirectoryError`.
- Resolved (auto): the Lua `open()` gets a `try/except OSError` printing `cannot read Lua file: <exc>`
  because the records check already wraps its `open()` and reports `invalid JSON: <exc>`; matching the
  existing pattern is smaller than inventing a second failure channel.
- Resolved (auto): the substitution's exit status is not checked — `2>&1` already captures every
  traceback, so the status adds nothing on real paths.
- Resolved (auto): a missing `python3` is left out of scope — it is a CI setup failure, not a mod
  problem, and pinning it would need a change to the runner.
- Resolved (auto): `find` is not given `-type f` — a directory named `x.lua` is itself a
  mod-structure problem, so reporting it is the root-cause fix; skipping it would hide the bug.
- Resolved (auto): the fixture mod dirs are named `silentlua` (46a/46b) and `silentrecords` (47)
  because the FAIL regexes anchor on the mod name (`^FAIL silentlua: …`).
- Resolved (auto): no fifth check script; the new cases go into `scripts/test-validate.sh`, since
  case 36 pins that every file in `scripts/` appears in a `run_check` line of `test.sh`.
- Resolved (auto): `lupa` is still not required by the gate — `validate.sh` stays bash, coreutils
  and python3 stdlib, as in 0.10 and 0.12.
- Resolved (auto): the changelog version is 0.13 dated 2027-01-01, since the 0.12 entry is dated
  2026-12-31 and this fix landed on 2027-01-01.
- Resolved (auto): the counts quoted are measured on this branch, not the prompt's estimate —
  `./scripts/test.sh` `4 checks, 4 green` exit 0; `./scripts/test-validate.sh` `48 passed, 0 failed`
  (47 case numbers, 48 PASS lines); `43 passed, 0 failed` with `KENSHIMOD_NO_SELFTEST=1`;
  `./scripts/test-records.py` `OK: 8 weapons, 12 benches, 13 settings`; `./scripts/test-lua-settings.py`
  `19 passed, 0 failed`.
- Resolved (auto): this step changed documentation only — no script, record, settings or `.lua` file
  was touched, so the subtask 1 commit (`7a000e4`) is the only code change in the job.
- No Kenshi, FCS or Lua runtime was needed: the gate is bash and coreutils. The
  `beastforge-weaponry.mod` binary and real meshes stay human steps (AGENTS.md rule 2).

## Review round: the settings check was still silent (CHANGELOG 0.13)

- Resolved (auto): the settings loop keeps `grep` instead of becoming a third Python heredoc —
  `grep`'s exit status already distinguishes "bad line" (0), "clean" (1) and "cannot read" (2), so
  `err=$(grep … 2>&1); status=$?` plus one extra `elif` is the smallest fix that reports the crash.
- Resolved (auto): `find "$dir" -name '*settings*.txt'` is not given `-type f`, for the same reason
  the Lua `find` was not: a directory inside a mod tree is itself a structure problem worth reporting.
- Resolved (auto): the FAIL line is `FAIL <name>: <path> cannot read settings file: <grep's reason>`,
  with the `grep: ` prefix stripped from the captured stderr, so the reason does not repeat the path
  twice as much as the raw message would.
- Resolved (auto): the new fixtures are named `silentsettings` (48a) and `readablesettings` (48b)
  because the FAIL regex anchors on the mod name, following `silentlua`/`silentrecords`; 48a also
  holds a `.mod` so the settings rule is the only rule in play, and 48b is the false-positive guard.
- Resolved (auto): status 0 still means "a bad line", status 1 "clean", and only status > 1 reports an
  unreadable file — an empty settings file (grep exits 1) stays OK, as before.
- Resolved (auto): a `chmod 000` settings file was reproduced by hand but not pinned as a fixture,
  because fixtures run under whatever user CI runs as; the directory case is deterministic.
- Resolved (auto): counts are measured on this branch, not carried over from the prompt —
  `./scripts/test.sh` `4 checks, 4 green` exit 0; `./scripts/test-validate.sh` `49 passed, 0 failed`
  (48 case numbers, 49 PASS lines); `44 passed, 0 failed` with `KENSHIMOD_NO_SELFTEST=1`;
  `./scripts/test-records.py` `OK: 8 weapons, 12 benches, 13 settings`; `./scripts/test-lua-settings.py`
  `19 passed, 0 failed`.
- Resolved (auto): this round changed `scripts/validate.sh`, `scripts/test-validate.sh` and the four
  docs, even though the step's file list was docs-only — the review's finding is a code defect and
  fixing it without the fixtures would leave the headline unproven.

## Brief gate reads the brief (fixtures 49a/49b/49c)

- Resolved (auto): only `scripts/validate.sh` and `scripts/test-validate.sh` were touched, per the
  step's file restriction. `AGENTS.md`, `README.md` and the CHANGELOG still quote 48 case numbers /
  49 assertions; the measured state on this branch is 49 case numbers / 51 assertions, and updating
  those counts belongs to the docs step.
- Resolved (auto): `chmod 000` (49b) was reproduced on this machine as an ordinary user (uid 1000,
  `cat` prints "Permission denied"), so the fixture stays as written; it would read successfully if
  fixtures ever ran as root, and the fallback named in the step is a directory-shaped unreadable brief.
  49a is the load-bearing assertion either way.
- Resolved (auto): 49a/49b share one `check_two` line and 49c is its own `check`, so the suite counts
  three assertions over two new case numbers - 51 PASS lines, 49 case numbers, 46 with
  `KENSHIMOD_NO_SELFTEST=1`.
- Resolved (auto): the whitespace test is `grep -q '[^[:space:]]'` on the captured content rather than
  `-s`, so a brief of only spaces and tabs FAILs like a missing one, and an empty brief (45b) keeps
  the same message as before.
## 0.14 docs round (changelog, README, AGENTS.md, mod README, plan note)

- Resolved (auto): a brief of only spaces and tabs counts as missing, and reuses the existing
  "missing a non-empty AGENTS.md brief (AGENTS.md rule 3)" message so cases 44 and 45b stay pinned
  unchanged; rule 3's wording in AGENTS.md itself is not edited.
- Resolved (auto): an unreadable brief reports `FAIL <mod>: <path> cannot read brief: <reason>` —
  0.13's `cannot read <thing> file: <reason>` shape, with cat's `cat: ` prefix stripped so the path
  is not printed twice.
- Resolved (auto): no `-type f` on the `find` calls, same decision as 0.13. The adjacent gap it would
  also close — a directory named `x.mod` passing check 1 — is deliberately deferred to a later job,
  one behaviour change per job.
- Resolved (auto): 49b's `chmod 000` fixture is valid on this machine (fixtures run as uid 1000 and
  `cat` prints "Permission denied"); if a future runner executes fixtures as root, 49b should be
  swapped for a directory-shaped unreadable brief, since 49a is the load-bearing assertion.
- Resolved (auto): the counts written into the changelog, README and AGENTS.md are measured on this
  branch, not carried over from the prompt: `./scripts/test.sh` `4 checks, 4 green` exit 0;
  `./scripts/test-validate.sh` `51 passed, 0 failed` (49 case numbers, 51 assertions);
  `KENSHIMOD_NO_SELFTEST=1` `46 passed, 0 failed`; `test-records.py` `OK: 8 weapons, 12 benches, 13
  settings`; `test-lua-settings.py` `19 passed, 0 failed`.
- Resolved (auto): this step touched only the seven named docs; nothing under `scripts/` was
  modified, so subtask 1's commit stands on its own.

## 0.15 docs round (changelog, README, AGENTS.md, mod README, plan note)

- Resolved (auto): only check 1 gets `-type f`. The settings, Lua and records loops keep matching
  directory-shaped fixtures (cases 46a, 47, 48a) so their own checks still name the directory — the
  0.13/0.14 decision stands, and all 51 pre-existing assertions were re-measured green after the patch.
- Resolved (auto): the FAIL message is reused word for word (`needs a .mod file, scripts/init/*.lua or
  records/*.json`), because fixture 1 already pins it and 0.14 set the precedent of not extending a
  pinned message; naming the impostor directory was rejected.
- Resolved (auto): an empty `.mod` stays valid evidence — fixture 6 pins an empty `spacesettings.mod`,
  and rule 4 only says a mod has a `.mod`; making it non-empty would be a second behaviour change.
- Resolved (auto): unreadable files are still caught by their own checks (`cannot read Lua file`,
  `invalid JSON`, `cannot read settings file`, `cannot read brief`), so `-type f` on check 1 needs no
  readability test — the gate never reads `.mod` content (it is the FCS binary, AGENTS.md rule 2).
- Resolved (auto): the `-type f` terms are parenthesised, otherwise the filter binds only to
  `-name '*.mod'` and the `-path` alternatives stay unfiltered.
- Resolved (auto): the stale docs found while reading this job are deferred, not fixed here:
  `docs/kenshilua-scripting.md`'s "API surface" table names `BindingsReference.md` and friends that
  are not in `docs/`, CHANGELOG 0.3 cites `mods/beastforge-weaponry_settings.txt` while the file is at
  `mods/beastforge-weaponry/beastforge-weaponry_settings.txt`, and
  `docs/plans/validate-records-fixtures.md` still says `test.sh` has no test (closed by 0.9, cases
  33–36). `docs/plans/*` are historical job records, so the stale line stays as its own job wrote it.
- Resolved (auto): an empty `scripts/init/x.lua` as the only evidence still passes check 1 (measured:
  brief + zero-byte `scripts/init/x.lua` prints `OK`, exit 0, and the Lua loop skips it with
  `-size +0`) — recorded as the next job's follow-up in docs/plans/mod-evidence-must-be-a-file.md.
- Resolved (auto): the counts written into the changelog, README and AGENTS.md were measured on this
  branch, not copied from the prompt: `./scripts/test.sh` `4 checks, 4 green` exit 0;
  `./scripts/test-validate.sh` `52 passed, 0 failed` (50 case numbers, 52 assertions);
  `KENSHIMOD_NO_SELFTEST=1` `47 passed, 0 failed`; `test-records.py` `OK: 8 weapons, 12 benches, 13
  settings`; `test-lua-settings.py` `19 passed, 0 failed` (lupa installed) — matching the prompt's
  50/52 and 46→47 figures.
- Resolved (auto): this step touched only the seven named docs; nothing under `scripts/` was modified,
  so subtask 1's commit (`5fac90c`) is the only code change in the job.
- No Kenshi, FCS or Lua runtime was needed: the gate is bash and coreutils. The
  `beastforge-weaponry.mod` binary and real meshes stay human steps (AGENTS.md rule 2).
