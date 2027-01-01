# Plan — make `validate.sh` FAIL when one of its own checks crashes

## What and why

`scripts/validate.sh` is the hard pre-PR gate (AGENTS.md rule 4) that CI runs on every push.
Two of its checks run a Python heredoc and keep only its **stdout**:

```sh
err=$(python3 - "$lua" <<'PY'
import re, sys
src = open(sys.argv[1], encoding="utf-8", errors="replace").read()
...
PY
)
if [ -n "$err" ]; then echo "FAIL $name: $lua $err"; fail=1; fi
```

If the check itself crashes, the traceback goes to **stderr** (unseen), `err` stays empty,
and the gate prints `OK` with exit 0 — a silently green gate. The `records` heredoc already
wraps its `open()` in `try/except` and reports the failure; the Lua heredoc does not, and
neither one captures stderr. This is an asymmetry inside one script, and it can hide a real
mod problem in every future job.

Why this is the next step: the changelog's remaining TODOs are human-only (the
`beastforge-weaponry.mod` binary in FCS, real meshes — AGENTS.md rule 2), and the last
agent-doable roadmap items were 0.10 (Lua literals), 0.11 (bench-mesh resolution) and 0.12
(the brief gate). So the next real improvement is a bug in the gate itself, fixed test-first,
which is exactly the pattern of the three previous jobs.

## Evidence (reproduced on this machine, repo untouched)

Branch HEAD `2c3afb3`, gate run as `bash scripts/validate.sh` with cwd in a throwaway tree:

```
$ mkdir mods/silentlua/scripts/init/x.lua; printf 'brief\n' > mods/silentlua/AGENTS.md
$ bash .../scripts/validate.sh
Traceback (most recent call last):
  File "<stdin>", line 3, in <module>
IsADirectoryError: [Errno 21] Is a directory: 'mods/silentlua/scripts/init/x.lua'
OK
exit=0
```

Same tree with `chmod 000` on a genuinely unbalanced `x.lua` (`if a then`): traceback, `OK`,
`exit=0` — a real syntax error is missed. By contrast `records/x.json` as a directory already
prints `FAIL ... invalid JSON: [Errno 21] Is a directory` and exits 1.

Baseline measured before any change:

```
./scripts/test.sh                                  -> 4 checks, 4 green          exit 0
./scripts/test-validate.sh                         -> 46 passed, 0 failed        exit 0  (45 case numbers, 46 assertions)
KENSHIMOD_NO_SELFTEST=1 ./scripts/test-validate.sh -> 41 passed, 0 failed        exit 0
```

Prototype of the fix (repo copied to `/tmp/scratchrepo`, patch applied there only) measured:

```
./scripts/test-validate.sh                         -> 48 passed, 0 failed        exit 0  (47 case numbers, 48 assertions)
KENSHIMOD_NO_SELFTEST=1 ./scripts/test-validate.sh -> 43 passed, 0 failed        exit 0
bash validate.sh on the directory-named-x.lua fixture ->
  FAIL silentlua: mods/silentlua/scripts/init/x.lua cannot read Lua file: [Errno 21] Is a directory: 'mods/silentlua/scripts/init/x.lua'  exit 1
```

Writing the new cases against the **unpatched** gate is red, as expected:

```
FAIL 46a/46b: got 0/OK and 0/OK
```

(cases 33, 34a and 34b also fail in that run because they feed a copy of the repo through
`test.sh`, whose inner `test-validate.sh` run now contains the red case — the same collateral
the 0.12 entry recorded.)

## Design decisions

- **Capture stderr on both heredoc substitutions** (`2>&1`). Any uncaught Python exception
  prints a traceback to stderr, so this converts *every* crash in either check into a FAIL
  line, not just the directory case. Verified that no existing case changes output.
- **Add `try/except OSError` around the Lua `open()`**, printing `cannot read Lua file: <exc>`
  so the FAIL line names the file and the reason in the script's own voice instead of a
  traceback. Mirrors what the records check already does.
- **Not** adding `-type f` to the `find`. A directory named `x.lua` is itself a mod-structure
  problem; skipping it silently would hide it. Reporting FAIL is the correct behaviour, and
  the root cause ("the gate ignores its own failures") is fixed rather than the symptom.
- **Not** checking the substitution's exit status. `2>&1` already captures the traceback of any
  crash, so the exit code adds nothing for real paths. A missing `python3` is a CI setup
  failure, not a mod problem, and pinning it needs a runner change — left out of scope.
