# kenshimods

Goal: **create mods for Kenshi** — data mods (FCS `.mod` files), asset overrides, and Lua script mods via KenshiLua/RE_Kenshi.

Game install (Steam/Proton): `~/.local/share/Steam/steamapps/common/Kenshi/`

## Mods in development

| Mod | Status |
|-----|--------|
| [beastforge-weaponry](mods/beastforge-weaponry/README.md) | Record specs (weapons + benches) done; `.mod` still to be built in FCS |

## Validate & test

```sh
./scripts/test.sh            # runs every check below in one command
./scripts/validate.sh         # structure check on every mods/<name>/
./scripts/test-validate.sh    # fixture tests for validate.sh, for test.sh itself,
                              # and for test-records.py's mesh resolution
./scripts/test-records.py     # Beastforge Weaponry records are complete and consistent
./scripts/test-lua-settings.py # Beastforge settings reader, run in lupa
```

CI (`.github/workflows/tests.yml`) runs `./scripts/test.sh` on every push and pull
request, so nothing can merge with a failing check.

`validate.sh` checks that each mod has a `.mod`, `scripts/init/*.lua` or
`records/*.json`, that each mod directory carries a non-empty `AGENTS.md` brief
(AGENTS.md rule 3), that settings files are only blank lines, whole-line `#`
comments, or `KEY=value` lines with no `#` inside the value, and that non-empty
Lua files have balanced block keywords and no unfinished `"..."`, `--[[ ... ]]` or `[=[ ... ]=]` literal.
A check that crashes — an unreadable Lua file, an unreadable `records/*.json` or a settings file
`grep` cannot read — now reports `FAIL` instead of `OK` (0.13), because both Python heredocs capture
their stderr, the Lua check reports `cannot read Lua file: <reason>`, and the settings loop reports
`cannot read settings file: <reason>` when `grep` exits 2. The brief check reads the brief as well
(0.14): a `AGENTS.md` that is a directory or that `cat` cannot open reports `cannot read brief:
<reason>`, and a brief of only spaces and tabs is not a brief — rule 3 asks for a brief describing
the idea, not for bytes on disk. Since 0.15 the evidence rule requires a regular **FILE**: a mod
directory whose only "evidence" is a directory named `x.mod` is reported as missing evidence
(`FAIL <mod>: needs a .mod file, scripts/init/*.lua or records/*.json`), while a real
`scripts/init/*.lua` still counts beside such a decoy directory.
`test-records.py` also checks settings/Lua key coverage (every `KEY` in the settings
file is read by the init script, and vice versa), and weapon and bench meshes are checked
against the game install, and `./mods/<mod>/...` paths are also resolved against the Steam
Workshop download; the whole check is skipped when neither tree is present.
`test-validate.sh` builds temp fixture mods in a temp dir, runs `validate.sh`
against them and prints `PASS`/`FAIL` per case, exiting 0 only when all cases
pass. All 50 case numbers — 52 assertions — currently pass and pin the validator's behaviour, including the unfinished-literal scanner added in 0.10 (cases 37, the 38a/38b pair, 39, the 40a/40b pair and the 41a/41b pair), which reports an unclosed `"..."`, `'...'`, `--[[ ... ]]` or `[=[ ... ]=]` as `unfinished string literal at line N`, `unfinished long comment at line N` or `unfinished long string at line N` instead of blaming a keyword imbalance; cases 33–36 also pin
`test.sh` itself: it runs all four checks from any cwd, a RED check does not stop the run, a
missing check script is reported RED with exit 1, and every check script in `scripts/` is run;
cases 42 and the 43a/43b pair (added in 0.11) pin `test-records.py`'s mesh resolution; and
cases 44 and the 45a/45b pair (added in 0.12) pin the brief rule — a mod dir with a valid
`records/weapons.json` and no `AGENTS.md` FAILs, a one-line brief passes, and a zero-byte
`AGENTS.md` is not a brief; and cases 46a/46b, 47 and 48a/48b (added in 0.13) pin the crash rule — a directory
named `scripts/init/x.lua` FAILs with `cannot read Lua file` while a readable balanced `.lua` still
passes, a directory named `records/x.json` FAILs with `invalid JSON`, and a directory named
`settings.txt` FAILs with `cannot read settings file` instead of printing grep's error and reporting OK;
and cases 49a/49b and 49c (added in 0.14) pin the brief rule the same way — a directory named
`AGENTS.md` and a `chmod 000` brief FAIL with `cannot read brief`, while a brief of only spaces and
tabs FAILs with the rule-3 message; and cases 50a/50b (added in 0.15) pin the mod-evidence rule — a
mod dir whose only evidence is a directory named `x.mod` FAILs, while a real `scripts/init/x.lua`
next to that directory still passes.
`test-lua-settings.py` runs `mods/beastforge-weaponry/scripts/init/beastforge-weaponry.lua`
in `lupa` against a throwaway install folder and checks settings parsing, clamping and
the startup report; it prints `SKIP` and exits 0 when `lupa` is not installed.

## Docs

| Doc | What it covers |
|-----|----------------|
| [docs/mod-basics.md](docs/mod-basics.md) | How Kenshi mods work: `mods/` structure, `.mod` files, data overrides, load order |
| [docs/fcs-guide.md](docs/fcs-guide.md) | Forgotten Construction Set workflow for creating data mods |
| [docs/kenshilua-scripting.md](docs/kenshilua-scripting.md) | Lua scripting mods with RE_Kenshi + KenshiLua |
| [docs/mod-workflow.md](docs/mod-workflow.md) | How we develop, test and package mods in this repo |
| [docs/installed-mods.md](docs/installed-mods.md) | Inventory of what's installed in this Kenshi install |
| [docs/resources.md](docs/resources.md) | Links to wikis, tool repos, references |
