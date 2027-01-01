# result — 0.14: the brief gate now reads the brief

## The step chosen

`scripts/validate.sh`'s AGENTS.md-brief check was the last check in the gate that still passed on
bytes it never opened. Subtask 1 replaced `[ ! -s "$dir"AGENTS.md ]` with a read of the brief, pinned
by fixtures 49a/49b/49c; this step recorded the change in `CHANGELOG-beastforge-weaponry.md` (new
`## 0.14` entry), `README.md`, `AGENTS.md`, `mods/beastforge-weaponry/README.md`,
`docs/plans/brief-gate-reads-the-brief.md`, `assumptions.md` and this file.

## Why this is the logical next step

Every remaining `Still TODO, by a human` bullet in the changelog is out of an agent's reach per
AGENTS.md rule 2: the `beastforge-weaponry.mod` binary has to be built by hand in the FCS (a Windows
GUI app under Proton), and real Beastforge meshes need the same editor. The last agent-doable items
were 0.10 (Lua literals), 0.11 (bench-mesh resolution), 0.12 (the brief rule itself) and 0.13
(crashes reporting FAIL). 0.14 is the same bug class, one check away, in the same script — and it is
fully testable headlessly, since the gate is bash plus coreutils.

## The gap, reproduced (not read from the code)

`scripts/validate.sh` as of `ff92125`, run in a throwaway tree (`/tmp/briefgap2/tree`) with three mod
dirs, each holding a `.mod`: `dirbrief` with `AGENTS.md` as a **directory**, `ws` with six bytes of
spaces and tabs, `perm` with real text and `chmod 000`:

```
$ cd /tmp/briefgap2/tree && bash /tmp/briefgap2/pre-validate.sh
OK
exit=0
```

All three printed OK; `cat` on the third one says `Permission denied`. The gate never opened it.

## Red first

Cases 49a/49b/49c were added to `scripts/test-validate.sh` before the patch and run against the
unpatched gate (branch copy `/tmp/redproof49b`, `scripts/validate.sh` checked out at `ff92125`):

```
FAIL 49a/49b: got 0/OK and 0/OK
FAIL 49c: expected exit 1 matching /^FAIL blankbrief: missing a non-empty AGENTS.md brief \(AGENTS.md rule 3\)$/, got exit 0: OK
-----
46 passed, 5 failed
exit=1
```

The other three reds are 33, 34a and 34b, the `test.sh` collateral the 0.12/0.13 entries already
record. 49a, 49b and 49c are red on their own.

## The fix

The four-line `[ -s ]` check became the read-the-file shape the settings loop already uses (48a/48b):
if the path does not exist, FAIL with the rule-3 message as before; otherwise `cat` it with stderr
captured, FAIL `cannot read brief: <reason>` when `cat` fails (`cat: ` stripped so the path is not
printed twice), and FAIL with the rule-3 message when the content has no non-whitespace character.
`find` was deliberately not given `-type f` — a directory in a mod tree is itself a structure problem
worth reporting, the same decision as 0.13. The same throwaway tree now reports:

```
FAIL dirbrief: mods/dirbrief/AGENTS.md cannot read brief: mods/dirbrief/AGENTS.md: Is a directory
FAIL perm: mods/perm/AGENTS.md cannot read brief: mods/perm/AGENTS.md: Permission denied
FAIL ws: missing a non-empty AGENTS.md brief (AGENTS.md rule 3)
exit=1
```

## Checks run on this branch (measured, not estimated)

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
PASS 49a + 49b
PASS 49c
-----
51 passed, 0 failed            # 49 case numbers, 51 assertions; was 48 case numbers / 49 assertions
exit=0

$ KENSHIMOD_NO_SELFTEST=1 ./scripts/test-validate.sh
46 passed, 0 failed
exit=0

$ ./scripts/test-records.py
OK: 8 weapons, 12 benches, 13 settings

$ ./scripts/test-lua-settings.py
19 passed, 0 failed            # lupa present on this machine

$ bash scripts/validate.sh     # the real repo, mods/ untouched
OK
exit=0
```

Suite time: `test-validate.sh` measured 8.78 s / 9.26 s / 9.27 s on this machine (8.31 s in 0.13);
`./scripts/test.sh` timed 9.43 s.

## Still a human step

No Kenshi, FCS or Lua runtime was needed for this change — the gate is bash and coreutils. But
`mods/beastforge-weaponry/beastforge-weaponry.mod` still has to be built by hand in the Forgotten
Construction Set, and the records still reference vanilla placeholder meshes instead of real
Beastforge meshes (AGENTS.md rule 2). Those are the changelog's remaining "Still TODO, by a human"
bullets.
