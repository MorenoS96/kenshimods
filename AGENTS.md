# AGENTS.md — instructions for agents working on this repo

This repo develops Kenshi mods. Read `docs/` for the full research; this file
is the short operating contract.

## Layout

```
docs/                    # research: mod format, FCS, KenshiLua API, load order
mods/<modname>/          # one directory per mod, mirrors the game's mods/ layout
  <modname>.mod          # FCS data file (binary; created by a human in FCS)
  scripts/init/*.lua     # KenshiLua scripts, auto-run on game start
  scripts/*.lua          # helper scripts, required from init
  <settings>.txt         # user tunables, KEY=value lines
  <mirrored data paths>  # asset overrides, e.g. items/... or buildings/...
scripts/validate.sh      # structure check; MUST pass before any PR
```

## Rules

1. Never touch the game install (`~/.local/share/Steam/...`). Everything
   happens inside `mods/`.
2. The environment has no Kenshi, no FCS and no Lua runtime. Do not stop
   because FCS is unavailable: the agent deliverable is the **record spec**
   (`records/*.json` describing items/buildings to create), the Lua scripts,
   the settings file and docs. A human runs FCS later to produce the binary
   `.mod`. State this in `result.md` if relevant.
3. Every mod directory must have a `AGENTS.md` brief describing the idea.
4. Completion criterion is checkable: files exist, `./scripts/validate.sh`
   passes, PR opened. A branch with no commits is a failed job — if you must
   stop, commit `result.md` explaining the blocker and open the PR anyway.

## Validate

```sh
./scripts/validate.sh
./scripts/test-records.py   # checks the records/*.json specs are complete and consistent
```

It checks each `mods/<name>/`: has either a `.mod` or `scripts/init/*.lua`;
settings files are only `KEY=value` or `#` comment lines; every Lua file is
non-empty and its `end`/`then`/`do` blocks balance.
