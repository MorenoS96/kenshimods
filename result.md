# result — the brief gate reads the brief (fixtures 49a/49b/49c)

Files touched: `scripts/validate.sh`, `scripts/test-validate.sh`, `assumptions.md`, `result.md`.
Nothing under `mods/`, `.github/` or `docs/` was changed, and `scripts/test.sh`,
`scripts/test-records.py`, `scripts/test-lua-settings.py` were left alone.

## The gap, reproduced (not read from the code)

`scripts/validate.sh` as of `ff92125`, run in a throwaway tree whose three mod dirs each hold a
`.mod`, one with `AGENTS.md` as a **directory**, one with `AGENTS.md` containing only `   \n\t\n`,
one with real text and `chmod 000`:

```
$ bash scripts/validate.sh
OK
exit=0
$ cat mods/perm/AGENTS.md
cat: mods/perm/AGENTS.md: Permission denied
```

`[ ! -s "$dir"AGENTS.md ]` is false for a directory and for a whitespace-only file, and it never
opens the file, so the unreadable brief is never even noticed. All three print OK.

## Red first

Cases 49a/49b/49c were added to `scripts/test-validate.sh` before the fix and run against the
unpatched gate (`/tmp/redproof49`, `scripts/validate.sh` checked out at `ff92125`, the new
fixtures on top):

```
FAIL 49a/49b: got 0/OK and 0/OK
FAIL 49c: expected exit 1 matching /^FAIL blankbrief: missing a non-empty AGENTS.md brief \(AGENTS.md rule 3\)$/, got exit 0: OK
-----
46 passed, 5 failed
exit=1
```

The three extra reds are 33, 34a and 34b, the collateral effect the 0.12/0.13 entries already
recorded: they feed a copy of the repo through `test.sh`, whose inner suite then contains the red
case. 49a, 49b and 49c are red on their own.

## The fix

The four-line `[ -s ]` check in `validate.sh` becomes the read-the-file shape the settings loop
already uses (cases 46-48): if the path does not exist, FAIL as before; otherwise `cat` it with
stderr captured, FAIL with `cannot read brief: <reason>` when `cat` fails (the `cat: ` prefix is
stripped so the path is not repeated twice), and FAIL with the rule-3 message when the content has
no non-whitespace character. `find` was not given `-type f` — a directory inside a mod tree is
itself a structure problem worth reporting, the same decision as 0.13.

After the fix the same throwaway tree reports:

```
FAIL dirbrief: mods/dirbrief/AGENTS.md cannot read brief: mods/dirbrief/AGENTS.md: Is a directory
FAIL perm: mods/perm/AGENTS.md cannot read brief: mods/perm/AGENTS.md: Permission denied
FAIL ws: missing a non-empty AGENTS.md brief (AGENTS.md rule 3)
exit=1
```

49b's `chmod 000` fixture reads fine on this machine only because fixtures run as an ordinary user
(uid 1000); it was reproduced by hand and pinned as written. If a future runner executes fixtures
as root, 49b would need the directory-shaped variant — 49a is the load-bearing assertion.

## Checks run on this branch

```
$ ./scripts/test-validate.sh
PASS 48a + 48b
PASS 49a + 49b
PASS 49c
-----
51 passed, 0 failed
exit=0              # 49 case numbers, 51 PASS lines

$ KENSHIMOD_NO_SELFTEST=1 ./scripts/test-validate.sh
46 passed, 0 failed
exit=0

$ ./scripts/test.sh
GREEN ./scripts/validate.sh
GREEN ./scripts/test-validate.sh
GREEN ./scripts/test-records.py
GREEN ./scripts/test-lua-settings.py
-----
4 checks, 4 green
exit=0

$ bash scripts/validate.sh          # the real repo, mods/ untouched
OK
exit=0
```

## Not done here

- `AGENTS.md`, `README.md` and `CHANGELOG-beastforge-weaponry.md` still say 48 case numbers / 49
  assertions; the step restricted the change to the two scripts, so the counts belong to the docs
  step.
- No Kenshi, FCS or Lua runtime was needed: the gate is bash and coreutils. The binary
  `beastforge-weaponry.mod` and real meshes stay human steps (AGENTS.md rule 2).
