# result — `scripts/test.sh` runs every repo check; CI runs it on push/PR

This merge carries two subtasks. Files changed by the test-harness subtask
(only the two the step named):

- `scripts/test.sh` (new, 755 like the other scripts in `scripts/`)
- `.github/workflows/tests.yml` (new)

The sibling subtask on this branch (commit 08cd012) changed `scripts/validate.sh`
and `scripts/test-validate.sh` so that a missing or empty `mods/` reports OK.
Nothing else was touched by either subtask: `scripts/test-records.py`,
`scripts/test-lua-settings.py`, `mods/**` and the docs are unchanged.

## What was reproduced before writing anything

The report is correct: from `/tmp` (a directory with no `mods/`), three of the
four checks fail. (The `validate.sh` failure was fixed afterwards by the sibling
subtask's `shopt -s nullglob`; the two Python checks still fail from any cwd
that is not the repo root.)

```
$ cd /tmp
$ bash <repo>/scripts/validate.sh
FAIL *: needs a .mod file, scripts/init/*.lua or records/*.json
exit=1

$ python3 <repo>/scripts/test-records.py
Traceback (most recent call last):
  File "<repo>/scripts/test-records.py", line 51, in <module>
    with open(f"{MOD}/records/weapons.json") as f:
FileNotFoundError: [Errno 2] No such file or directory: 'mods/beastforge-weaponry/records/weapons.json'
exit=1

$ python3 <repo>/scripts/test-lua-settings.py
Traceback (most recent call last):
  File "<repo>/scripts/test-lua-settings.py", line 87, in <module>
    with open(SCRIPT) as fh:
FileNotFoundError: [Errno 2] No such file or directory: 'mods/beastforge-weaponry/scripts/init/beastforge-weaponry.lua'
exit=1

$ <repo>/scripts/test-validate.sh | tail -2
21 passed, 0 failed
exit=0
```

`test-validate.sh` is the only one that works from any cwd, because it resolves
`SCRIPT_DIR=$(cd "$(dirname "$0")" && pwd)` and calls `validate.sh` by absolute
path. So `scripts/test.sh` does the same thing once, at the top: it cd's to the
repo root and then calls every check with a relative path. `validate.sh` was
left cwd-dependent on purpose — `test-validate.sh` runs it with cwd inside each
fixture temp dir and all 21 fixtures depend on that.

## `scripts/test.sh`

```bash
#!/usr/bin/env bash
# Run every repo check with one command.
#
# Order: validate.sh first (it is the AGENTS.md rule-4 gate), then its fixture
# tests, then the records check and the Beastforge settings-reader test.
# validate.sh is not cwd-independent by design — test-validate.sh runs it with
# cwd inside each fixture temp dir — so this script cd's to the repo root and
# calls everything with relative paths, which makes it work from any cwd.
# A failing check does not stop the run: every problem shows up in one pass.
set -u

cd "$(dirname "$0")/.."

checks=0
green=0
failed=""

run_check() {
  script="$1"
  echo "== $script"
  "$script"
  code=$?
  checks=$((checks + 1))
  if [ "$code" -eq 0 ]; then
    green=$((green + 1))
    echo "GREEN $script"
  else
    failed="$failed $script"
    echo "RED $script (exit $code)"
  fi
}

run_check ./scripts/validate.sh
run_check ./scripts/test-validate.sh
run_check ./scripts/test-records.py
run_check ./scripts/test-lua-settings.py

echo "-----"
echo "$checks checks, $green green"
if [ "$green" -ne "$checks" ]; then
  echo "FAILED:$failed"
  exit 1
fi
exit 0
```

```
$ chmod +x scripts/test.sh
$ ls -l scripts/
755  test-lua-settings.py
755  test-records.py
755  test-validate.sh
755  test.sh
755  validate.sh
```

## Verification, run on the merged branch

### 1. From the repo root — 4 checks, 4 green, exit 0