- **New fixtures go in `scripts/test-validate.sh`**, not a fifth check script, because
  case 36 pins that every file in `scripts/` appears in a `run_check` line of `test.sh`.
- Fixture mod names are `silentlua` (46a/46b) and `silentrecords` (47) — the FAIL regexes
  anchor on the name, so they must match exactly.

## Subtasks

1. **Pin the behaviour with fixtures (red), then fix `validate.sh`** — files:
   `scripts/validate.sh`, `scripts/test-validate.sh` only. Add cases 46a/46b (check_two pair)
   and 47 after case 45a/45b, run the suite and record the red output, then patch the gate,
   re-run, and commit both in one commit on the task branch.
2. **Record it in the docs** (`after: 1`, because it quotes subtask 1's measured output) —
   files: `CHANGELOG-beastforge-weaponry.md` (new `## 0.13` entry), root `README.md`, root
   `AGENTS.md`, new `docs/plans/validate-check-crashes-fail.md`, `assumptions.md`, `result.md`.
   No `scripts/**`, no `mods/**`.

## Open questions

None — there is no human answers file for this job, so every question the draft raised was
resolved from the repo's own rules and from runs re-measured on this machine (AUTO MODE). The
decisions are restated in `## Resolved (auto)` below, baked verbatim into the two subtask
prompts, and `open_questions` is `[]` in plan.json. Subtask 2 records them line by line in
`assumptions.md`.

## Resolved (auto)

- Is the silent `OK` actually reachable? Yes — reproduced twice above with the gate as it is on
  this branch.
- Root cause fix vs. symptom fix: capture stderr, not `find -type f`, because the defect is
  "a check that crashes is treated as passing".
- Scope: the exit status of the substitution and the missing-`python3` path are left out (see
  design decisions). `test-lua-settings.py` printing `SKIP` without lupa is a known adjacent
  gap, not this job.
- Changelog version and date: 0.13, dated 2027-01-01 (0.12 is dated 2026-12-31).

## plan.json

```json
{
  "task": "validate-sh-crash-silent-fix",
  "repo": "MorenoS96/kenshimods",
  "summary": "scripts/validate.sh is the hard pre-PR gate that CI runs, but it captures only stdout from its two Python heredoc checks and ignores stderr and exit status: if a check itself crashes (reproduced: a directory named scripts/init/x.lua, or chmod 000 on a genuinely unbalanced .lua), the traceback is thrown away, err stays empty, and the gate prints OK with exit 0. The records check already wraps open() in try/except and reports the failure; the Lua check does not. Fix the asymmetry test-first: add fixture cases 46a/46b and 47 to scripts/test-validate.sh, watch them fail against the unpatched gate, then add 2>&1 to both err=$(python3 - ... <<'PY') substitutions and a try/except OSError around the Lua open() that prints 'cannot read Lua file: <exc>', and record the change as changelog 0.13. This is the smallest remaining agent-doable step: every changelog TODO left is human-only (the FCS .mod binary, real meshes) per AGENTS.md rule 2.",
  "open_questions": [],
  "subtasks": [
    {
      "id": 1,
      "title": "Pin the crash-is-silent gap with fixtures 46a/46b and 47, then fix validate.sh",
      "prompt": "Repo: MorenoS96/kenshimods (Kenshi mod repo). Task: write the missing fixtures first, then fix scripts/validate.sh. Touch ONLY scripts/validate.sh and scripts/test-validate.sh. Do not touch mods/**, scripts/test.sh, scripts/test-records.py, scripts/test-lua-settings.py, .github/**, or any .md file.\n\nResolved (auto) scope decisions, already baked into the steps below — do not re-litigate them:\n- capture stderr on BOTH heredoc substitutions (`2>&1`), not only the Lua one, because the defect is a check that crashes being treated as passing and a crash in either check must FAIL;\n- do NOT add `-type f` to the `find`: a directory named `*.lua` is itself a mod-structure problem that must be reported, so skipping it would hide the bug instead of fixing the root cause;\n- do NOT check the substitution's exit status (`2>&1` already captures every traceback, so the status adds nothing on real paths);\n- do NOT make the gate fail when `python3` is missing — that is a CI setup failure, not a mod problem, and pinning it needs a runner change out of scope here;\n- new fixtures go in scripts/test-validate.sh, not a fifth check script, because case 36 pins that every file in scripts/ appears in a run_check line of test.sh.\n\nThe bug (reproduced on this branch with cwd inside a throwaway tree containing mods/silentlua/AGENTS.md and a DIRECTORY named mods/silentlua/scripts/init/x.lua): validate.sh's Lua check runs `err=$(python3 - \"$lua\" <<'PY' ... PY)` whose open() raises IsADirectoryError; the traceback goes to stderr, err is empty, so the gate prints `OK` and exits 0. Same with `chmod 000` on a real unbalanced .lua file (PermissionError, still OK exit 0). The records check in the same script already reports `FAIL <name>: <path>: invalid JSON: [Errno 21] Is a directory` and exits 1 — the Lua check must behave the same way.\n\nStep 1 - add three fixture cases at the end of scripts/test-validate.sh, after the case 45a/45b block and before the `echo \"-----\"` summary (RUNNER is already run_validate there; use the existing fixture()/check()/check_two() helpers; also add the new rule to the header comment list of pinned behaviours at the top of the file):\n- 46a/46b, one check_two pair:\n  fixture 46a silentlua ; mkdir -p \"$TMP/46a/mods/silentlua/scripts/init/x.lua\"  (a directory whose name ends in .lua)\n  fixture 46b readablelua ; mkdir -p \"$TMP/46b/mods/readablelua/scripts/init\" and write a balanced Lua file, e.g. printf 'function f()\\n  if a then\\n    print(\"hi\")\\n  end\\nend\\n' into it\n  check_two 46a 1 '^FAIL silentlua: .*scripts/init/x\\.lua cannot read Lua file' 46b 0 '^OK$'\n- 47, a records file that is a directory (pins the records path that already behaves correctly):\n  fixture 47 silentrecords ; mkdir -p \"$TMP/47/mods/silentrecords/records/x.json\"\n  run_validate 47 ; check 47 1 '^FAIL silentrecords: .*records/x\\.json: invalid JSON: .*Is a directory'\nRun ./scripts/test-validate.sh BEFORE changing validate.sh and capture the red line (expected: `FAIL 46a/46b: got 0/OK and 0/OK`; 47 passes already; cases 33, 34a and 34b also fail because they run a copy of this repo through test.sh, which now contains the red case).\n\nStep 2 - fix scripts/validate.sh with the smallest change that removes the asymmetry:\n- In BOTH heredoc substitutions, capture stderr: `err=$(python3 - \"$lua\" <<'PY' 2>&1` and `err=$(python3 - \"$rec\" <<'PY' 2>&1` (so any traceback becomes a FAIL line).\n- In the Lua heredoc, wrap the read: `try: src = open(sys.argv[1], encoding=\"utf-8\", errors=\"replace\").read() except OSError as exc: print(\"cannot read Lua file: %s\" % exc); sys.exit(1)`.\nKeep the script stdlib-only and cwd-relative; keep the existing `shortcut:` comment about lupa/luac as the syntax upgrade path. Do not add `2>&1` anywhere else and do not change any other check.\n\nStep 3 - verify. Measured numbers for the fixed gate on this machine (re-measure them yourself and report them in the commit message):\n  ./scripts/test.sh                                  -> 4 checks, 4 green, exit 0\n  ./scripts/test-validate.sh                         -> 48 passed, 0 failed, exit 0\n  KENSHIMOD_NO_SELFTEST=1 ./scripts/test-validate.sh -> 43 passed, 0 failed, exit 0\n  ./scripts/test-records.py                          -> OK: 8 weapons, 12 benches, 13 settings\nAlso confirm by hand in /tmp that a directory named x.lua now prints `FAIL silentlua: mods/silentlua/scripts/init/x.lua cannot read Lua file: [Errno 21] Is a directory: 'mods/silentlua/scripts/init/x.lua'` with exit 1, and that a real unbalanced .lua still prints `block keywords unbalanced (opens=1 ends=0)`. Commit both files on the task branch; do not merge or push to main."
    },
    {
      "id": 2,
      "after": 1,
      "title": "Record the fix: changelog 0.13, README/AGENTS counts, plan note, assumptions, result",
      "prompt": "Repo: MorenoS96/kenshimods. Subtask 1 is already merged on this task branch: scripts/validate.sh now captures stderr (`2>&1`) from both of its Python heredoc checks and the Lua check wraps its open() in try/except OSError, printing `cannot read Lua file: <exc>`, so a crashed check FAILs instead of printing OK. scripts/test-validate.sh gained cases 46a/46b (a directory named scripts/init/x.lua FAILs; a real balanced .lua still OK) and 47 (a records/*.json that is a directory FAILs with 'invalid JSON: ... Is a directory').\n\nYour job is documentation only. Do NOT change any code. Resolved (auto) decisions baked into this prompt: the changelog version is 0.13 dated 2027-01-01 (the 0.12 entry is 2026-12-31); the plan note file is named docs/plans/validate-check-crashes-fail.md; the case/assertion counts must be re-measured by you, not copied from this prompt. Touch ONLY: CHANGELOG-beastforge-weaponry.md, README.md (root), AGENTS.md (root), assumptions.md, result.md, and the new file docs/plans/validate-check-crashes-fail.md. Do NOT touch scripts/**, mods/**, .github/**, or any other doc.\n\nFirst run the suite on the branch yourself and quote the numbers you measure (do not copy estimates from this prompt; these are the numbers measured on a prototype of the change: `./scripts/test.sh` -> `4 checks, 4 green` exit 0; `./scripts/test-validate.sh` -> `48 passed, 0 failed`; `KENSHIMOD_NO_SELFTEST=1 ./scripts/test-validate.sh` -> `43 passed, 0 failed`; `./scripts/test-records.py` -> `OK: 8 weapons, 12 benches, 13 settings`). Then write:\n1. CHANGELOG-beastforge-weaponry.md: a new `## 0.13 — validate.sh no longer reports OK when one of its own checks crashes (2027-01-01)` entry at the top, in the shape of the 0.10/0.11/0.12 entries: the gap (the two Python heredoc checks captured only stdout, so a crash printed a traceback and still gave `OK`, exit 0), the reproduction against the pre-fix gate in a throwaway tree holding a directory named `mods/silentlua/scripts/init/x.lua` (quote the real traceback plus `OK` / `exit=0`), the red-first fixtures 46a/46b and 47 with the real `FAIL 46a/46b: got 0/OK and 0/OK` line, the fix, and the after-fix output line `FAIL silentlua: mods/silentlua/scripts/init/x.lua cannot read Lua file: [Errno 21] Is a directory: 'mods/silentlua/scripts/init/x.lua'`. Keep the existing 'Still TODO, by a human' bullets (the .mod binary in FCS, real meshes) unchanged.\n2. README.md (root): in the paragraph describing what validate.sh checks, add that a check that crashes (unreadable Lua file, unreadable records file) now reports FAIL instead of OK, and update 'All 45 case numbers - 46 assertions' to the measured case count and assertion count, naming the new cases 46a/46b and 47 alongside the mentions of 33-36, 37-41, 42/43a/43b, 44/45a/45b.\n3. AGENTS.md (root): in the 'Validate & test' section, update the same sentence about validate.sh to include the new rule, and update the case count/assertion count sentence to the measured numbers.\n4. docs/plans/validate-check-crashes-fail.md: a new plan note in the same shape as docs/plans/mod-brief-gate.md and docs/plans/validate-lua-literals.md — what and why, the reproduced evidence (pre-fix OK with exit 0, the red fixtures, the post-fix FAIL line and the suite counts), the decisions (capture stderr on both checks rather than adding `-type f` to the find, because a directory named *.lua is itself a mod-structure problem that must be reported; try/except OSError in the Lua heredoc mirrors the records check; no fifth check script because test.sh case 36 pins the four checks; lupa still not required), the alternatives rejected (checking the substitution exit status; failing when python3 is missing; making test-lua-settings.py fail without lupa; verifying scrap/bench names against BBGoatsBeastforge.mod), and 'Open questions: None'.\n5. assumptions.md: append one line per decision, in the existing 'Resolved (auto): ... - ... (why)' style, covering at least: stderr captured on both heredocs rather than only the Lua one; the Lua open() wrapped in try/except while records already had it; exit status not checked (2>&1 already captures every traceback); missing python3 left out of scope; fixture names silentlua/silentrecords because the FAIL regex anchors on them; the 0.13 date taken as 2027-01-01.\n6. result.md: rewrite as this job's record - the chosen step (close the silent-crash gap in the gate) and why it was the logical next one (every remaining changelog TODO is human-only per AGENTS.md rule 2: the FCS .mod binary and real meshes; the last agent-doable items were 0.10, 0.11 and 0.12), the reproduction, the red fixtures, the green post-fix suite output, and the explicit note that no Kenshi, FCS or Lua runtime was needed for this change.\n\nVerify `./scripts/test.sh` prints `4 checks, 4 green` before committing, and commit on the task branch. Do not merge or push to main."
    }
  ]
}
```
