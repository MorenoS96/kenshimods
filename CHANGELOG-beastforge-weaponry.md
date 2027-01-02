# Changelog — Beastforge Weaponry

## 0.15 — a directory named x.mod is no longer mod evidence (2027-01-02)

Repo-wide harness changes are recorded here because this is the repo's only changelog
(precedent: the 0.6, 0.9, 0.10, 0.11, 0.12, 0.13 and 0.14 entries).

- **The gap**: check 1 of `scripts/validate.sh`'s `for dir in mods/*/` loop decides whether a mod
  directory has *any* evidence at all, and it matched by name alone:

  ```sh
  if ! find "$dir" -name '*.mod' -o -path '*/scripts/init/*.lua' -o -path '*/records/*.json' | grep -q .; then
    echo "FAIL $name: needs a .mod file, scripts/init/*.lua or records/*.json"; fail=1
  fi
  ```

  `find -name '*.mod'` has no `-type` filter, so it matches a **directory** named `x.mod`. A mod
  directory holding nothing but a folder called `x.mod` therefore passed AGENTS.md rule 4's evidence
  check. Reproduced on this machine against the gate as of commit `9df65b0` (the HEAD before this
  fix), in a throwaway tree (`/tmp/modgap50/tree`) whose only mod dir is `mods/dirmodonly/` with an
  `AGENTS.md` brief and a **directory** named `x.mod`:

  ```
  $ cd /tmp/modgap50/tree && bash pre-0.15-validate.sh
  OK
  exit=0
  ```

- **Red first**: cases 50a/50b were written into `scripts/test-validate.sh` before the patch and run
  against the unpatched gate in a copy of the branch (`/tmp/redrepo50`) with `scripts/validate.sh`
  checked out at `9df65b0`:

  ```
  FAIL 50a/50b: got 0/OK and 0/OK
  -----
  48 passed, 4 failed          # exit 1; 33, 34a and 34b are the usual test.sh collateral
  ```

  Only 50a is genuinely red. 50b — a real `scripts/init/x.lua` next to the same decoy directory —
  already passed unpatched, which is the point: it is the false-positive guard proving a genuine
  `.lua` still counts after the change.

- **The fix**, one line (parentheses are load-bearing: without them `-type f` binds only to the first
  term):

  ```sh
  # The evidence must be a FILE: find -name '*.mod' matches a directory named x.mod.
  if ! find "$dir" -type f \( -name '*.mod' -o -path '*/scripts/init/*.lua' -o -path '*/records/*.json' \) | grep -q .; then
  ```

  The FAIL message is unchanged word for word, so fixture 1's assertion stays pinned as it is.
  Only check 1 gets `-type f`. The settings, Lua and records loops deliberately keep matching
  directory-shaped fixtures (cases 46a, 47, 48a) so their own checks still report `cannot read
  settings file`, `cannot read Lua file` and `invalid JSON` — the decision recorded in 0.13 and 0.14
  stands, and an empty `.mod` is still valid evidence (fixture 6).

- **What was pinned** (one `check_two` line for the pair):
  - 50a `dirmodonly`: an `AGENTS.md` brief plus a **directory** named `x.mod` and nothing else → exit
    1, `^FAIL dirmodonly: needs a \.mod file, scripts/init/\*\.lua or records/\*\.json$`.
  - 50b `dirdecoy`: brief plus a balanced `scripts/init/x.lua` **and** the decoy directory → exit 0,
    `OK`.

  The same throwaway tree, run through the patched gate, reports:

  ```
  FAIL dirmodonly: needs a .mod file, scripts/init/*.lua or records/*.json
  exit=1
  ```

  and the real repo's mod directory still prints `OK`, exit 0.

- **Verification, run on this branch**: `./scripts/test.sh` → `4 checks, 4 green`, exit 0;
  `./scripts/test-validate.sh` → `52 passed, 0 failed`, exit 0 — 50 case numbers, 52 assertions
  (case 34 still prints `PASS 34a` and `PASS 34b` as two `check` calls; 15a/15b, 18a/18b, 24a/24b,
  27a/27b, 29a/29b, 32a/32b, 38a/38b, 40a/40b, 41a/41b, 43a/43b, 45a/45b, 46a/46b, 48a/48b, 49a/49b
  and now 50a/50b each print one `check_two` line), up from 49 case numbers / 51 assertions in 0.14.
  `KENSHIMOD_NO_SELFTEST=1 ./scripts/test-validate.sh` prints `47 passed, 0 failed` (was 46).
  `./scripts/test-records.py` prints `OK: 8 weapons, 12 benches, 13 settings` and
  `./scripts/test-lua-settings.py` prints `19 passed, 0 failed` (lupa present on this machine).
  Suite time measured three runs here: 9.22 s / 8.68 s / 8.34 s for `test-validate.sh`, and
  `./scripts/test.sh` timed 8.58 s — the one extra fixture run (50a/50b) is within the noise of
  0.14's 8.78 s / 9.26 s / 9.27 s.
- See [docs/plans/mod-evidence-must-be-a-file.md](docs/plans/mod-evidence-must-be-a-file.md).
- **Still TODO, by a human** (unchanged from 0.10): the `beastforge-weaponry.mod` binary in the FCS,
  and real Beastforge meshes — the records still use vanilla placeholder meshes.

## 0.14 — the brief gate now reads the brief (2027-01-01)

Repo-wide harness changes are recorded here because this is the repo's only changelog
(precedent: the 0.6, 0.9, 0.10, 0.11, 0.12 and 0.13 entries).

- **The gap**: after 0.13 closed the silent-crash shape in the Lua, records and settings checks,
  the rule-3 brief check still trusted bytes-on-disk without opening them:

  ```sh
  if [ ! -s "$dir"AGENTS.md ]; then
    echo "FAIL $name: missing a non-empty AGENTS.md brief (AGENTS.md rule 3)"; fail=1
  fi
  ```

  `-s` is true for a **directory** named `AGENTS.md`, true for a file holding only whitespace, and
  it never opens the file, so a brief that cannot be read (`chmod 000`) is never even noticed.
  AGENTS.md rule 3 asks for "a brief describing the idea", so readable text is the requirement,
  not bytes. Reproduced on this machine against the gate as of commit `ff92125`, in a throwaway
  tree (`/tmp/briefgap2/tree`) with three mod dirs, each holding a `.mod`: `dirbrief` with
  `AGENTS.md` as a directory, `ws` with six bytes of spaces and tabs, `perm` with real text and
  `chmod 000`:

  ```
  $ cd /tmp/briefgap2/tree && bash /tmp/briefgap2/pre-validate.sh
  OK
  exit=0
  ```

  All three mod dirs printed `OK`, and `cat` on the third one says `Permission denied` — the gate
  never looked.