```
$ ./scripts/test.sh
== ./scripts/validate.sh
OK
GREEN ./scripts/validate.sh
== ./scripts/test-validate.sh
PASS 1
PASS 2
PASS 3
PASS 4
PASS 5
PASS 6
PASS 7
PASS 8
PASS 9
PASS 10
PASS 11
PASS 12
PASS 13
PASS 14
PASS 15a + 15b
PASS 16
PASS 17
PASS 18a + 18b
PASS 19
PASS 20
PASS 21
-----
21 passed, 0 failed
GREEN ./scripts/test-validate.sh
== ./scripts/test-records.py
OK: 8 weapons, 12 benches, 13 settings
GREEN ./scripts/test-records.py
== ./scripts/test-lua-settings.py
PASS key parity: every settings key is reported
PASS key parity: no reported key is missing from the settings file
PASS report shows ENABLE_LEVIATHAN=0
PASS report shows STANDALONE_MODE=1
PASS report shows clamped DAMAGE_SCALE=2.0
PASS report shows clamped MIN_SMITHING_SKILL=80
PASS bad flag warning keeps the value already in config
PASS UtilityT fallback reports ENABLE_GARRU=0
PASS UtilityT fallback reports the mod folder path
PASS missing settings file warns and uses defaults
PASS LOG_FILE="" writes no report file, not even one named ""
PASS LOG_FILE="" logs no startup-report line
PASS LOG_FILE="custom-report.txt" writes mods/beastforge-weaponry/custom-report.txt, not a file named "custom-report.txt"
PASS LOG_FILE="custom-report.txt" logs the report path
PASS quoted numeric DAMAGE_SCALE="1.5" is parsed as 1.5
PASS inline comment warns that the value is not a number
PASS inline comment keeps the DAMAGE_SCALE default in the report
PASS non-numeric flag warns and keeps the default
PASS ENABLE_GARRU=yes still reports the kept value
-----
19 passed, 0 failed
GREEN ./scripts/test-lua-settings.py
-----
4 checks, 4 green
exit=0
```

### 2. From `/tmp` — same result, exit 0 (proves the cd handling)

```
$ cd /tmp
$ /home/morenoschuenemann/Projects/machinist-workspace/.machinist/runner2/work/run_383ab690fa60e3491a8ed23e/workspace/scripts/test.sh | tail -4
-----
19 passed, 0 failed
GREEN ./scripts/test-lua-settings.py
-----
4 checks, 4 green
exit=0        (captured with ${PIPESTATUS[0]}; the whole output is identical to run 1)
```

Without the `cd`, `test-records.py` and `test-lua-settings.py` would fail here
with the `FileNotFoundError`s shown above; they do not.

### 3. It reports failure — copy the repo, break a mod, run it there

```
$ TMP=$(mktemp -d)                                  # /tmp/tmp.AeEYRh0Kh1
$ cp -r <repo>/mods <repo>/scripts "$TMP"
$ mkdir -p "$TMP/mods/broken"
$ printf '' > "$TMP/mods/broken/broken.mod"
$ printf 'DAMAGE_SCALE=1.5 # inline comment\n' > "$TMP/mods/broken/settings.txt"
$ cd "$TMP" && ./scripts/test.sh
== ./scripts/validate.sh
FAIL broken: mods/broken/settings.txt has lines that are not KEY=value or # comments
RED ./scripts/validate.sh (exit 1)
== ./scripts/test-validate.sh
PASS 1
...
PASS 21
-----
21 passed, 0 failed
GREEN ./scripts/test-validate.sh
== ./scripts/test-records.py
OK: 8 weapons, 12 benches, 13 settings
GREEN ./scripts/test-records.py
== ./scripts/test-lua-settings.py
PASS key parity: every settings key is reported
...
PASS ENABLE_GARRU=yes still reports the kept value
-----
19 passed, 0 failed
GREEN ./scripts/test-lua-settings.py
-----
4 checks, 3 green
FAILED: ./scripts/validate.sh
exit=1
```

The run continued past the failure (all four checks ran), the summary names the
failing script, and the exit code is 1.

### 4. The four checks still pass individually, unchanged

```
$ ./scripts/validate.sh
OK
exit=0

$ ./scripts/test-validate.sh | tail -2
21 passed, 0 failed
exit=0

$ ./scripts/test-records.py
OK: 8 weapons, 12 benches, 13 settings
exit=0

$ ./scripts/test-lua-settings.py | tail -2
19 passed, 0 failed
exit=0        (lupa 2.9 is installed on this machine)
```

Also checked the CI assumption that a missing `lupa` does not fail the run, by
shadowing the import with a module that raises `ImportError`:

```
$ D=$(mktemp -d); printf 'raise ImportError("no lupa in this environment")\n' > "$D/lupa.py"
$ PYTHONPATH=$D python3 scripts/test-lua-settings.py
SKIP: lupa is not installed (pip install lupa)
exit=0
```

## `.github/workflows/tests.yml`

```yaml
name: tests

on: [push, pull_request]

jobs:
  tests:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4

      # test-lua-settings.py prints SKIP and exits 0 when lupa is missing, so
      # this install is best-effort: CI still passes if lupa cannot be built.
      - name: install lupa (optional, for the Lua settings test)
        run: pip install lupa
        continue-on-error: true

      - name: run every repo check
        run: ./scripts/test.sh
```

