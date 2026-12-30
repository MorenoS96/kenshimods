# Plan — one command that runs every repo check, run it in CI

Record of what landed for `repo-test-harness-and-ci` (the full planning record, with
the subtask breakdown and `plan.json`, is in
[repo-test-harness-and-ci.md](repo-test-harness-and-ci.md)).

## What and why (one paragraph)

AGENTS.md rule 4 makes `./scripts/validate.sh` a hard pre-PR gate, but the repo has
**four** checks and no command that runs them together, and nothing ran them
automatically (no `.github/` anywhere in the tracked files). Three of the four are
cwd-dependent, so a contributor who runs them from anywhere other than the repo root
gets a false failure. The smallest thing that makes the existing tests actually
protect the repo is a harness: `scripts/test.sh` runs all four checks in one command
from any cwd, `.github/workflows/tests.yml` runs it on every push and pull request,
and one reproduced false FAIL in the gate — `FAIL *` when `mods/` does not exist — is
fixed so a checkout with no mods passes. No Kenshi, FCS or Lua runtime is needed for
any of it.

## Evidence (run, not read)

Before the harness, from `/tmp` against the repo (the four runs the plan was written
from):

```
$ cd /tmp && bash <repo>/scripts/validate.sh
find: ‘mods/*/’: No such file or directory
FAIL *: needs a .mod file, scripts/init/*.lua or records/*.json      -> exit 1
$ cd /tmp && python3 <repo>/scripts/test-records.py
FileNotFoundError: [Errno 2] No such file or directory: 'mods/beastforge-weaponry/records/weapons.json'  -> exit 1
$ cd /tmp && python3 <repo>/scripts/test-lua-settings.py
FileNotFoundError: [Errno 2] No such file or directory: 'mods/beastforge-weaponry/scripts/init/beastforge-weaponry.lua'  -> exit 1
$ cd /tmp && bash <repo>/scripts/test-validate.sh
21 passed, 0 failed                                                  -> exit 0
```

Only `test-validate.sh` survived because it resolves its own script directory. After
the harness, re-run on this branch:

```
./scripts/validate.sh         -> OK                  exit 0
./scripts/test-validate.sh    -> 21 passed, 0 failed exit 0
./scripts/test-records.py     -> OK: 8 weapons, 12 benches, 13 settings exit 0
./scripts/test-lua-settings.py-> 19 passed, 0 failed  exit 0   (lupa 2.9 installed)
./scripts/test.sh             -> 4 checks, 4 green   exit 0
cd /tmp && <repo>/scripts/test.sh -> 4 checks, 4 green exit 0
```

The `FAIL *` line came from `for dir in mods/*/; do` not expanding when there is no
match: bash iterates the literal `mods/*/`, `basename` gives `*`, and the mod-existence
check fails for a mod that does not exist.

## Design decisions

- **`test.sh` does the `cd`, `validate.sh` stays cwd-relative.** `test-validate.sh` runs
  `validate.sh` with cwd inside each fixture temp dir; making the gate resolve its own
  repo root would break all 21 fixtures.
- **Order: `validate.sh` first.** Rule 4's structure gate is reported before the deeper
  checks.
- **All four checks run even after a failure**, so one run shows every problem; the exit
  code is 1 if any check failed.
- **CI does not fail when `lupa` is missing.** `test-lua-settings.py` already prints
  `SKIP` and exits 0, so the workflow installs `lupa` with `continue-on-error: true`
  and the run passes either way.
- **No fixture suite for `test.sh` itself** — now closed by cases 33–36 of
  `scripts/test-validate.sh` (see `docs/plans/test-sh-self-tests.md`). Every check it runs is
  pinned by its own tests, and the harness itself is now pinned: it runs all four checks from
  any cwd, keeps going after a RED check, reports a missing check script as RED with exit 1,
  and lists every check script in `scripts/`.
- **Docs stay per-mod**: the change is recorded in `CHANGELOG-beastforge-weaponry.md`
  (the repo's only changelog) plus this note, and `docs/mod-workflow.md` names no
  commands, so it is untouched.

## Open questions

None. The harness, the CI workflow and the empty-`mods/` fix are all implemented and
green on this branch.

## Human-only follow-ups, unchanged by this job

- Build `beastforge-weaponry.mod` in the FCS (AGENTS.md rule 2 — the FCS is a Windows
  GUI app under Proton and cannot be driven headlessly).
- Replace the vanilla placeholder meshes in `records/weapons.json` and
  `records/benches.json` with real Beastforge art.