- **Red first**: cases 49a/49b and 49c were written into `scripts/test-validate.sh` before the fix.
  Re-measured here by copying the branch to `/tmp/redproof49b` and checking out `scripts/validate.sh`
  at `ff92125` inside that copy, so the new cases run against the unpatched gate:

  ```
  FAIL 49a/49b: got 0/OK and 0/OK
  FAIL 49c: expected exit 1 matching /^FAIL blankbrief: missing a non-empty AGENTS.md brief \(AGENTS.md rule 3\)$/, got exit 0: OK
  -----
  46 passed, 5 failed          # exit 1; 33, 34a and 34b red for the same collateral reason as above
  ```

- **The fix**, the same read-the-file shape the settings loop already uses (cases 48a/48b):

  ```sh
  brief="${dir}AGENTS.md"
  if [ ! -e "$brief" ]; then
    echo "FAIL $name: missing a non-empty AGENTS.md brief (AGENTS.md rule 3)"; fail=1
  else
    err=$(cat "$brief" 2>&1); status=$?
    if [ "$status" -gt 0 ]; then
      echo "FAIL $name: $brief cannot read brief: ${err#cat: }"; fail=1
    elif ! printf '%s' "$err" | grep -q '[^[:space:]]'; then
      echo "FAIL $name: missing a non-empty AGENTS.md brief (AGENTS.md rule 3)"; fail=1
    fi
  fi
  ```

  A missing brief keeps the rule-3 message 44 and 45b already pinned; an unreadable one gets a new
  `cannot read brief: <reason>` line in 0.13's wording, with cat's `cat: ` prefix stripped so the
  path is not printed twice. `find` was again deliberately **not** given `-type f`: a directory in
  a mod tree is itself a structure problem worth reporting, which is the reasoning the 0.13 entry
  records for the Lua and settings checks.

- **What was pinned**:
  - 49a/49b (one `check_two`): 49a, a **directory** named `mods/dirbrief/AGENTS.md` next to a `.mod`,
    FAILs with `cannot read brief: … Is a directory`; 49b, a real text brief with `chmod 000`, FAILs
    with `cannot read brief: … Permission denied`.
  - 49c: `mods/blankbrief/AGENTS.md` containing only spaces and tabs FAILs with the rule-3 message —
    the false-positive guard that keeps 45a's one-line brief an `OK`.

  After the fix, the same throwaway tree reports:

  ```
  FAIL dirbrief: mods/dirbrief/AGENTS.md cannot read brief: mods/dirbrief/AGENTS.md: Is a directory
  FAIL perm: mods/perm/AGENTS.md cannot read brief: mods/perm/AGENTS.md: Permission denied
  FAIL ws: missing a non-empty AGENTS.md brief (AGENTS.md rule 3)
  exit=1
  ```

  and the real repo's mod directory still prints `OK`, exit 0.

- **Verification, run on this branch**: `./scripts/test.sh` → `4 checks, 4 green`, exit 0;
  `./scripts/test-validate.sh` → `51 passed, 0 failed`, exit 0 — 49 case numbers, 51 assertions
  (case 34 still prints `PASS 34a` and `PASS 34b` as two `check` calls; 15a/15b, 18a/18b, 24a/24b,
  27a/27b, 29a/29b, 32a/32b, 38a/38b, 40a/40b, 41a/41b, 43a/43b, 45a/45b, 46a/46b, 48a/48b and now
  49a/49b each print one `check_two` line), up from 48 case numbers / 49 assertions in 0.13.
  `KENSHIMOD_NO_SELFTEST=1 ./scripts/test-validate.sh` prints `46 passed, 0 failed` (was 44).
  `./scripts/test-records.py` prints `OK: 8 weapons, 12 benches, 13 settings` and
  `./scripts/test-lua-settings.py` prints `19 passed, 0 failed` (lupa present on this machine).
  Suite time measured three runs here: 8.78 s / 9.26 s / 9.27 s, against 8.31 s / 8.31 s / 8.33 s in
  0.13 — the two extra `validate.sh` fixture runs (49a/49b, 49c) cost about a second; `./scripts/test.sh`
  timed 9.43 s on the same machine.
- See [docs/plans/brief-gate-reads-the-brief.md](docs/plans/brief-gate-reads-the-brief.md).
- **Still TODO, by a human** (unchanged from 0.10): the `beastforge-weaponry.mod` binary in the FCS,
  and real Beastforge meshes — the records still use vanilla placeholder meshes.

## 0.13 — validate.sh no longer reports OK when one of its own checks crashes (2027-01-01)

Repo-wide harness changes are recorded here because this is the repo's only changelog
(precedent: the 0.6, 0.9, 0.10, 0.11 and 0.12 entries).

- **The gap**: two of `scripts/validate.sh`'s checks run a Python heredoc and keep only its
  **stdout**:

  ```sh
  err=$(python3 - "$lua" <<'PY'
  import re, sys
  src = open(sys.argv[1], encoding="utf-8", errors="replace").read()
  ...
  PY
  )
  if [ -n "$err" ]; then echo "FAIL $name: $lua $err"; fail=1; fi
  ```

  If the check itself crashes, the traceback goes to stderr — unseen — `err` stays empty, and the
  gate prints `OK` with exit 0. Reproduced on this machine against the gate as of commit `2c3afb3`,
  in a throwaway tree whose only mod dir has a brief and a **directory** named
  `mods/silentlua/scripts/init/x.lua` (`find -name '*.lua' -size +0` matches directories too):

  ```
  $ cd /tmp/crashgap/tree && bash /tmp/crashgap/pre-fix-validate.sh
  Traceback (most recent call last):
    File "<stdin>", line 3, in <module>
  IsADirectoryError: [Errno 21] Is a directory: 'mods/silentlua/scripts/init/x.lua'
  OK
  exit=0
  ```

  `chmod 000` on a genuinely unbalanced `x.lua` is the same shape, and it hides a real syntax error:

  ```
  Traceback (most recent call last):
    File "<stdin>", line 3, in <module>
  PermissionError: [Errno 13] Permission denied: 'mods/perm/scripts/init/x.lua'
  OK
  exit=0
  ```

  The `records/*.json` check in the same script already reports its own failures because it wraps
  `open()` in `try/except`; the Lua check did not, and neither heredoc captured stderr.

