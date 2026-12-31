# result — docs step: recording the brief gate (CHANGELOG 0.12)

Files touched: `CHANGELOG-beastforge-weaponry.md`, `README.md`, `AGENTS.md`,
`mods/beastforge-weaponry/README.md`, `docs/plans/mod-brief-gate.md`, `assumptions.md`,
`result.md`. Nothing under `scripts/`, `.github/`, `mods/**/records/`, any settings file, any
`.lua`, or any `mods/**/AGENTS.md` brief was changed — this step is documentation only.

## Which step this is, and why it was the logical next one

`docs/plans/mod-brief-gate.md` splits the job in two. Subtask 1 (already merged on this branch,
commit `250420f`) added the rule-3 check to `scripts/validate.sh` and pinned it with cases 44 and
the 45a/45b pair. Subtask 2 is this one: record the change where the repo keeps its record — the
changelog, the two READMEs, AGENTS.md, the plan note, assumptions and this file. It is sequenced
after 1 because it quotes 1's real terminal output.

Why closing the rule-3 gap was the step to take at all: the repo's remaining roadmap is almost
entirely human work. Every `Still TODO, by a human` bullet in `CHANGELOG-beastforge-weaponry.md`
(0.10 and 0.11) is the `beastforge-weaponry.mod` binary in the FCS and real Beastforge meshes
instead of vanilla placeholder meshes. The FCS is a Windows GUI app under Proton and there is no
Lua interpreter here (AGENTS.md rule 2), so those stay with a human. The last agent-doable roadmap
items were 0.10 (validate.sh catching unfinished Lua literals) and 0.11 (test-records.py resolving
the six Beastforge bench meshes), both done. What was left that a script could still enforce was
AGENTS.md rule 3 — "Every mod directory must have a `AGENTS.md` brief describing the idea" — which
the gate never checked. This step does not change behaviour; it makes the record match the code.

## The gap, reproduced (not read from the code)

Validator as of commit `9795e6f` (before the gate), run in a throwaway tree containing one mod dir
whose only content is a valid `records/weapons.json`:

```
$ cd /tmp/brief-gap && bash /tmp/pre-fix-validate.sh
OK
exit=0
```

Subtask 1 wrote the fixtures red first. Re-measured here by copying the branch to `/tmp/red-proof`
and checking out `scripts/validate.sh` at `9795e6f` inside that copy, so the gate is absent but the
new cases are present:

```
FAIL 44: expected exit 1 matching '^FAIL nobrief: missing a non-empty AGENTS.md brief \(AGENTS.md rule 3\)$', got exit 0: OK
FAIL 45a/45b: got 0/OK and 0/OK
-----
41 passed, 5 failed
```

(33, 34a and 34b were red too: those cases run a copy of this repo through the unpatched
`validate.sh`, which had no brief to find — `FAIL 33: expected exit 0 matching /^4 checks, 4 green$`,
`got exit 1` and the two 34 lines.) With the gate in place, the rule bites — the brief removed from a
working copy, then restored:

```
$ cp mods/beastforge-weaponry/AGENTS.md /tmp/brief-backup && rm mods/beastforge-weaponry/AGENTS.md
$ bash scripts/validate.sh; echo $?
FAIL beastforge-weaponry: missing a non-empty AGENTS.md brief (AGENTS.md rule 3)
1
$ # brief restored, validate.sh prints OK, exit 0
```

## Checks run on this branch (after the docs edits)

```
$ ./scripts/test.sh
GREEN ./scripts/validate.sh
GREEN ./scripts/test-validate.sh
GREEN ./scripts/test-records.py
GREEN ./scripts/test-lua-settings.py
-----
4 checks, 4 green
exit=0

$ ./scripts/test-validate.sh
PASS 1
…
PASS 43a + 43b
PASS 44
PASS 45a + 45b
-----
46 passed, 0 failed
exit=0              # 45 case numbers, 46 PASS lines

$ KENSHIMOD_NO_SELFTEST=1 ./scripts/test-validate.sh
41 passed, 0 failed
exit=0
```

Timing, measured three runs each: `./scripts/test-validate.sh` 7.16 s / 7.54 s / 7.55 s on the
pre-gate commit `9795e6f` and 8.08 s / 8.08 s / 8.10 s on this branch — the three extra
`validate.sh` fixture runs (case 44, plus both halves of 45a/45b) add about a second.
`./scripts/test.sh` timed 7.2 s / 7.8 s before and 6.7 s / 7.8 s / 8.3 s after: same order, noisy on
this machine. The counts written into README.md, AGENTS.md, CHANGELOG 0.12 and the plan note are
these measured numbers: 45 case numbers / 46 assertions (case 34 prints two `check` lines; the
15a/15b, 18a/18b, 24a/24b, 27a/27b, 29a/29b, 32a/32b, 38a/38b, 40a/40b, 41a/41b, 43a/43b and
45a/45b pairs each print one `check_two` line), up from 43/44 in 0.11.

## What the docs now say

- **CHANGELOG 0.12** (new entry at the top): the gap, the before/after reproduction above, the red
  run, what cases 44 and 45a/45b pin, the `fixture()` change that keeps the older 44 assertions
  green, the `RUNNER=run_validate` reset, the verification output including the real
  `FAIL beastforge-weaponry: missing a non-empty AGENTS.md brief (AGENTS.md rule 3)` line, and the
  `Still TODO, by a human` bullet carried forward unchanged from 0.10/0.11.
- **README.md / AGENTS.md**: `validate.sh` now described as checking that every mod directory has a
  non-empty `AGENTS.md` brief; counts updated to 45 case numbers / 46 assertions; cases 44 and the
  45a/45b pair named alongside 33–36, 37–41 and 42/43a/43b.
- **mods/beastforge-weaponry/README.md**: its Checks section notes that the mod's own `AGENTS.md`
  brief is now required by the gate, and that a `README.md` alone does not satisfy rule 3.
- **docs/plans/mod-brief-gate.md**: the plan note (written in the planning commit `9795e6f`) now
  carries the measured suite-time numbers, an "Alternatives rejected" section (fifth check script,
  accepting `README.md`, pinning `test-records.py`'s consistency rules with fixtures, compiling
  every `.lua` with `lupa`, adding `records/scraps.json`, vendoring meshes) and a
  "Done when — measured on this branch" checklist, matching
  `docs/plans/beastforge-bench-mesh-resolution.md`.
- **assumptions.md**: one line per decision (README is not a brief, zero-byte is not a brief, cases
  in `test-validate.sh` not a fifth script, `fixture()` emits the brief, counts are measured).

## No Kenshi, FCS or Lua runtime was needed

The gate is bash and coreutils, the fixtures are shell against temp directories, and this step
changed only Markdown. Per AGENTS.md rule 2 the binary `beastforge-weaponry.mod` still has to be
built by a human in the FCS, and the records still use vanilla placeholder meshes until real art
exists — both are the `Still TODO, by a human` items in the changelog.
