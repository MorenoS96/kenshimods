# AGENTS.md — instructions for agents working on this repo

This repo develops Kenshi mods. Read `docs/` for the full research; this file
is the short operating contract.

## Layout

```
docs/                    # research: mod format, FCS, KenshiLua API, load order
mods/<modname>/          # one directory per mod, mirrors the game's mods/ layout
  <modname>.mod          # FCS data file — a regular FILE, binary; created by a human in FCS
  scripts/init/*.lua     # KenshiLua scripts, auto-run on game start
  scripts/*.lua          # helper scripts, required from init
  <settings>.txt         # user tunables: KEY=value, one per line, # comments only
  <mirrored data paths>  # asset overrides, e.g. items/... or buildings/...
scripts/test.sh          # run all checks; MUST pass before any PR
scripts/validate.sh      # structure check; MUST pass before any PR
scripts/test-validate.sh # fixture tests for validate.sh
```

## Environment — Kenshi toolchain is installed on this machine

Absolute paths, all verified to exist:

| What | Path |
|---|---|
| Game install | `/home/morenoschuenemann/.local/share/Steam/steamapps/common/Kenshi/` |
| FCS editor | `/home/morenoschuenemann/.local/share/Steam/steamapps/common/Kenshi/forgotten construction set.exe` |
| Official FCS manual | `/home/morenoschuenemann/.local/share/Steam/steamapps/common/Kenshi/Using the FCS.pdf` |
| Mods directory (install target) | `/home/morenoschuenemann/.local/share/Steam/steamapps/common/Kenshi/mods/` |
| Steam Workshop downloads | `/home/morenoschuenemann/.local/share/Steam/steamapps/workshop/content/233860/` (Beastforge = `3282759164`) |
| RE_Kenshi loader | `/home/morenoschuenemann/.local/share/Steam/steamapps/common/Kenshi/RE_Kenshi/` |
| BEEP mod manager | `/home/morenoschuenemann/.local/share/Steam/steamapps/common/Kenshi/beepModManager/kenshi-mod-manager` |

Modding guides in this repo (absolute, so they resolve from any cwd):

- `/home/morenoschuenemann/Projects/kenshimods/docs/mod-basics.md`
- `/home/morenoschuenemann/Projects/kenshimods/docs/fcs-guide.md`
- `/home/morenoschuenemann/Projects/kenshimods/docs/kenshilua-scripting.md`
- `/home/morenoschuenemann/Projects/kenshimods/docs/installed-mods.md`

## Rules

1. Never modify the game's `data/` or `save/` folders. Installing a mod for
   testing means copying a `mods/<name>/` directory into the game's `mods/`
   directory shown above — that is allowed.
2. The FCS is a Windows GUI app (runs under Proton) and cannot be driven
   headlessly; there is no Lua interpreter installed either. Do not stop
   because of that: the agent deliverable is the **record spec**
   (`records/*.json` describing items/buildings to create), the Lua scripts,
   the settings file and docs. A human runs FCS afterwards to produce the
   binary `.mod`. Note this in `result.md`.
3. Every mod directory must have a `AGENTS.md` brief describing the idea.
4. Completion criterion is checkable: files exist, `./scripts/test.sh`
   passes, PR opened. A branch with no commits is a failed job — if you must
   stop, commit `result.md` explaining the blocker and open the PR anyway.

## Validate & test

```sh
./scripts/test.sh            # runs every check below in one command
./scripts/validate.sh        # structure check; MUST pass before any PR
./scripts/test-validate.sh   # fixture tests for validate.sh
./scripts/test-records.py    # checks records/*.json are complete and consistent, and that
./scripts/test-lua-settings.py # behaviour test for the Beastforge settings reader
```

`test.sh` cds to the repo root, runs all four in that order, prints a per-check
`GREEN`/`RED` line and a `4 checks, 4 green` summary, and exits 1 if any check
fails; the GitHub Actions workflow runs it on every push and pull request, and
`test-validate.sh` cases 33–36 pin this behaviour.
`validate.sh` checks each `mods/<name>/`: has either a `.mod`, `scripts/init/*.lua` or
`records/*.json`; has a non-empty `AGENTS.md` brief (rule 3, added in 0.12 — a zero-byte
`AGENTS.md` is not a brief); settings files are only blank lines, whole-line `#` comments,
or `KEY = value` lines with no `#` in the value; every non-empty Lua file has
balanced `end`/`then`/`do` blocks and no unfinished string, long-comment or long-string literal.
Since 0.13 a check that crashes — an unreadable Lua file, an unreadable `records/*.json` or a settings
file `grep` cannot read — reports `FAIL` rather than `OK`: both Python heredocs capture stderr, the
Lua check prints `cannot read Lua file: <reason>` instead of dying with an unseen traceback, and the
settings loop prints `cannot read settings file: <reason>` when `grep` exits 2. Since 0.14 the brief
check reads the brief too: a `AGENTS.md` that is a directory or that `cat` cannot open reports
`cannot read brief: <reason>`, and a brief of only spaces and tabs reports the same
`missing a non-empty AGENTS.md brief (AGENTS.md rule 3)` as a missing one. Rule 3's wording above is
unchanged — the gate just stops accepting bytes that are not a readable brief. Since 0.15 the
rule-4 evidence check requires a regular **file**: a directory named `*.mod` is not a `.mod`, so a mod
dir holding only a directory called `x.mod` FAILs with `needs a .mod file, scripts/init/*.lua or
records/*.json`, while a real `scripts/init/*.lua` beside that decoy directory still counts (cases
50a/50b).

`test-validate.sh` builds fixture mod dirs in a temp dir, runs `validate.sh`
with cwd there, and prints `PASS`/`FAIL` per case. All 50 case numbers — 52 assertions, since
34 is the pair 34a/34b printed as two lines (38a/38b, 40a/40b, 41a/41b, 43a/43b, 45a/45b, 46a/46b,
48a/48b, 49a/49b and 50a/50b each count as one
`check_two`) — pass and pin the validator's behaviour (records validation — the top level must be an object, at least
one array must be non-empty, every element an object with non-empty `name` and
`string_id`, and a `weapons` array additionally needs `scrap`/`bench`/`skill`, an integer
`scrap_count >= 1` and numeric `cut_mult`/`blunt_mult`/`reach`/`weight_kg`/value —
`KEY = value` settings with `#` comments and blank lines, elseif-aware Lua counting,
unfinished Lua string and long-comment literals (`unfinished string literal at line N`,
`unfinished long comment at line N`, `unfinished long string at line N`), raw newlines inside
short strings (41a/41b), nested settings files, the required `AGENTS.md` brief (44 and 45a/45b),
a directory named `scripts/init/x.lua` FAILing with `cannot read Lua file` (46a/46b), a directory
named `records/x.json` FAILing with `invalid JSON` (47), a directory named `settings.txt` FAILing
with `cannot read settings file` (48a/48b), and a brief that is a directory or unreadable FAILing with
`cannot read brief` while a whitespace-only `AGENTS.md` FAILs as no brief at all (49a/49b, 49c), and
a directory named `x.mod` no longer counting as mod evidence while a real `scripts/init/*.lua` still
does (50a/50b)) —
and cases 42 and 43a/43b pin
`test-records.py`'s mesh resolution: weapon and bench meshes are checked against the game install,
and `./mods/<mod>/...` paths are also resolved against the Steam Workshop download; the whole check
is skipped when neither tree is present.
`test-lua-settings.py` runs the Beastforge init script in `lupa` (parsing, clamping,
the startup report) and prints `SKIP`, exiting 0, when `lupa` is not installed.
