# Plan — make `validate.sh` FAIL when one of its own checks crashes

Record of what landed for `validate-sh-crash-silent-fix`. The planning note it
came from — with the subtask breakdown and `plan.json` — is
[validate-sh-crash-silent-fix.md](validate-sh-crash-silent-fix.md); this file is the
implementation record, in the shape of
[mod-brief-gate.md](mod-brief-gate.md) and [validate-lua-literals.md](validate-lua-literals.md).

## What and why

`scripts/validate.sh` is the hard pre-PR gate (AGENTS.md rule 4) that
`.github/workflows/tests.yml` runs on every push and pull request. Two of its checks run a
Python heredoc and keep only **stdout**:

```sh
err=$(python3 - "$lua" <<'PY'
import re, sys
src = open(sys.argv[1], encoding="utf-8", errors="replace").read()
...
PY
)
if [ -n "$err" ]; then echo "FAIL $name: $lua $err"; fail=1; fi
```

If the check itself crashes, the traceback goes to stderr, `err` stays empty and the gate prints
`OK` with exit 0 — a silently green gate. The `records/*.json` heredoc in the same script wraps its
`open()` in `try/except` and reports the failure; the Lua heredoc does not, and neither one captured
stderr. So the gate's own failure mode was invisible, in one check but not the other, and it can
hide a real mod problem: a directory named `x.lua`, or a file no one can read, is exactly the kind
of thing the gate exists to catch.

The review round found the same defect in the **third** check, which is a `grep` rather than a
heredoc: `if grep -vE '…' "$f" >/dev/null; then` reacts only to exit 0 (a bad line found). grep
exits 1 when the file is clean and **2 when the path cannot be read**, so an unreadable settings file
printed its own error and the mod still reported `OK`. The headline of this change is only true once
all three checks report their own failures.

Why this is the next step: every `Still TODO, by a human` bullet in the changelog is a human-only
task (the `beastforge-weaponry.mod` binary in the FCS, real Beastforge meshes — AGENTS.md rule 2),
and the last agent-doable roadmap items were 0.10 (unfinished Lua literals), 0.11 (bench-mesh
resolution) and 0.12 (the brief gate). What was left was a bug in the gate itself, fixed test-first.

## Evidence (run, not read)

Against the gate as of commit `2c3afb3`, cwd inside a throwaway tree whose only mod dir has an
`AGENTS.md` brief and a **directory** named `mods/silentlua/scripts/init/x.lua`:

```
$ mkdir mods/silentlua/scripts/init/x.lua && printf 'brief\n' > mods/silentlua/AGENTS.md
$ bash /tmp/crashgap/pre-fix-validate.sh
Traceback (most recent call last):
  File "<stdin>", line 3, in <module>
IsADirectoryError: [Errno 21] Is a directory: 'mods/silentlua/scripts/init/x.lua'
OK
exit=0
```

`find -name '*.lua' -size +0` matches directories, so the file reaches the heredoc. The same shape
with `chmod 000` on a genuinely unbalanced `x.lua` is worse, because it hides a real syntax error:

```
Traceback (most recent call last):
  File "<stdin>", line 3, in <module>
PermissionError: [Errno 13] Permission denied: 'mods/perm/scripts/init/x.lua'
OK
exit=0
```

The asymmetry inside one script: `records/x.json` as a directory was already reported by the
records check, which wraps `open()`:

```
FAIL silentrecords: mods/silentrecords/records/x.json: invalid JSON: [Errno 21] Is a directory: 'mods/silentrecords/records/x.json'
exit=1
```

**Fixtures written first, run against the unpatched gate.** Copy of the branch at `/tmp/redproof`
with `scripts/validate.sh` checked out at the pre-fix commit (`2c3afb3`; the file is byte-identical
at `7fe1367`, which is what `git show 7a000e4^:scripts/validate.sh` returns), new cases present:

```
FAIL 46a/46b: got 0/OK and 0/OK
-----
44 passed, 4 failed          # exit 1
```

