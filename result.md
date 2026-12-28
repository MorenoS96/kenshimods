# result — validate.sh no longer FAILs when mods/ is absent or empty

Files touched (only these two, as the step said):

- `scripts/validate.sh`
- `scripts/test-validate.sh`

## The bug, reproduced before the fix

Running the gate from a directory with no `mods/` (bash 5.3.9 on this machine):

```
$ cd /tmp && bash <repo>/scripts/validate.sh
find: ‘mods/*/’: No such file or directory
FAIL *: needs a .mod file, scripts/init/*.lua or records/*.json
find: ‘mods/*/’: No such file or directory
find: ‘mods/*/’: No such file or directory
find: ‘mods/*/’: No such file or directory
find: ‘mods/*/’: No such file or directory
exit=1
```

`for dir in mods/*/; do` does not expand when there is no match, so bash iterates
the literal string `mods/*/`, `basename` yields `*`, and the mod-existence check
fails for a mod that does not exist.

## Red first

Cases 20 (no `mods/` directory at all) and 21 (`mods/` present but empty) were
added before the fix, in the existing fixture style, and failed as expected:

```
$ ./scripts/test-validate.sh   # before the fix
PASS 1 ... PASS 19
FAIL 20: expected exit 0 matching /^OK$/, got exit 1: FAIL *: needs a .mod file, scripts/init/*.lua or records/*.json
FAIL 21: expected exit 0 matching /^OK$/, got exit 1: FAIL *: needs a .mod file, scripts/init/*.lua or records/*.json
-----
19 passed, 2 failed
exit=1
```

## The fix

One line in `scripts/validate.sh`, nothing else changed:

```bash
# nullglob makes mods/*/ expand to nothing when no mod directory exists, instead of
# iterating the literal pattern and FAILing on a mod called '*'.
shopt -s nullglob
```

The settings grammar, the Lua block checker and the records schema check are byte
identical, and no existing fixture's error message wording changed. In
`scripts/test-validate.sh` the duplicated `printf` in case 6 (identical line
written twice to `mods/spacesettings/settings.txt`) was deleted; case 6 still
passes.

## Verification (all four repo checks, run on this branch)

```
$ ./scripts/test-validate.sh
PASS 1
PASS 2
PASS 3
PASS 4
PASS 5
PASS 6
PASS 7
PASS 8
PASS 9
PASS 10
PASS 11
PASS 12
PASS 13
PASS 14
PASS 15a + 15b
PASS 16
PASS 17
PASS 18a + 18b
PASS 19
PASS 20
PASS 21
-----
21 passed, 0 failed
exit=0

$ ./scripts/validate.sh
OK
exit=0

$ cd /tmp && bash <repo>/scripts/validate.sh
OK
exit=0

$ ./scripts/test-records.py
OK: 8 weapons, 12 benches, 13 settings
exit=0

$ ./scripts/test-lua-settings.py
PASS key parity: every settings key is reported
PASS key parity: no reported key is missing from the settings file
PASS report shows ENABLE_LEVIATHAN=0
PASS report shows STANDALONE_MODE=1
PASS report shows clamped DAMAGE_SCALE=2.0
PASS report shows MIN_SMITHING_SKILL=80
PASS bad flag warning keeps the value already in config
PASS UtilityT fallback reports ENABLE_GARRU=0
PASS UtilityT fallback reports the mod folder path
PASS missing settings file warns and uses defaults
PASS LOG_FILE="" writes no report file, not even one named ""
PASS LOG_FILE="" logs no startup-report line
PASS LOG_FILE="custom-report.txt" writes mods/beastforge-weaponry/custom-report.txt, not a file named "custom-report.txt"
PASS LOG_FILE="custom-report.txt" logs the report path
PASS quoted numeric DAMAGE_SCALE="1.5" is parsed as 1.5
PASS inline comment warns that the value is not a number
PASS inline comment keeps the DAMAGE_SCALE default in the report
PASS non-numeric flag warns and keeps the default
PASS ENABLE_GARRU=yes still reports the kept value
-----
19 passed, 0 failed
exit=0
```

## What still needs a human (AGENTS.md rule 2)

Nothing new: the binary `.mod` files still have to be produced in FCS by a human.
This change is pure validator plumbing and is fully covered by the fixtures.
