# result — review round: the settings check was still silent (CHANGELOG 0.13)

Files touched: `scripts/validate.sh`, `scripts/test-validate.sh`,
`CHANGELOG-beastforge-weaponry.md`, `README.md`, `AGENTS.md`,
`docs/plans/validate-check-crashes-fail.md`, `assumptions.md`, `result.md`.
Nothing under `mods/`, `.github/` or any other doc was changed.

## Which step this is, and why it was the logical next one

The job was to close the silent-crash gap in the pre-PR gate. Subtask 1 (commit `7a000e4`) fixed two
of the gate's four checks — the Lua heredoc and the `records/*.json` heredoc — so a check that
crashed stopped printing `OK`, and the docs step (commit `cc99fe3`) recorded it as CHANGELOG 0.13.
The review blocked on one thing: the headline was true for two checks, not three. The settings check
is a `grep`, and `if grep -vE '…' "$f" >/dev/null; then` only reacts to exit 0. grep exits 1 when the
file is clean and **2 when the path cannot be read**, so an unreadable settings file printed its own
error and the mod still reported `OK` — exactly the class of case fixtures 46a and 47 were written for.
That is the remaining agent-doable work: every other bullet in the changelog is `Still TODO, by a
human` (the `beastforge-weaponry.mod` binary in the FCS, real Beastforge meshes), which AGENTS.md
rule 2 puts out of an agent's reach.

## The gap, reproduced (not read from the code)

`scripts/validate.sh` as of commit `cc99fe3`, run in a throwaway tree (`/tmp/setgap/tree`) whose mod
dirs each have an `AGENTS.md` brief and a `.mod`, one holding a `chmod 000` `mods/permsettings/settings.txt`
and the other a **directory** named `mods/dirsettings/settings.txt`:

```
$ bash /tmp/redproof48/scripts/validate.sh
grep: mods/dirsettings/settings.txt: Is a directory
grep: mods/permsettings/settings.txt: Permission denied
OK
exit=0
```

Nothing else in the tree is wrong, so the gate says the mod is fine while grep is telling it, in
words nobody reads, that it could not do its job.

## Red first

Cases 48a/48b were written into `scripts/test-validate.sh` before the fix and run against the
unpatched settings loop (branch copy in `/tmp/redproof48`, `scripts/validate.sh` checked out at
`cc99fe3`):

```
FAIL 48a/48b: got 0/OK and 0/OK
-----
45 passed, 4 failed          # exit 1
```

(33, 34a and 34b were red in the same run for the collateral reason the 0.12 entry recorded: they feed
a copy of this repo through `test.sh`, whose inner suite then contains the red case.)

## The fix

Three lines in the settings loop, the same shape as the Lua fix, not a new check: grep's stderr is
captured into `err` and its status into `status`; status 0 still means "a bad line", status 1 "clean",
and status > 1 prints `FAIL <name>: <path> cannot read settings file: <grep's reason>`. `find` was
deliberately not given `-type f` — a directory in a mod tree is itself a structure problem, which is
the reasoning the Lua fix already used. After the fix the same tree reports:

```
FAIL dirsettings: mods/dirsettings/settings.txt cannot read settings file: mods/dirsettings/settings.txt: Is a directory
FAIL permsettings: mods/permsettings/settings.txt cannot read settings file: mods/permsettings/settings.txt: Permission denied
exit=1
```

and every existing settings case (5 `junksettings`, 6 `spacesettings`, 10 `nestedsettings`, 11
`commentsettings`, 18a/18b, 19 `quotedvalue` and the 34 fixture) still FAILs or OKs exactly as before,
which is what the 49-green run shows.

## Checks run on this branch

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
PASS 46a + 46b
PASS 47
PASS 48a + 48b
-----
49 passed, 0 failed
exit=0              # 48 case numbers, 49 PASS lines

$ KENSHIMOD_NO_SELFTEST=1 ./scripts/test-validate.sh
44 passed, 0 failed
exit=0

$ ./scripts/test-records.py
OK: 8 weapons, 12 benches, 13 settings

$ ./scripts/test-lua-settings.py
19 passed, 0 failed
```

Timing, measured three runs of `./scripts/test-validate.sh` on this branch: 7.61 s / 8.34 s / 8.48 s.

## What the docs now say

- **CHANGELOG 0.13**: a new bullet for the settings check — the grep exit-status gap, the pre-fix
  `grep: …: Is a directory` / `OK` / `exit=0` output, the red run (`FAIL 48a/48b: got 0/OK and 0/OK`,
  `45 passed, 4 failed`), the fix, what 48a/48b pin, and the after-fix FAIL lines. The verification
  paragraph now states the measured 49 passed / 48 case numbers and 44 with `KENSHIMOD_NO_SELFTEST=1`.
  The `Still TODO, by a human` bullets are unchanged.
- **README.md / AGENTS.md**: `validate.sh` described as reporting FAIL when any of its checks cannot
  read the file it is checking (Lua, records, settings); counts updated to 48 case numbers / 49
  assertions, with 48a/48b named alongside 33–36, 37–41, 42/43a/43b, 44/45a/45b, 46a/46b and 47.
- **docs/plans/validate-check-crashes-fail.md**: the settings gap added to what-and-why, the evidence,
  the decisions (read grep's status instead of rewriting the loop in Python; no `-type f`), the
  alternatives rejected, and the measured "Done when" list. "Open questions: None" still holds.
- **assumptions.md**: one line per decision taken in this round.

## No Kenshi, FCS or Lua runtime was needed

The gate is bash and coreutils; the fixtures are shell against temp directories. Per AGENTS.md rule 2
the binary `beastforge-weaponry.mod` still has to be built by a human in the FCS, and the records
still use vanilla placeholder meshes until real art exists — both are the `Still TODO, by a human`
items in the changelog.