Cases 33, 34a and 34b were red in that run too — they feed a copy of this repo through `test.sh`,
whose inner suite now contains the red case, the same collateral the 0.12 entry recorded. Case 47
was green immediately; it pins the records path so the two checks stay symmetric.

**After the fix, on this branch**, the same throwaway tree reports:

```
FAIL silentlua: mods/silentlua/scripts/init/x.lua cannot read Lua file: [Errno 21] Is a directory: 'mods/silentlua/scripts/init/x.lua'
FAIL perm2: mods/perm2/scripts/init/x.lua cannot read Lua file: [Errno 13] Permission denied: 'mods/perm2/scripts/init/x.lua'
exit=1
```

and a real unbalanced file still FAILs on its own terms, unchanged:

```
FAIL unbal: mods/unbal/scripts/init/x.lua block keywords unbalanced (opens=1 ends=0)
```

**The settings gap, reproduced.** Against the gate as of commit `cc99fe3` (the Lua fix landed, the
settings loop untouched), in a throwaway tree (`/tmp/setgap/tree`) whose mod dirs each have a brief
and a `.mod`, one holding a `chmod 000` `mods/permsettings/settings.txt` and the other a **directory**
named `mods/dirsettings/settings.txt`:

```
grep: mods/dirsettings/settings.txt: Is a directory
grep: mods/permsettings/settings.txt: Permission denied
OK
exit=0
```

Cases 48a/48b were written into `scripts/test-validate.sh` first and run against that unpatched loop
(branch copy in `/tmp/redproof48`, `scripts/validate.sh` checked out at `cc99fe3`):

```
FAIL 48a/48b: got 0/OK and 0/OK
-----
45 passed, 4 failed          # exit 1; 33, 34a and 34b red for the same collateral reason
```

After the fix the same tree reports:

```
FAIL dirsettings: mods/dirsettings/settings.txt cannot read settings file: mods/dirsettings/settings.txt: Is a directory
FAIL permsettings: mods/permsettings/settings.txt cannot read settings file: mods/permsettings/settings.txt: Permission denied
exit=1
```

Baseline before the change, and the suite after it, both measured here:

```
./scripts/test.sh                              -> 4 checks, 4 green          exit 0   (before and after)
./scripts/test-validate.sh                     -> 46 → 49 passed, 0 failed   exit 0
KENSHIMOD_NO_SELFTEST=1 ./scripts/test-validate.sh -> 41 → 44 passed, 0 failed  exit 0
./scripts/test-records.py                      -> OK: 8 weapons, 12 benches, 13 settings  exit 0
./scripts/test-lua-settings.py                 -> 19 passed, 0 failed        exit 0
```

`test-validate.sh` prints `PASS 1` … `PASS 48`: 48 case numbers, 49 `PASS` lines — case 34 is two
separate `check` calls (`PASS 34a`, `PASS 34b`), while the 15a/15b, 18a/18b, 24a/24b, 27a/27b,
29a/29b, 32a/32b, 38a/38b, 40a/40b, 41a/41b, 43a/43b, 45a/45b, 46a/46b and 48a/48b pairs each print one
`check_two` line. Suite time measured three runs here: 8.31 s / 8.31 s / 8.33 s after 46a/46b and 47,
against 8.08 s / 8.08 s / 8.10 s measured for 0.12 — the three extra `validate.sh` fixture runs cost
about a quarter of a second; 48a/48b measures 7.61 s / 8.34 s / 8.48 s.

## Decisions

- **Capture stderr on both heredoc substitutions (`2>&1`), not just the Lua one.** The defect is
  "a check that crashes is treated as passing", so a crash in either check must FAIL. Any uncaught
  Python exception prints a traceback to stderr, so this converts *every* crash in either check into
  a FAIL line, not only the directory case. Verified that no existing case changes its output.