The file parses (`python3 -c "import yaml; yaml.safe_load(open('.github/workflows/tests.yml'))"`
loads a job with the three steps; note YAML 1.1 reads `on:` as the boolean key
`true`, which is the usual quirk every Actions file has). No build step, no
dependencies beyond `python3` stdlib and `lupa`.

## Merge resolution

`assumptions.md` and `result.md` were the only conflicted files. The two sides
disagreed only in report snapshots: the harness side was written before fixtures
20–21 existed and before the `nullglob` fix, so it quoted "19 passed" and a
`validate.sh` that fails from `/tmp`. Both intents are kept: the sibling's
nullglob/empty-`mods/` bullets and its verification section are in
`assumptions.md`, and this report is updated to the merged state (21 fixtures,
`validate.sh` OK from `/tmp`). No behaviour from either side was dropped.

## What still needs a human (AGENTS.md rule 2)

This change adds no mod content, so nothing here produces a binary `.mod`. The
`beastforge-weaponry.mod` binary still has to be created by a human in the FCS
(Windows GUI under Proton); there is no headless way to do it, and no Kenshi
install or KenshiLua was used in this job. The `test-lua-settings.py` result
above ran the init script in lupa, which is a real Lua 5.x runtime but not the
game's LuaJIT under KenshiLua, so in-game behaviour is still unverified.

## Not checked

- The workflow was never run in GitHub Actions (no push), so the `pip install
  lupa` step's real CI behaviour is untested here; only the SKIP path is proven.
- `scripts/test.sh` is not covered by a fixture test; it is a thin wrapper and is
  exercised by the four runs above.

## Step: fix validate.sh Lua tokeniser for level-N long comments/strings (fixtures 22-24)

**Chosen step:** the validator false-FAIL. `scripts/validate.sh` stripped only level-0
Lua comments/strings (`--[[...]]` and `[[...]]`), so a valid mod script using
`--[==[ ... ]==]` or `[=[ ... ]=]` was rejected.

Reproduced before editing, exactly as reported:

```sh
mkdir -p /tmp/reprobug/mods/m/scripts/init
printf '' > /tmp/reprobug/mods/m/m.mod
printf -- '--[==[ line one\nline two with an end\n]==]\nif a then print(1) end\n' \
  > /tmp/reprobug/mods/m/scripts/init/x.lua
cd /tmp/reprobug && bash <repo>/scripts/validate.sh
# FAIL m: mods/m/scripts/init/x.lua block keywords unbalanced (opens=1 ends=2)   exit 1
printf 'local s = [=[ an end here ]=]\nprint(s)\n' > /tmp/reprobug/mods/m/scripts/init/x.lua
bash <repo>/scripts/validate.sh
# FAIL m: mods/m/scripts/init/x.lua block keywords unbalanced (opens=0 ends=1)   exit 1
```

**Red state** — fixtures 22-24 added, validate.sh untouched (`./scripts/test-validate.sh`,
exit 1; the 21 old cases still pass):

```
PASS 1
PASS 2
PASS 3
PASS 4
PASS 5
PASS 6
PASS 7
PASS 8
PASS 9
PASS 10
PASS 11
PASS 12
PASS 13
PASS 14
PASS 15a + 15b
PASS 16
PASS 17
PASS 18a + 18b
PASS 19
PASS 20
PASS 21
FAIL 22: expected exit 0 matching /^OK$/, got exit 1: FAIL longcommentlevel1: mods/longcommentlevel1/scripts/init/x.lua block keywords unbalanced (opens=1 ends=2)
FAIL 23: expected exit 0 matching /^OK$/, got exit 1: FAIL longstringlevel1: mods/longstringlevel1/scripts/init/x.lua block keywords unbalanced (opens=0 ends=1)
PASS 24a + 24b
-----
22 passed, 2 failed
```

(24a/24b already pass in the red state: the old regex reads the whole `--[==[ ... ]==]`
line as a line comment, so it never sees the inner `end` — they pin that a genuinely
missing `end` is still caught, which is why the pair is kept.)

**Green state** after the one-line regex fix: `./scripts/test-validate.sh` prints
`24 passed, 0 failed` (check_two counts the 24a/24b pair as one check) and
`./scripts/test.sh` prints `4 checks, 4 green` and exits 0. `test-lua-settings.py`
ran in lupa here (19 passed), not SKIP.

