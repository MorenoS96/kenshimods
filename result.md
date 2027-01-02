# result — 0.15: a directory named x.mod is no longer mod evidence

## The step chosen

`scripts/validate.sh`'s check 1 decided whether a `mods/<name>/` directory had *any* evidence with
`find "$dir" -name '*.mod' -o -path '*/scripts/init/*.lua' -o -path '*/records/*.json'`, which matches
a **directory** named `x.mod`. Subtask 1 (`5fac90c`) required a regular file —
`find "$dir" -type f \( ... \)` — pinned by new fixtures 50a/50b. This step recorded the change in
`CHANGELOG-beastforge-weaponry.md` (new `## 0.15` entry), `README.md`, `AGENTS.md`,
`mods/beastforge-weaponry/README.md`, the new `docs/plans/mod-evidence-must-be-a-file.md`,
`assumptions.md` and this file. Nothing under `scripts/` was touched.

## Why this is the logical next step

- `docs/plans/brief-gate-reads-the-brief.md` (0.14) rejected `-type f` for this job and named the
  exact adjacent gap: "The `*.mod` case is deferred to a later job that can pin it with its own
  fixtures."
- `assumptions.md` repeats it: "The adjacent gap it would also close — a directory named `x.mod`
  passing check 1 — is deliberately deferred to a later job, one behaviour change per job."
- There is no `ROADMAP.md` or `TODO` file in the repo (checked: `find -iname 'roadmap*' -o -iname
  'todo*'` returns nothing), so `docs/plans/` is the roadmap, and it names this gap.
- Every other changelog `Still TODO, by a human` bullet is out of an agent's reach per AGENTS.md
  rule 2: the `beastforge-weaponry.mod` binary has to be built by hand in the FCS (a Windows GUI app
  under Proton) and real Beastforge meshes need the same editor.
- The gate is bash plus coreutils, so the fix is fully testable headlessly.

## The gap, reproduced (not read from the code)

Gate as of commit `9df65b0`, run with cwd in a throwaway tree (`/tmp/modgap50/tree`) whose only mod dir
is `mods/dirmodonly/` holding an `AGENTS.md` brief and a **directory** named `x.mod`:

```
$ cd /tmp/modgap50/tree && bash pre-0.15-validate.sh
OK
exit=0
```

## Red first

Cases 50a/50b were written into `scripts/test-validate.sh` before the patch and run against the
unpatched gate in a copy of the branch (`/tmp/redrepo50`) with `scripts/validate.sh` checked out at
`9df65b0`:

```
FAIL 50a/50b: got 0/OK and 0/OK
-----
48 passed, 4 failed        # exit 1; 33, 34a and 34b are the usual test.sh collateral
```

50a is the genuine red; 50b (a real `scripts/init/x.lua` beside the decoy directory) already passed
unpatched — that is the guard's purpose. Against the patched gate the same throwaway tree reports:

```
FAIL dirmodonly: needs a .mod file, scripts/init/*.lua or records/*.json
exit=1
```

## Checks run on this branch (measured, not estimated)

```
$ ./scripts/test.sh
== ./scripts/validate.sh
OK
GREEN ./scripts/validate.sh
== ./scripts/test-validate.sh
PASS 49c
PASS 50a + 50b
-----
52 passed, 0 failed
GREEN ./scripts/test-validate.sh
== ./scripts/test-records.py
OK: 8 weapons, 12 benches, 13 settings
GREEN ./scripts/test-records.py
== ./scripts/test-lua-settings.py
PASS ENABLE_GARRU=yes still reports the kept value
-----
19 passed, 0 failed
GREEN ./scripts/test-lua-settings.py
-----
4 checks, 4 green
exit=0

$ ./scripts/test-validate.sh
52 passed, 0 failed            # 50 case numbers, 52 assertions; was 49 case numbers / 51 assertions
exit=0

$ KENSHIMOD_NO_SELFTEST=1 ./scripts/test-validate.sh
47 passed, 0 failed            # was 46
exit=0

$ ./scripts/test-records.py
OK: 8 weapons, 12 benches, 13 settings

$ ./scripts/test-lua-settings.py
19 passed, 0 failed            # lupa present on this machine

$ bash scripts/validate.sh     # the real repo, mods/ untouched
OK
exit=0
```

The prompt's figures (50 case numbers / 52 PASS lines, 46 → 47 under `KENSHIMOD_NO_SELFTEST=1`,
`4 checks, 4 green`) match what was measured here, so nothing in the docs had to be corrected.
Suite time on this machine: 9.22 s / 8.68 s / 8.34 s for `test-validate.sh`, 8.58 s for `test.sh`.

## Still a human step

No Kenshi, FCS or Lua runtime was used in this job — the gate is bash and coreutils and the fixtures
are shell. A human still has to build `mods/beastforge-weaponry/beastforge-weaponry.mod` in the
Forgotten Construction Set, and the records still reference vanilla placeholder meshes instead of real
Beastforge meshes (AGENTS.md rule 2). Those are the changelog's remaining "Still TODO, by a human"
bullets, unchanged in 0.15.

## Follow-ups left for the next job

Recorded in `docs/plans/mod-evidence-must-be-a-file.md`: an empty `scripts/init/x.lua` as the only
evidence still passes check 1 (measured: brief + zero-byte `scripts/init/x.lua` prints `OK`, exit 0,
and the Lua loop skips it with `-size +0`); and three stale docs —
`docs/kenshilua-scripting.md`'s "API surface" table naming `BindingsReference.md` and friends that are
not in `docs/`, CHANGELOG 0.3 citing `mods/beastforge-weaponry_settings.txt` while the file is at
`mods/beastforge-weaponry/beastforge-weaponry_settings.txt`, and
`docs/plans/validate-records-fixtures.md` still saying `test.sh` has no test (closed by 0.9, cases
33–36).