- **`try/except OSError` around the Lua `open()`**, printing `cannot read Lua file: <exc>`, so the
  FAIL line names the file and the reason in the script's own voice instead of a raw traceback. It
  mirrors the records check's `except Exception` / `invalid JSON: <exc>`; the gate now fails the same
  way for both file kinds.
- **No `-type f` on the `find`.** A directory named `x.lua` is itself a mod-structure problem, and
  silently skipping it would hide the bug. Reporting FAIL fixes the root cause ("the gate ignores its
  own failures") rather than the symptom.
- **New fixtures go in `scripts/test-validate.sh`**, not a fifth check script: case 36 asserts that
  every file in `scripts/` appears in a `run_check` line of `test.sh`, so a new script would break it
  and widen the CI surface.
- **`lupa` is still not required.** `validate.sh` stays bash + coreutils + python3 stdlib, per
  `docs/plans/repo-test-harness.md` and `docs/plans/validate-lua-literals.md`; the full Lua syntax
  check stays where the dependency is optional.
- **The settings check keeps `grep` and reads its exit status** (`err=$(grep … 2>&1); status=$?`) rather
  than being rewritten as another Python heredoc: the status already distinguishes "bad line" (0),
  "clean" (1) and "cannot read" (2), so three lines mirror the Lua/records pattern without adding a
  second language to the loop. `status > 1` FAILs with `cannot read settings file: <grep's reason>`.

## Alternatives rejected

- **Check the substitution's exit status** (`if [ $? -ne 0 ]`). `2>&1` already captures every
  traceback, so the status adds nothing on real paths and a second failure channel is one more thing
  to get wrong.
- **Make the gate FAIL when `python3` is missing.** That is a CI setup failure, not a mod problem,
  and pinning it needs a runner change beyond this job.
- **Make `test-lua-settings.py` fail instead of printing `SKIP` when `lupa` is absent.** CI installs
  `lupa` best-effort (`continue-on-error: true`); a hard dependency would break every checkout
  without it. The `SKIP` behaviour is a known adjacent gap, not this job.
- **Verify the `scrap`/`bench` names in `records/weapons.json` against `BBGoatsBeastforge.mod`.**
  The `.mod` is a binary produced by a human in the FCS (AGENTS.md rule 2), so there is nothing here
  to read.
- **`find … -type f` on the settings pattern too.** Rejected for the same reason as the Lua `find`:
  a directory named `settings.txt` is a mod-structure problem, and filtering it out would hide the
  very case the review flagged.

## Done when — measured on this branch

- `./scripts/validate.sh` → `OK`, exit 0. ✔
- `./scripts/test.sh` → `4 checks, 4 green`, exit 0. ✔
- `./scripts/test-validate.sh` → `49 passed, 0 failed`, exit 0 — 48 case numbers, 49 `PASS` lines,
  with `PASS 46a + 46b`, `PASS 47` and `PASS 48a + 48b`. ✔
- `KENSHIMOD_NO_SELFTEST=1 ./scripts/test-validate.sh` → `44 passed, 0 failed`. ✔
- A directory named `scripts/init/x.lua` FAILs with `cannot read Lua file: [Errno 21] Is a
  directory: …` and exit 1; a directory named `records/x.json` FAILs with `invalid JSON: … Is a
  directory`; a directory named `settings.txt` and a `chmod 000` settings file FAIL with
  `cannot read settings file: …` and exit 1. ✔
- CHANGELOG 0.13, root `README.md`, root `AGENTS.md`, this note, `assumptions.md` and `result.md`
  state the rule and the measured counts. ✔

## Open questions

None. Every number above is measured on this machine, and both scripts are on the branch.

## Human-only follow-ups, unchanged by this job

- Build `beastforge-weaponry.mod` in the FCS (AGENTS.md rule 2 — a Windows GUI app under Proton,
  not drivable headlessly).
- Replace the vanilla placeholder meshes in `records/weapons.json` and `records/benches.json` with
  real Beastforge art.