Only the SKIP regex and its `shortcut:` comment were touched; the settings grammar,
records schema and stack-based do/for pairing are unchanged and the 21 old fixtures
still pass.

**Assumptions for this step**
- "Unterminated quote" is the remaining known limit of regex stripping, as the new
  shortcut comment says; a real Lua lexer (lupa or a tokenising parser) is the upgrade
  path.
- Fixtures get a dummy empty `.mod` so OK/FAIL can only come from the Lua check, like
  cases 6/9/19.
- No binary `.mod` is produced by this job: the FCS is a Windows GUI app and there is
  no Lua interpreter on this machine (AGENTS.md rule 2). This step adds no mod content
  at all, only validator fixtures.

## Step: document the records fixtures (cases 25–32) added on this branch

**Chosen step:** subtask 2 of `validate-records-fixtures` — write up the fixture cases 25–32
that subtask 1 already landed (commit `f2a73ca`). It is the logical next one because
`docs/plans/validate-lua-long-comments.md` names it as the deferred follow-up: "Records-schema
fixtures were left out. `validate.sh` also checks `records/*.json` (scrap-count types, empty
arrays, non-object top level) with no fixtures pinning those rules. That is a separate,
unrelated gap ... It stays a follow-up." Everything else still outstanding is human-only
(AGENTS.md rule 2), so this is the only agent-doable item left in that plan.

**Files changed by this step** (docs only; `scripts/**`, `mods/**`, `.github/**` and
`docs/plans/**` untouched):

- `CHANGELOG-beastforge-weaponry.md` — new `## 0.8` entry at the top
- `AGENTS.md` — the `test-validate.sh` sentence now names the record rules pinned
- `assumptions.md` — new "Docs step: recording fixture cases 25–32" section
- `result.md` — this section

**Verification, run on this branch before writing.** `./scripts/test-validate.sh`:

```
$ ./scripts/test-validate.sh | tail -3
PASS 31
PASS 32a + 32b
-----
32 passed, 0 failed
exit=0
```

and the gap the fixtures close, reproduced by hand in a throwaway `mods/` tree with cwd inside
it (`bash <repo>/scripts/validate.sh`, exit 1 — all eleven fixture dirs in one tree, so
`validate.sh` prints only these nine FAILs and never `OK`; a tree with just the two valid
fixtures prints `OK` and exits 0):

```
FAIL boolcount: mods/boolcount/records/x.json: weapons[0]: 'scrap_count' must be an integer >= 1
FAIL emptyname: mods/emptyname/records/x.json: weapons[0]: missing or empty 'name'
FAIL emptyweapons: mods/emptyweapons/records/x.json: no non-empty array of record objects
FAIL noscrap: mods/noscrap/records/x.json: weapons[0]: missing or empty 'scrap'
FAIL strarray: mods/strarray/records/x.json: notes[0] is not a record object
FAIL strcutmult: mods/strcutmult/records/x.json: weapons[0]: missing or non-numeric 'cut_mult'
FAIL toparray: mods/toparray/records/x.json: top level must be an object of record arrays
FAIL wsstringid: mods/wsstringid/records/x.json: weapons[0]: missing or empty 'string_id'
FAIL zerocount: mods/zerocount/records/x.json: weapons[0]: 'scrap_count' must be an integer >= 1
exit=1
```

**Final gate, re-run after the edits:**

```
$ ./scripts/test.sh
== ./scripts/validate.sh
OK
GREEN ./scripts/validate.sh
== ./scripts/test-validate.sh
PASS 1
...
PASS 32a + 32b
-----
32 passed, 0 failed
GREEN ./scripts/test-validate.sh
== ./scripts/test-records.py
OK: 8 weapons, 12 benches, 13 settings
GREEN ./scripts/test-records.py
== ./scripts/test-lua-settings.py
...
19 passed, 0 failed
GREEN ./scripts/test-lua-settings.py
-----
4 checks, 4 green
exit=0
```

**No Kenshi, FCS or Lua runtime was used by this job.** It changed four markdown files; the
only code executed is bash and python3 running the repo's own checks, plus `lupa` inside
`test-lua-settings.py` (a Lua 5.x runtime, not the game's LuaJIT under KenshiLua).

## Human-only follow-ups, unchanged

- Build `beastforge-weaponry.mod` in the FCS (AGENTS.md rule 2 — the FCS is a Windows GUI app
  under Proton and cannot be driven headlessly).
- Replace the vanilla placeholder meshes in `records/weapons.json` and `records/benches.json`
  with real Beastforge art.
