# Plan — 0.15: check 1's mod evidence has to be a file

## What and why (one paragraph)

`scripts/validate.sh`'s first check asks whether a `mods/<name>/` directory has *any* evidence — a
`.mod`, a `scripts/init/*.lua` or a `records/*.json` — and it matched by name only, so a **directory**
named `x.mod` satisfied it. A mod directory whose entire content is a folder called `x.mod` therefore
passed AGENTS.md rule 4's gate with a bare `OK`. 0.14 rejected `-type f` on the `find` calls for the
Lua and settings loops (a directory inside a mod tree is a structure problem the check that touches it
should name) and explicitly deferred the `*.mod` case to "a later job that can pin it with its own
fixtures"; `assumptions.md` repeats that deferral. This job is that later job: one check, one token,
two fixtures, fully headless, and every other changelog `Still TODO` bullet is human-only (the FCS
`.mod` binary and real meshes, AGENTS.md rule 2).

## Evidence (measured on this branch, subtask 1 commit `5fac90c`)

Baseline before the patch, gate as of `9df65b0`, in a throwaway tree (`/tmp/modgap50/tree`) whose only
mod dir is `mods/dirmodonly/` with an `AGENTS.md` brief and a **directory** named `x.mod`:

```
$ cd /tmp/modgap50/tree && bash pre-0.15-validate.sh
OK
exit=0
```

Red first — cases 50a/50b written into `scripts/test-validate.sh` and run against the unpatched gate
in a copy of the branch (`/tmp/redrepo50`) with `scripts/validate.sh` checked out at `9df65b0`:

```
FAIL 50a/50b: got 0/OK and 0/OK
-----
48 passed, 4 failed          # exit 1; 33, 34a and 34b are the usual test.sh collateral
```

50a is the real red. 50b (a balanced `scripts/init/x.lua` plus the same decoy directory) already
passed unpatched, which is the point of the guard: a genuine `.lua` counts either way.

Green, on this branch:

```
$ ./scripts/test.sh
4 checks, 4 green            exit 0

$ ./scripts/test-validate.sh
PASS 49c
PASS 50a + 50b
-----
52 passed, 0 failed          # 50 case numbers, 52 assertions; was 49 / 51
exit=0

$ KENSHIMOD_NO_SELFTEST=1 ./scripts/test-validate.sh
47 passed, 0 failed          # was 46
exit=0

$ ./scripts/test-records.py
OK: 8 weapons, 12 benches, 13 settings

$ ./scripts/test-lua-settings.py
19 passed, 0 failed          # lupa present on this machine

$ bash scripts/validate.sh   # the real repo
OK                           exit 0

$ cd /tmp/modgap50/tree && bash <patched validate.sh>
FAIL dirmodonly: needs a .mod file, scripts/init/*.lua or records/*.json
exit=1
```

Suite time here: 9.22 s / 8.68 s / 8.34 s for `test-validate.sh`, 8.58 s for `./scripts/test.sh` —
the same order as 0.14's 8.78 s / 9.26 s / 9.27 s.

## Decisions

1. **Only check 1 gets `-type f`.** The settings (`find "$dir" -name '*settings*.txt'`), Lua
   (`find "$dir" -name '*.lua' -size +0`) and records (`find "$dir" -path '*/records/*.json'`) loops
   deliberately still match directory-shaped fixtures — cases 46a, 47 and 48a — so their own checks
   keep reporting `cannot read Lua file`, `invalid JSON` and `cannot read settings file`. Measured:
   all 51 pre-existing assertions stay green after the patch.
2. **Group the `-o` terms.** `find "$dir" -type f \( ... \)`. Written without the parentheses,
   `-type f` binds only to `-name '*.mod'` and the `-path` alternatives stay unfiltered — a one-token
   change that would silently keep half the bug.
3. **The FAIL message is reused word for word.** Fixture 1 already pins `needs a .mod file,
   scripts/init/*.lua or records/*.json`, so no existing assertion moves.
4. **Red first**, as in 0.10–0.14: fixtures land before the patch, their red output goes in the commit
   message and the changelog, then the patch turns them green.