- **Red first**: cases 46a/46b and 47 were written into `scripts/test-validate.sh` before the fix.
  Re-measured here by copying the branch to `/tmp/redproof` and checking out `scripts/validate.sh`
  at `2c3afb3` inside that copy, so the new cases run against the unpatched gate:

  ```
  FAIL 46a/46b: got 0/OK and 0/OK
  -----
  44 passed, 4 failed
  ```

  (33, 34a and 34b were red in the same run for the collateral reason the 0.12 entry recorded: they
  feed a copy of this repo through `test.sh`, whose inner suite now contains the red case. Case 47
  was green straight away — the records path already behaved — and is pinned so the two checks stay
  symmetric.)

- **The fix**, three lines in `scripts/validate.sh`:
  - `2>&1` on both `err=$(python3 - … <<'PY'` substitutions, so any traceback becomes a FAIL line
    instead of disappearing;
  - `try: src = open(...) except OSError as exc: print("cannot read Lua file: %s" % exc); sys.exit(1)`
    around the Lua `open()`, mirroring the records check's `invalid JSON: …`, so the FAIL line names
    the file and the reason in the script's own voice rather than a traceback;
  - deliberately **not** `find … -type f`: a directory named `x.lua` is itself a mod-structure
    problem, and skipping it silently would hide the bug instead of reporting it.

- **The settings check was still silent — found in review, fixed in this round.** Its third check is
  not a heredoc but a `grep`, and it had the same defect in a different form:

  ```sh
  if grep -vE '^[[:space:]]*(#.*|[A-Za-z0-9_]+[[:space:]]*=[[:space:]]*[^#]*)$|^[[:space:]]*$' "$f" >/dev/null; then
    echo "FAIL $name: $f has lines that are not KEY=value or # comments"; fail=1
  fi
  ```

  `grep` exits 0 when it finds a bad line, 1 when every line is clean, and **2 when the path cannot
  be read** — the `if` only ever acts on 0, so grep's error went to stderr and the mod still printed
  `OK`. Run against the gate as of commit `cc99fe3` in a throwaway tree (`/tmp/setgap/tree`) holding a
  `chmod 000` `mods/permsettings/settings.txt` and a **directory** named `mods/dirsettings/settings.txt`,
  each mod dir with a brief and a `.mod`:

  ```
  grep: mods/dirsettings/settings.txt: Is a directory
  grep: mods/permsettings/settings.txt: Permission denied
  OK
  exit=0
  ```

  Cases 48a/48b were written into `scripts/test-validate.sh` first and run against that unpatched
  settings loop (branch copy in `/tmp/redproof48`, `scripts/validate.sh` checked out at the previous
  commit):

  ```
  FAIL 48a/48b: got 0/OK and 0/OK
  -----
  45 passed, 4 failed          # exit 1; 33, 34a and 34b red for the same collateral reason as above
  ```

  The fix is the same shape as the Lua fix, not a new check: the loop keeps grep's stderr in `err`
  and its status in `status`; status 0 still means "a bad line", status > 1 prints
  `FAIL <name>: <path> cannot read settings file: <grep's reason>`. `find` was again deliberately not
  given `-type f` — a directory in the mod tree is a structure problem worth reporting, which is the
  reasoning the Lua fix used. After the fix the same tree reports:

  ```
  FAIL dirsettings: mods/dirsettings/settings.txt cannot read settings file: mods/dirsettings/settings.txt: Is a directory
  FAIL permsettings: mods/permsettings/settings.txt cannot read settings file: mods/permsettings/settings.txt: Permission denied
  exit=1
  ```

- **What was pinned**:
  - 46a/46b (one `check_two`): 46a, a directory named `mods/silentlua/scripts/init/x.lua`, FAILs with
    `cannot read Lua file`; 46b, an ordinary readable, balanced `.lua`, still prints `OK` — the
    false-positive guard.
  - 47: `mods/silentrecords/records/x.json` as a directory FAILs with `invalid JSON: … Is a directory`.
  - 48a/48b (one `check_two`): 48a, a directory named `mods/silentsettings/settings.txt` next to a
    `.mod`, so the settings rule is the only rule in play, FAILs with `cannot read settings file`;
    48b, an ordinary readable settings file of `KEY = value`, `#` comments and blank lines, still
    prints `OK`.

  After the fix, the same throwaway tree reports:

  ```
  FAIL silentlua: mods/silentlua/scripts/init/x.lua cannot read Lua file: [Errno 21] Is a directory: 'mods/silentlua/scripts/init/x.lua'
  FAIL perm2: mods/perm2/scripts/init/x.lua cannot read Lua file: [Errno 13] Permission denied: 'mods/perm2/scripts/init/x.lua'
  exit=1
  ```

  and a genuinely unbalanced file still FAILs on its own terms:
  `FAIL unbal: mods/unbal/scripts/init/x.lua block keywords unbalanced (opens=1 ends=0)`.

- **Verification, run on this branch**: `./scripts/test.sh` → `4 checks, 4 green`, exit 0;
  `./scripts/test-validate.sh` → `49 passed, 0 failed`, exit 0 — 48 case numbers, 49 assertions
  (case 34 still prints `PASS 34a` and `PASS 34b` as two `check` calls; the 15a/15b, 18a/18b,
  24a/24b, 27a/27b, 29a/29b, 32a/32b, 38a/38b, 40a/40b, 41a/41b, 43a/43b, 45a/45b, 46a/46b and
  48a/48b pairs each print one `check_two` line), up from 45/46 in 0.12. `KENSHIMOD_NO_SELFTEST=1
  ./scripts/test-validate.sh` prints `44 passed, 0 failed` (was 41). `./scripts/test-records.py`
  prints `OK: 8 weapons, 12 benches, 13 settings` and `./scripts/test-lua-settings.py` prints
  `19 passed, 0 failed` (lupa present on this machine). Suite time measured three runs here: 8.31 s /
  8.31 s / 8.33 s, against 8.08 s / 8.08 s / 8.10 s in 0.12 — the three extra `validate.sh` fixture
  runs (46a, 46b, 47) cost about a quarter of a second. The 48a/48b pair added in the review round
  measures 7.61 s / 8.34 s / 8.48 s on the same machine.
