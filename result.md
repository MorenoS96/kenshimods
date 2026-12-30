# result — `scripts/test-records.py` now resolves the six Beastforge armour-bench meshes (fixtures 42, 43a/43b)

Files touched: `scripts/test-validate.sh`, `scripts/test-records.py`. Nothing else
(`validate.sh`, `test.sh`, `test-lua-settings.py`, `mods/**`, docs) was changed.

## What changed

`test-records.py` used to `continue` past every bench whose mesh starts with
`./mods/BBGoatsBeastforge/`, so six of the twelve bench meshes were never checked.
Now both mesh loops use one helper, `mesh_paths(mesh)`, which normalises `\` to `/`,
`normpath`s the path and yields:

1. `<GAME>/<path>` — the game install root, and
2. `<WORKSHOP>/<id>/<rest>` — for a `mods/<name>/...` path whose `<name>` is in
   `WORKSHOP_MODS = {"BBGoatsBeastforge": "3282759164"}`.

A root that is not a directory yields no candidate for that root; the loops run when
*either* root exists, and the check is `not paths or any(os.path.isfile(p) for p in paths)`,
so a mesh is good if it resolves in the game install **or** in the Workshop download.
`GAME` and `WORKSHOP` are overridable with `KENSHI_GAME_DIR` / `KENSHI_WORKSHOP_DIR`
(defaults are the absolute paths in AGENTS.md). The weapon loop keeps its behaviour:
weapon meshes are vanilla `data/...` paths, so they get exactly the game-root candidate
they had before.

## Step 1 — fixtures first, red

`repo_copy` was moved out of the `KENSHIMOD_NO_SELFTEST` guard (cases 42/43 never call
`test.sh`, so no recursion), `run_records <case> [ENV=VAL ...]` was added next to
`run_validate`, `check` gained an optional fourth regex argument, `check_two` gained
optional `ENV=VAL` arguments for case B, and a `RUNNER` global selects the runner.
Header comment updated.

Run against the **unfixed** `test-records.py`:

```
$ bash scripts/test-validate.sh
…
PASS 41a + 41b
FAIL 42: expected exit 1 matching /^FAIL$/, got exit 0: OK: 8 weapons, 12 benches, 13 settings
PASS 43a + 43b
-----
40 passed, 4 failed
exit=1
```

Case 42 is red (the old code exits 0 — the skip). The other three failures are 33, 34a,
34b: each of those runs `test.sh` against a repo copy that now contains the red fixture
42, exactly as the earlier validate-literal rounds did. All four go green once the
resolver lands.

## Step 3 — verification (real output, after the fix)

```
$ bash scripts/test-validate.sh
PASS 42
PASS 43a + 43b
-----
44 passed, 0 failed
exit=0              # 43 case numbers, 44 PASS assertions

$ ./scripts/test.sh
…
GREEN ./scripts/validate.sh
GREEN ./scripts/test-validate.sh
GREEN ./scripts/test-records.py
GREEN ./scripts/test-lua-settings.py
-----
4 checks, 4 green
exit=0

$ python3 scripts/test-records.py
OK: 8 weapons, 12 benches, 13 settings
exit=0              # still green with the real game and the real Workshop download
```

## The new check is real, not a rubber stamp

Same machine, default roots, Workshop tree copied to `/tmp/bf-proof/workshop/233860`
with one mesh removed:

```
$ rm /tmp/bf-proof/workshop/233860/3282759164/Buildings/Meshes/LeviathanBench.mesh
$ KENSHI_WORKSHOP_DIR=/tmp/bf-proof/workshop/233860 python3 scripts/test-records.py
FAIL
  bench Leviathan Armour Crafting Bench: mesh ./mods/BBGoatsBeastforge/Buildings/Meshes/LeviathanBench.mesh is not in the game install or the Beastforge Workshop download
exit=1

$ # mesh put back
$ KENSHI_WORKSHOP_DIR=/tmp/bf-proof/workshop/233860 python3 scripts/test-records.py
OK: 8 weapons, 12 benches, 13 settings
exit=0
```

And with an existing-but-empty Workshop directory (so none of the six can resolve, while
the game root still resolves the vanilla meshes):

```
$ mkdir -p /tmp/empty-workshop && KENSHI_WORKSHOP_DIR=/tmp/empty-workshop python3 scripts/test-records.py
FAIL
  bench Bonedog Armour Crafting Bench: mesh ./mods/BBGoatsBeastforge/Buildings/Meshes/Bonedogtable.mesh …
  bench Beakthing Armour Crafting Bench: … Beakbench.mesh …
  bench Garru Armour Crafting Bench: … Garrutable.mesh …
  bench Skimmer Armour Crafting Bench: … Skimmerbench.mesh …
  bench Turtle Armour Crafting Bench: … Turtable.mesh …
  bench Leviathan Armour Crafting Bench: … LeviathanBench.mesh …
exit=1
```

i.e. all six armour benches are actually checked, and all six do exist in
`/home/morenoschuenemann/.local/share/Steam/steamapps/workshop/content/233860/3282759164/Buildings/Meshes/`
(Beakbench, Bonedogtable, Garrutable, LeviathanBench, Skimmerbench, Turtable).

## Decisions and assumptions (this step's file list excluded `assumptions.md`)

- The resolver checks both roots for every mesh, so a user who installed Beastforge into
  the game's own `mods/` folder (BEEP/Workshop-installed layout) also passes.
- `KENSHI_GAME_DIR` / `KENSHI_WORKSHOP_DIR` env overrides exist so the fixtures can point
  the resolver at a temp tree; without them the AGENTS.md absolute paths are used.
- The fixture copies the five *other* real meshes from the Workshop download; if that
  download is absent (CI), it writes placeholder files with the same names instead, so
  case 42 still FAILs on the one missing mesh.
- Case 43a/43b is one `check_two`, hence 43 case numbers and 44 assertions. 43b asserts
  exit 0 with the full `OK:` line, which is exactly "no mesh FAIL line": exit 0 means
  zero recorded errors, so the mesh check is provably skipped when neither root exists.
- AGENTS.md, README and the CHANGELOG still say 41 cases / 42 assertions; a docs step owns
  those counts, and this step was restricted to the two scripts.

## Known noise, on purpose

In case 35 (the fixture that deletes `test-records.py` from a repo copy), the nested
`test.sh` run inside that copy now also prints `python3: can't open file … test-records.py`
for fixtures 42/43. Case 35's assertion (`^RED ./scripts/test-records\.py`) still matches,
so the suite is green; the noise is honest — a repo copy without the records test cannot
run the mesh fixtures.

## Not done here

- No `.mod` binary and no mesh files: the FCS is a Windows GUI app under Proton and
  cannot be driven headlessly (AGENTS.md rule 2). The meshes are not vendored into the
  mod; that is named in the `shortcut:` comment as the upgrade path.