5. **Docs after code**, because every doc quotes counts measured from the patched suite.

## Alternatives rejected

- **Naming the impostor directory in the FAIL message** ("`x.mod` is a directory, not a file").
  Rejected: the message already says "a **.mod file**", and 0.14 set the precedent of reusing the
  pinned wording instead of extending it — the change stays a one-line diff and fixture 1's assertion
  keeps its meaning.
- **Requiring the `.mod` to be non-empty**. Rejected: fixture 6 pins an empty `spacesettings.mod` as
  valid evidence, and rule 4 only says a mod "has … a `.mod`". Making an empty `.mod` a failure would
  be a second behaviour change in one job and would break a pinned case.
- **The full `lupa`/`luac` Lua syntax upgrade** named by `validate.sh`'s own `shortcut:` comment
  ("the upgrade path is compiling every file with lupa in scripts/test-lua-settings.py or running
  `luac -p`"). Rejected here — a separate job; the gate stays bash + coreutils + python3 stdlib.

## Done when

All measured, not estimated, on this branch:

- `./scripts/test.sh` prints `4 checks, 4 green` and exits 0.
- `./scripts/test-validate.sh` prints `52 passed, 0 failed` (50 case numbers, 52 PASS lines) and
  `47 passed, 0 failed` with `KENSHIMOD_NO_SELFTEST=1`.
- 50a FAILs and 50b stays OK against the patched gate, and 50a was shown FAIL-red against `9df65b0`.
- CHANGELOG 0.15, README, AGENTS.md, the mod README, this note, `assumptions.md` and `result.md` carry
  the measured counts, and the `Still TODO, by a human` bullets are unchanged.

## Open questions / follow-ups for the next job

None block this change, but three things were found while reading this gap and are deliberately left
for whoever picks up the next step:

- **An empty `scripts/init/x.lua` as the only evidence still passes check 1.** Measured on the
  patched gate: a mod dir with a brief and a zero-byte `scripts/init/x.lua` prints `OK`, exit 0 —
  check 1's `-path` match counts it, and the Lua loop then skips it with `-size +0`, so nothing is
  ever read. Pinning that (either requiring non-empty evidence, or FAILing when the only evidence is
  an empty file) is a separate behaviour change with its own fixtures.
- **`docs/kenshilua-scripting.md`'s "API surface (docs in the repo's `docs/`)" table** names
  `BindingsReference.md` and friends that do not exist in `docs/` — the table promises repo docs the
  repo never wrote.
- **CHANGELOG 0.3 cites `mods/beastforge-weaponry_settings.txt`** while the file actually lives at
  `mods/beastforge-weaponry/beastforge-weaponry_settings.txt`.
- **`docs/plans/validate-records-fixtures.md` still says "`test.sh` itself still has no test"**, a gap
  closed by 0.9 with cases 33–36. `docs/plans/*` are historical job records, so the stale line was
  left as written for its own job rather than rewritten; a docs sweep can add a "superseded by 0.9"
  pointer.

## plan.json

```json
{
  "task": "validate-check-1-type-f-mod-file",
  "repo": "MorenoS96/kenshimods",
  "summary": "scripts/validate.sh check 1 accepted a directory named x.mod as mod evidence because find -name '*.mod' has no -type filter; require a regular file with -type f and parenthesised -o terms, pin it with fixtures 50a/50b written red first against the gate at 9df65b0, and record it as CHANGELOG 0.15 with the measured counts 49/51 -> 50/52 (46 -> 47 under KENSHIMOD_NO_SELFTEST=1).",
  "subtasks": [
    {"id": 1, "title": "Fixtures 50a/50b, then -type f in validate.sh check 1", "files": ["scripts/validate.sh", "scripts/test-validate.sh"]},
    {"id": 2, "after": 1, "title": "Record 0.15 in the changelog, README, AGENTS.md, mod README, plan note, assumptions, result", "files": ["CHANGELOG-beastforge-weaponry.md", "README.md", "AGENTS.md", "mods/beastforge-weaponry/README.md", "docs/plans/mod-evidence-must-be-a-file.md", "assumptions.md", "result.md"]}
  ]
}
```