- See [docs/plans/validate-check-crashes-fail.md](docs/plans/validate-check-crashes-fail.md).
- **Still TODO, by a human** (unchanged from 0.10): the `beastforge-weaponry.mod` binary in the FCS,
  and real Beastforge meshes — the records still use vanilla placeholder meshes.

## 0.12 — validate.sh now requires a brief in every mod directory (2026-12-31)

Repo-wide harness changes are recorded here because this is the repo's only changelog
(precedent: the 0.6, 0.9, 0.10 and 0.11 entries).

- **The gap**: AGENTS.md rule 3 says "Every mod directory must have a `AGENTS.md` brief
  describing the idea", but `scripts/validate.sh` — the structure gate that `scripts/test.sh`
  and CI run on every push and pull request — never looked for it, so a mod could merge with
  no brief at all. Reproduced on this machine with the validator as of commit `9795e6f`, in a
  throwaway tree holding one mod dir with nothing but a valid `records/weapons.json`:

  ```
  $ cd /tmp/brief-gap && bash /tmp/pre-fix-validate.sh
  OK
  exit=0
  ```

- **Red first**: cases 44 and 45a/45b were written into `scripts/test-validate.sh` before the
  gate, and against the unpatched `validate.sh` they failed, together with 33/34a/34b (those
  cases run a copy of this repo through `validate.sh`, which had no brief to find). Re-measured
  here by copying the branch to `/tmp/red-proof` and checking out `scripts/validate.sh` at
  `9795e6f` inside that copy while keeping the new cases:

  ```
  FAIL 44: expected exit 1 matching '^FAIL nobrief: missing a non-empty AGENTS.md brief \(AGENTS.md rule 3\)$', got exit 0: OK
  FAIL 45a/45b: got 0/OK and 0/OK
  -----
  41 passed, 5 failed
  ```

- **What was pinned** — cases 44 and the 45a/45b pair:
  - 44: `mods/nobrief/` with a valid `records/weapons.json` and no `AGENTS.md` FAILs with
    `FAIL nobrief: missing a non-empty AGENTS.md brief (AGENTS.md rule 3)`.
  - 45a/45b (one `check_two`): a one-line `AGENTS.md` is a brief and the mod is `OK`; a
    zero-byte `AGENTS.md` is not a brief and FAILs the same way — the non-empty guard is what
    makes rule 3 mean something.
  `fixture()` now writes a one-line brief (`printf 'Fixture mod for case %s.\n'`) into every
  fixture mod dir, which is what keeps the 44 older assertions green: `validate.sh` iterates
  every `mods/*/`, so without it the 44 fixture-built mod dirs (cases 1–19, 22–32 and 37–41)
  would all turn red. Cases 44 and 45b deliberately
  bypass `fixture()` with plain `mkdir` so they have no brief, and `RUNNER` is reset to
  `run_validate` before 45a/45b because case 42 leaves it pointing at `run_records`.
- **Verification, run on this branch**: `./scripts/test.sh` → `4 checks, 4 green`, exit 0;
  `./scripts/test-validate.sh` → `46 passed, 0 failed`, exit 0 — 45 case numbers, 46 assertions
  (case 34 still prints `PASS 34a` and `PASS 34b` as two `check` calls; 15a/15b, 18a/18b,
  24a/24b, 27a/27b, 29a/29b, 32a/32b, 38a/38b, 40a/40b, 41a/41b and 43a/43b each print one
  `check_two` line), up from 43/44 in 0.11. `KENSHIMOD_NO_SELFTEST=1 ./scripts/test-validate.sh`
  prints `41 passed, 0 failed` (was 39). The gate bites on the real repo:

  ```
  $ cp mods/beastforge-weaponry/AGENTS.md /tmp/brief-backup && rm mods/beastforge-weaponry/AGENTS.md
  $ bash scripts/validate.sh; echo $?   # run in a copy of the repo, brief restored afterwards
  FAIL beastforge-weaponry: missing a non-empty AGENTS.md brief (AGENTS.md rule 3)
  exit=1
  ```

  (brief restored; `./scripts/validate.sh` then prints `OK`, exit 0). Suite time: `test-validate.sh`
  measured 7.16 s / 7.54 s / 7.55 s before the gate and 8.08 s / 8.08 s / 8.10 s after — the three
  extra `validate.sh` fixture runs cost about a second; `./scripts/test.sh` timed 7.2–7.8 s before
  and 6.7–8.3 s after, on a noisy machine.
- See [docs/plans/mod-brief-gate.md](docs/plans/mod-brief-gate.md).
- **Still TODO, by a human** (unchanged from 0.10): the `beastforge-weaponry.mod` binary in the FCS,
  and real Beastforge meshes — the records still use vanilla placeholder meshes.

## 0.11 — test-records.py checks the Beastforge bench meshes (2026-12-31)

Repo-wide harness changes are recorded here because this is the repo's only changelog
(precedent: the 0.6, 0.9 and 0.10 entries).

- **The gap**: `scripts/test-records.py` checked every weapon's placeholder mesh and every
  *standalone* bench mesh against the game install, but `continue`d past the six Beastforge armour
  benches, because their `./mods/BBGoatsBeastforge/Buildings/Meshes/*.mesh` paths live in the Steam
  Workshop download (`…/steamapps/workshop/content/233860/3282759164/Buildings/Meshes/`), not under
  the game's `mods/` folder. Reproduced on this machine against the code as of commit `75e46e9`, in
  a copy of the repo plus a copy of the Workshop tree with `Garrutable.mesh` removed and the bench
  record renamed to a mesh that does not exist anywhere:

  ```
  $ cd /tmp/bf-proof/repo && KENSHI_WORKSHOP_DIR=/tmp/bf-proof/workshop/233860 python3 scripts/test-records.py
  OK: 8 weapons, 12 benches, 13 settings          # exit 0 — the bad bench was never looked at
  ```

  The same tree with the resolver in place reports it:

  ```
  FAIL
    bench Garru Armour Crafting Bench: mesh ./mods/BBGoatsBeastforge/Buildings/Meshes/DoesNotExistTable.mesh is not in the game install or the Beastforge Workshop download
  exit=1
  ```

- **One resolver for both mesh loops**: a new `mesh_paths(mesh)` helper normalises `\` to `/`,
  `normpath`s the path and yields `<GAME>/<path>` when the game install is there, plus
  `<WORKSHOP>/<id>/<rest>` for a `mods/<name>/…` path whose `<name>` is in
  `WORKSHOP_MODS = {"BBGoatsBeastforge": "3282759164"}`. The Workshop id is hardcoded — it is
  already documented in AGENTS.md, the mod README and this changelog — instead of searching the
  ~250 Workshop download folders. A mesh is good if it resolves in the game install **or** the
  Workshop download, which also covers a Beastforge installed into the game's own `mods/` folder.
- **Both roots are env-overridable**: `KENSHI_GAME_DIR` and `KENSHI_WORKSHOP_DIR`, defaulting to the
  absolute paths AGENTS.md lists. Without them the new fixtures could not run in CI, which has
  neither Kenshi nor Workshop content.
- **Silent skip when neither tree exists**: the mesh loops run when *either* root is a directory and
  a missing root yields no candidate for that root, so CI stays green. The `shortcut:` comment names
  the upgrade path: vendor the meshes in the mod folder and check them against
  `mods/beastforge-weaponry/items/…`. Weapon meshes are vanilla `data/…` paths, so the weapon loop
  behaves exactly as before.
- **What was pinned** — cases 42 and 43a/43b in `scripts/test-validate.sh`, written before the
  resolver so the red state is on record:
  - 42: a repo copy whose bench record names `DoesNotExistTable.mesh`, with `KENSHI_WORKSHOP_DIR`
    pointing at a copy of the Beastforge download that holds the other five meshes, must print `FAIL`
    and exit 1. Against the pre-fix script it went red:
    `FAIL 42: expected exit 1 matching /^FAIL$/, got exit 0: OK: 8 weapons, 12 benches, 13 settings`.
  - 43a/43b (one `check_two`): 43a runs the real repo with the real roots and expects
    `OK: 8 weapons, 12 benches, 13 settings` — no false positives; 43b runs with
    `KENSHI_GAME_DIR=/nonexistent KENSHI_WORKSHOP_DIR=/nonexistent` and still expects exit 0, pinning
    the skip.
  `repo_copy()` moved out of the `KENSHIMOD_NO_SELFTEST` guard (cases 42/43 never call `test.sh`, so
  there is no recursion) and a `run_records <case> [ENV=VAL …]` helper was added next to `run_validate`.
- **Verification, run on this branch**: `./scripts/test.sh` → `4 checks, 4 green`, exit 0;
  `./scripts/test-validate.sh` → `44 passed, 0 failed`, exit 0 — 43 case numbers, 44 assertions,
  because case 34 is two separate `check` calls (`PASS 34a`, `PASS 34b`) while the 15a/15b, 18a/18b,
  24a/24b, 27a/27b, 29a/29b, 32a/32b, 38a/38b, 40a/40b, 41a/41b and 43a/43b pairs each print one
  `check_two` line. Up from 41/42. Inner runs of the suite (`KENSHIMOD_NO_SELFTEST=1`) print
  `39 passed, 0 failed`. `python3 scripts/test-records.py` on this machine prints
  `OK: 8 weapons, 12 benches, 13 settings`, exit 0, with all six Beastforge meshes stat'd from the
  Workshop download.
- See [docs/plans/beastforge-bench-mesh-resolution.md](docs/plans/beastforge-bench-mesh-resolution.md).
- **Still TODO, by a human** (unchanged from 0.10): the `beastforge-weaponry.mod` binary in the FCS,
  and real Beastforge meshes — the records still use vanilla placeholder meshes.

## 0.10 — validate.sh catches unfinished Lua literals (2026-12-30)

Repo-wide harness changes are recorded here because this is the repo's only changelog
(precedent: the 0.6 and 0.9 entries).

- **The gap**: `scripts/validate.sh`'s Lua check stripped comments and string literals with one
  regex and then counted block keywords. A regex cannot tell a closed literal from an unclosed
  one, so a file whose quote or `--[[` never closed was either blessed as valid Lua or blamed on
  the wrong thing. Reproduced on this machine in a throwaway tree with `mods/m/scripts/init/x.lua`
  (cwd inside that tree, `bash <repo>/scripts/validate.sh`), and confirmed to be real syntax
  errors by `lupa` 2.9 (Lua 5.1):

  | `x.lua` contains | before | after | Lua 5.1 (lupa 2.9) says |
  |---|---|---|---|
  | `local s = "an end here` | `FAIL m: … block keywords unbalanced (opens=0 ends=1)` — right verdict, wrong reason | `FAIL m: … unfinished string literal at line 1` | `unfinished string near '"an end here'` |
  | `--[[ never closed, and an end here` | `OK`, exit 0 — silently accepted | `FAIL m: … unfinished long comment at line 1` | `unfinished long comment near '<eof>'` |
  | `local s = [=[ open` + `print(1)` | `OK`, exit 0 — silently accepted | `FAIL m: … unfinished long string at line 1` | `unfinished long string near '<eof>'` |
  | `local s = [[ an end here` + `print(1)` (level 0) | `FAIL m: … block keywords unbalanced (opens=0 ends=1)` — the `end` in "an end here" was counted | `FAIL m: … unfinished long string at line 1` | `unfinished long string near '<eof>'` |

- **A scanner, not a dependency**: the regex strip inside `validate.sh`'s existing `python3`
  heredoc is replaced by a single left-to-right character scanner (`strip_literals`) that walks the
  file in the order a Lua lexer reads it — `--[=…][` long comment, `--` line comment, `"…"` / `'…'`
  short string honouring `\` escapes, `[=…[` long string — and reports the first unfinished literal
  as `FAIL <mod>: <file> unfinished string literal at line N` / `unfinished long comment at line N`
  / `unfinished long string at line N`, then skips the block count for that file, so a broken quote
  never also prints a spurious `block keywords unbalanced`. The block-keyword stack and the
  repeat/until check are byte-identical, which is why the 37 older assertions still pass. `lupa` is not
  used in the gate: CI installs it best-effort, so a scanner in stdlib keeps the gate dependency-free.
- **A raw newline ends a short string.** Lua 5.1 (and therefore KenshiLua) rejects literal newlines
  inside `"..."` — lupa says `unfinished string near '"a'` — so the scanner stops at the newline.
  This corrects the note in
  [docs/plans/validate-lua-long-comments.md](docs/plans/validate-lua-long-comments.md) that "Lua
  allows literal newlines inside `"..."`", which was the reason the old regex tolerated an
  unterminated quote.
- **What was pinned** — cases 37, 38a/38b, 39, 40a/40b and 41a/41b in `scripts/test-validate.sh`, all added
  in the same commit(s) as the scanner so the gate never goes red:
  - 37: an unterminated short string FAILs with `unfinished string literal at line 1`.
  - 38a/38b (one `check_two`): an unclosed `--[[` FAILs, and the same text with the closing `]]` is OK — the false-positive guard.
  - 39: an unterminated `[=[` long string FAILs with `unfinished long string at line 1`.
  - 40a/40b (one `check_two`): a level-0 `[[ … ]]` long string containing `end` is stripped like a
    level-1 one (OK), and the same file with the `]]` removed FAILs as an unfinished long string
    rather than a keyword imbalance.
  - 41a/41b (one `check_two`): a raw newline inside `"..."` FAILs as `unfinished string literal at
    line 1` (lupa agrees: `unfinished string near '"a'`), and the same string with the newline
    escaped as `\` + newline is OK — both halves of the scanner's short-string branch.
  - The `shortcut:` comment above the Lua loop now names the limit that actually remains: the
    scanner only proves literals are closed and block keywords / repeat-until balance — it does not
    check Lua syntax inside the code; the upgrade path is compiling every file with `lupa` in
    `scripts/test-lua-settings.py` or running `luac -p`.
- **Verification, run on this branch**: `./scripts/test.sh` → `4 checks, 4 green`, exit 0; `./scripts/test-validate.sh`
  → `42 passed, 0 failed`, exit 0 — 41 case numbers, 42 assertions: case 34 is two separate `check`
  calls and prints two lines (`PASS 34a`, `PASS 34b`), while the 38a/38b, 40a/40b and 41a/41b pairs
  each print one `check_two` line, as 15a/15b, 18a/18b, 24a/24b, 27a/27b, 29a/29b and 32a/32b
  already do. Up from 36/37.
  Inner runs of `test-validate.sh` (guard `KENSHIMOD_NO_SELFTEST=1`, cases 33–36 skipped) print
  `37 passed, 0 failed`. `./scripts/validate.sh` on the real repo prints `OK`, exit 0: the 143-line
  `mods/beastforge-weaponry/scripts/init/beastforge-weaponry.lua` stays clean under the scanner.
- See [docs/plans/validate-lua-literals.md](docs/plans/validate-lua-literals.md).
- **Still TODO, by a human** (unchanged from 0.9): the `beastforge-weaponry.mod` binary in the FCS,
  and real Beastforge meshes — the records still use vanilla placeholder meshes.
- **Still TODO, for a later job** (not human-only): **done in 0.11** — `scripts/test-records.py` now
  resolves the six Beastforge bench-mesh paths (`./mods/BBGoatsBeastforge/Buildings/Meshes/*.mesh`,
  which live in the Steam Workshop download `…/workshop/content/233860/3282759164/`, not under the
  game's `mods/` folder) against that download. It was deliberately left out of 0.10 so that PR stayed
  one change; see the 0.11 entry above.

## 0.9 — `scripts/test.sh`, the CI gate, now has its own fixtures (2026-12-29)

Repo-wide harness changes are recorded here because this is the repo's only changelog
(precedent: the 0.6 entry).

- **The gap**: `scripts/test.sh` is the command CI runs on every push and pull request, but
  nothing tested that it runs all four checks, works from any cwd, aggregates `GREEN`/`RED`
  correctly, reports a missing check script as red, and exits 1 when anything is red.
  `docs/plans/repo-test-harness.md` ("No fixture suite for `test.sh` itself") and
  `docs/plans/validate-records-fixtures.md` ("`test.sh` itself still has no test") both named
  this as the next follow-up.
- **What was pinned** — cases 33–36 in `scripts/test-validate.sh`; `test.sh` itself was not
  changed, the job pins current behaviour:
  - 33: a clean copy of the repo run from *outside* the repo root still prints `4 checks, 4 green`, exit 0.
  - 34a/34b: one bad settings line (`KEY=value # inline comment` in a separate `mods/broken/`)
    makes `validate.sh` RED while the other three checks still run and stay green: exit 1,
    `4 checks, 3 green`, `FAILED: ./scripts/validate.sh`.
  - 35: a missing check script is reported `RED ./scripts/test-records.py (exit 1)`, not skipped.
  - 36: every check script in `scripts/` appears in one of `test.sh`'s `run_check` lines, so a
    future check cannot be added and forgotten.
- **Recursion guard**: `test.sh` runs `test-validate.sh`, so every inner `test.sh` is invoked
  with `KENSHIMOD_NO_SELFTEST=1`; with the guard set the file skips cases 33–36 and inner runs
  print `32 passed, 0 failed` — observed in the verification run.
- **Verification**: `./scripts/test.sh` → `4 checks, 4 green`, exit 0; `./scripts/test-validate.sh`
  → `37 passed, 0 failed`, exit 0 — 36 case numbers, 37 assertions: case 34 prints two lines
  (34a and 34b), while the 15a/15b, 18a/18b, 24a/24b, 27a/27b, 29a/29b and 32a/32b pairs each print
  one. Suite time rises from about 1 s to about 4.9 s
  because three full four-check runs are nested inside; CI is unaffected in practice.

## 0.8 — validate.sh's records rules are pinned by fixtures 25–32 (2026-12-29)

- **The gap**: `scripts/validate.sh` already checks every `mods/<name>/records/*.json`, but
  only fixtures 2, 3 and 4 ever touched a records file, and none of them pinned the
  numeric or structural rules — so a future edit to the validator could quietly loosen
  them and nothing would notice. Reproduced on this machine in a throwaway `mods/` tree
  (cwd inside it, `bash <repo>/scripts/validate.sh`), exit 1:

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

  `validate.sh` reports `OK` only when nothing in the tree failed, so those nine FAILs are
  the whole verdict for that eleven-mod tree. Re-running it on a tree containing only the
  two good fixtures — `fullname` (a complete weapon record) and `benchesonly`
  (`{"benches":[{"name":"Beakthing Bench","string_id":"bfw_bench"}]}`) — prints `OK` and
  exits 0.
- **The rules now pinned**, one fixture each: the top level must be an object of arrays
  (25), every array element must be a record object, including an array of strings (26),
  `name` must be non-empty (27a FAILs with `weapons[0]: missing or empty 'name'`, 27b the
  same record with a name is OK), `string_id` must be non-empty and whitespace-only counts
  as empty (28), `scrap_count` must be an integer `>= 1` — `0` FAILs and JSON `true` FAILs
  with the same message (29a/29b), a weapon must name its `scrap` (30), and a damage stat
  given as a string is not a number: `"cut_mult":"0.1"` FAILs with `missing or non-numeric
  'cut_mult'` (31). 32a/32b pins both sides of "at least one non-empty array": a
  non-`weapons` array needs only `name` and `string_id` and passes, while `{"weapons":[]}`
  FAILs with `no non-empty array of record objects`.
- **Eleven fixture files, eight new assertions** in `scripts/test-validate.sh`: cases
  25–32 create eleven fixture dirs (`25 toparray`, `26 strarray`, `27a emptyname`,
  `27b fullname`, `28 wsstringid`, `29a zerocount`, `29b boolcount`, `30 noscrap`,
  `31 strcutmult`, `32a benchesonly`, `32b emptyweapons`), each with its own
  `records/x.json`, but 27a/27b, 29a/29b and 32a/32b each share one `check_two`, as
  15a/15b, 18a/18b and 24a/24b do, so the suite goes from 24 to 32 assertions, all green.
  `scripts/validate.sh` itself is unchanged — this step only added tests, per the "generic +
  shallow" schema decision in
  [docs/plans/beastforge-weaponry-records-and-validator.md](docs/plans/beastforge-weaponry-records-and-validator.md).
- **Verification, run on this branch**: `./scripts/test-validate.sh` prints `PASS 1` …
  `PASS 32a + 32b` then `32 passed, 0 failed` (exit 0), and `./scripts/test.sh` prints
  `4 checks, 4 green` (exit 0) with `validate.sh` OK, `test-records.py` reporting
  `OK: 8 weapons, 12 benches, 13 settings` and `test-lua-settings.py` reporting
  `19 passed, 0 failed` in `lupa`.
- See [docs/plans/validate-records-fixtures.md](docs/plans/validate-records-fixtures.md).
- **Still TODO, by a human** (unchanged from 0.7): the `beastforge-weaponry.mod` binary
  in the FCS, and real Beastforge meshes — the records still use vanilla placeholder meshes.

## 0.7 — validate.sh understands Lua long comments and long strings (2026-12-28)

- **The false FAIL**: a valid mod script using Lua's level-N long forms was rejected by the
  gate. Reproduced on this machine in a throwaway `mods/` tree —
  `--[==[ line one\nline two with an end\n]==]\nif a then print(1) end\n` reported
  `FAIL ... block keywords unbalanced (opens=1 ends=2)` and exited 1, because the tokeniser
  only knew the level-0 forms (`--[[ ... ]]`, `[[ ... ]]`) and counted the `end` inside the
  comment as a block keyword. A level-1 long string, `local s = [=[ an end here ]=]`, failed
  the same way (`opens=0 ends=1`).
- **The fix is one regex, not a lexer**: the two level-0 alternatives in `validate.sh`'s `SKIP`
  pattern now capture the level (`--\[(=*)\[.*?\]\1\]` and `\[(=*)\[.*?\]\2\]`) and match their
  own closing bracket by backreference — the long-string alternative has to use `\2`, since
  the comment's level is group 1. The alternative order is unchanged, so a `--` inside a
  string is still not a line comment. The `shortcut:` comment above the loop now names only the
  remaining limit: an unterminated quote still swallows the rest of the file, and the upgrade
  path is still a real Lua lexer.
- **Four new fixture files, three new assertions** in `scripts/test-validate.sh`: 22 (level-1
  long comment containing `end` → OK), 23 (level-1 long string containing `end` → OK), and the
  24a/24b guard pair — 24a is a long comment beside a genuinely unterminated `if` and still
  FAILs with `opens=1 ends=0`, 24b is the same file with the `end` restored and passes. 24a and
  24b share one `check_two`, so the suite goes from 21 to 24 assertions, all green.
- See [docs/plans/validate-lua-long-comments.md](docs/plans/validate-lua-long-comments.md).
- **Still TODO, by a human** (unchanged from 0.6): the `beastforge-weaponry.mod` binary
  in the FCS, and real Beastforge meshes — the records still use vanilla placeholder meshes.

## 0.6 — one test command, wired into CI (2026-12-28)

- **`scripts/test.sh`** is the single gate: it cds to the repo root, runs
  `validate.sh` (structure), `test-validate.sh` (validator fixtures),
  `test-records.py` (record specs) and `test-lua-settings.py` (the settings reader in
  `lupa`) in that order, prints `GREEN`/`RED` per check plus a `4 checks, 4 green`
  summary, and exits 1 if any check fails. It works from any cwd, and AGENTS.md rule 4
  now names it instead of `validate.sh` alone. See
  [docs/plans/repo-test-harness.md](docs/plans/repo-test-harness.md).
- **`.github/workflows/tests.yml`** runs `./scripts/test.sh` on every push and pull
  request. `pip install lupa` is best-effort (`continue-on-error: true`), because
  `test-lua-settings.py` prints `SKIP` and exits 0 when `lupa` is not installed — CI
  passes either way.
- **validate.sh on an empty repo**: with no `mods/` directory (or an empty one) the gate
  reported `FAIL *: needs a .mod file, scripts/init/*.lua or records/*.json` and exited 1,
  because the `mods/*/` glob did not expand and bash iterated the literal string. `shopt
  -s nullglob` makes an absent or empty `mods/` report `OK` and exit 0; fixture cases 20
  and 21 pin it (21 cases total).
- **Still TODO, by a human** (unchanged from 0.5): the `beastforge-weaponry.mod` binary
  in the FCS, and real Beastforge meshes — the records still use vanilla placeholder meshes.

## 0.5 — one settings grammar (2026-12-28)

- **validate.sh settings rule**: a settings line is now either blank, a whole line
  starting with `#`, or `KEY = value` whose value contains no `#`. Inline comments
  after a value (`DAMAGE_SCALE=1.5 # doubled`) used to pass the gate while
  `test-records.py` failed on the same line and the in-game reader silently kept the
  default; all three now use the same rule. Fixture cases 18a/18b (inline comment
  fails, the same line without it passes) and 19 (a quoted value stays legal) pin it.
- **The reader honours quoted values**: `unquote` strips one surrounding pair of `"` from every
  value before parsing, so `LOG_FILE=""` disables the startup report instead of creating a file
  literally named `""`, and `LOG_FILE="report.txt"` writes `report.txt`. `test-records.py` strips
  the same pair (and now accepts spaces around `=`, like the gate and the reader do), so all three
  checkers agree on `KEY = value` with optional quotes.
- **`scripts/test-lua-settings.py`** — the `lupa` behaviour test for
  `scripts/init/beastforge-weaponry.lua` (parsing, clamping, the report) — is now named
  in the root README, the root AGENTS.md and this README's Checks block; it prints `SKIP`
  and exits 0 when `lupa` is not installed. It went from 10 to 19 cases: the new ones pin
  `LOG_FILE=""` writing no file at all, `LOG_FILE="custom-report.txt"` writing
  `custom-report.txt` (not a file named `"custom-report.txt"`), `DAMAGE_SCALE="1.5"` parsing
  as 1.5, `DAMAGE_SCALE=1.5 # doubled` warning "is not a number, keeping 1.0", and
  `ENABLE_GARRU=yes` warning "is not 0 or 1, keeping 1".
- **Docs**: the grammar is written out in this README's Tunables section and in
  `mods/beastforge-weaponry/AGENTS.md` deliverable 3; see
  [docs/plans/settings-grammar-consistency.md](docs/plans/settings-grammar-consistency.md).
- **Still TODO, by a human** (unchanged from 0.4): the `beastforge-weaponry.mod` binary
  in the FCS, and real Beastforge meshes — the records still use vanilla placeholder meshes.

## 0.4 — settings reader, validator tokeniser, drift tests (2026-12-28)

- **`mods/beastforge-weaponry/scripts/init/beastforge-weaponry.lua`**: the KenshiLua
  settings reader the tunables were waiting for. It opens
  `beastforge-weaponry_settings.txt` at game start (`io.open`, with a
  `UtilityT.readFile` fallback), clamps every numeric to the range the README
  declares, warns on unknown keys, and writes the loaded values to `LOG_FILE`. It
  does not touch item stats or recipes — KenshiLua has no setters for those, so the
  record-level tunables are still typed into the FCS by hand.
- **validate.sh Lua tokeniser**: single-pass comment/string strip, stack-based `do`
  pairing and elseif-aware block counting, so a Lua file is no longer miscounted.
- **test-records.py**: settings/Lua key coverage (the keys the init script reads must
  equal the `KEY=` lines in the settings file); weapon placeholder meshes checked
  against the installed game, silently skipped when the game folder is missing (bench
  meshes are checked too — the six standalone benches use vanilla smithy meshes that
  exist in the install, while the six armour benches point at the Beastforge mod's own
  mesh folder (Workshop id 3282759164), which is not under the game's mods/ directory,
  so those six paths are skipped;
  and an explicit "exactly one endgame weapon, the Leviathan Greatsword" assertion in
  place of the fragile `max(weapons, key=lambda w: w["tier"] == "endgame")` line.
- **README / AGENTS.md**: the tunables table now says which keys are applied in the
  FCS record and which are only reported by the script; deliverable 4 is marked done.
- **Still TODO, by a human:** the `beastforge-weaponry.mod` binary in the FCS, and real
  Beastforge meshes — the records still point at vanilla placeholder meshes.

## 0.3 — settings file and record test (2026-12-27)

- **`mods/beastforge-weaponry_settings.txt`**: 13 `KEY=value` tunables (per-animal
  enable flags, damage/durability/scrap-cost scales, skill floor, research gate,
  standalone mode, log file) with declared clamp ranges. The KenshiLua init script
  that reads it landed in 0.4.
- **`scripts/test-records.py`**: checks the record specs parse, every weapon has
  the fields an FCS item record needs, scrap counts still match the seed, bench
  names referenced by weapons exist, and every settings key is present and inside
  its range.

## 0.2 — records complete (2026-12-27)

Still no `beastforge-weaponry.mod` binary (a human builds it in the FCS, see
`mods/beastforge-weaponry/README.md`).

- **8 complete weapon records** in `mods/beastforge-weaponry/records/weapons.json`:
  real Beastforge scrap names, bench, skill, scrap count, `bfw_*` string IDs, cut/blunt
  multipliers, reach, weight and value, with vanilla placeholder meshes.
- **12 bench records** in `records/benches.json`: references to Beastforge's six
  `Beast Armour Crafting` benches plus six `standalone_only` `Beast Weapon Crafting`
  fallbacks.
- **validate.sh** now validates `records/*.json` against this schema, accepts
  `KEY = value` settings lines, `#` comments and blank lines, checks settings files
  nested anywhere in the mod dir, and counts Lua blocks elseif-aware.
- **Still TODO:** real meshes, the `.mod` binary, Lua companion scripts.

## 0.1 — record spec stubs (2026-12-27)

Record-spec release only: no `beastforge-weaponry.mod` binary yet (a human builds it
in the FCS, see `mods/beastforge-weaponry/README.md`).

- **8 weapon records** specced in `mods/beastforge-weaponry/records/weapons.json`:
  Bone Club, Bone Spear, Beak Bone Axe, Chitin Dagger, Tusk Hammer, Chitin Javelin,
  Shell Mace, Leviathan Greatsword — each with animal, scrap and scrap count, plus
  tier. At this point the JSON carried informal lowercase names and no stats; the
  records subtask (0.2) replaced them with Beastforge's real item names and full
  stats. Weapon quality scales with weapon smithing skill.
- **Benches** specced for `records/benches.json` (written in 0.2): reuse Beastforge's six
  `Beast Armour Crafting` benches when the soft dependency
  (`BBGoatsBeastforge.mod`, Workshop 3282759164) is installed; standalone
  `Beast Weapon Crafting` fallback benches when it is not.
- **Mod README** with load-order placement (Armor/weapons section, immediately after
  `BBGoatsBeastforge.mod`) and the step-by-step FCS build checklist.
- Meshes are vanilla placeholders; real art is still TODO.
