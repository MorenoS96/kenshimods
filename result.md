# result — docs step: recording the bench-mesh fix (CHANGELOG 0.11)

Files touched: `CHANGELOG-beastforge-weaponry.md`, `README.md`, `AGENTS.md`,
`mods/beastforge-weaponry/README.md`, `assumptions.md`, `result.md`,
`docs/plans/beastforge-bench-mesh-resolution.md`, `docs/plans/validate-lua-literals.md`.
Nothing under `scripts/`, `.github/`, `mods/**/records/`, any settings file or any `.lua`
was changed — this step is documentation only.

## Which step this is, and why it was the logical next one

`docs/plans/beastforge-bench-mesh-resolution.md` splits the job in two. Subtask 1 (already merged
on this branch, commit `431972d`) wrote fixtures 42 and 43a/43b first, showed them red, then
implemented the resolver in `scripts/test-records.py`. Subtask 2 is this one: record the fix where
the repo keeps its record — the changelog, the two READMEs, AGENTS.md, the plan notes, assumptions
and this file. It is sequenced after 1 because it quotes 1's real terminal output.

Why this was the step to take at all: the repo's remaining roadmap is almost entirely human work.
`CHANGELOG-beastforge-weaponry.md` §0.10 listed exactly one "Still TODO, for a later job (not
human-only)" item — `test-records.py` skipping the six Beastforge bench meshes — and
`docs/plans/validate-lua-literals.md` had the same paragraph under "Follow-up for a later job".
Everything else in those two files, and in the mod README, is FCS/asset work: build the
`beastforge-weaponry.mod` binary in the FCS and supply real meshes instead of vanilla placeholders.
The FCS is a Windows GUI app under Proton and there is no Lua interpreter here (AGENTS.md rule 2),
so those stay with a human. Closing the bench-mesh gap is the only agent-doable item left, and
subtask 1 closed it; this step makes the record match the code.

## The bug, reproduced (not read from the code)

Before the fix, `test-records.py` did `if b["mesh"].startswith("./mods/BBGoatsBeastforge"): continue`
inside the bench loop, so six of the twelve benches were never stat'd. Their meshes live in the Steam
Workshop download (`~/.local/share/Steam/steamapps/workshop/content/233860/3282759164/Buildings/Meshes/`),
not under the game's `mods/` folder — the game install's `mods/` contains only `automatic-gates/`
and `readme.txt`.

Run against the code as of commit `75e46e9`, on a copy of the repo next to a copy of the Workshop
tree with `Garrutable.mesh` removed, and with the bench record pointing at a mesh that exists
 nowhere:

```
$ sed -i 's/Garrutable\.mesh/DoesNotExistTable.mesh' mods/beastforge-weaponry/records/benches.json
$ KENSHI_WORKSHOP_DIR=/tmp/bf-proof/workshop/233860 python3 scripts/test-records.py
OK: 8 weapons, 12 benches, 13 settings
exit=0
```

The same tree with the resolver on this branch:

```
$ KENSHI_WORKSHOP_DIR=/tmp/bf-proof/workshop/233860 python3 scripts/test-records.py
FAIL
  bench Garru Armour Crafting Bench: mesh ./mods/BBGoatsBeastforge/Buildings/Meshes/DoesNotExistTable.mesh is not in the game install or the Beastforge Workshop download
exit=1
```

Subtask 1 pinned this with fixtures, written red first:

```
$ bash scripts/test-validate.sh          # against the unfixed test-records.py
FAIL 42: expected exit 1 matching /^FAIL$/, got exit 0: OK: 8 weapons, 12 benches, 13 settings
…
40 passed, 4 failed
exit=1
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
PASS 41a + 41b
PASS 42
PASS 43a + 43b
-----
44 passed, 0 failed
exit=0              # 43 case numbers, 44 PASS lines

$ python3 scripts/test-records.py
OK: 8 weapons, 12 benches, 13 settings
exit=0              # all six Beastforge meshes stat'd from the real Workshop download

$ KENSHIMOD_NO_SELFTEST=1 ./scripts/test-validate.sh
39 passed, 0 failed
```

The counts written into README.md, AGENTS.md, CHANGELOG 0.11 and the plan note are these measured
numbers: 43 case numbers / 44 assertions (case 34 prints two `check` lines; the 15a/15b, 18a/18b,
24a/24b, 27a/27b, 29a/29b, 32a/32b, 38a/38b, 40a/40b, 41a/41b and 43a/43b pairs each print one
`check_two` line), up from 41/42.

## What the docs now say

- **CHANGELOG 0.11** (new entry at the top): the gap, the before/after reproduction above, the
  resolver (`mesh_paths()` yields the game root plus `<WORKSHOP>/<id>/<rest>` for a
  `mods/<name>/…` path in `WORKSHOP_MODS`), the hardcoded Workshop id, the `KENSHI_GAME_DIR` /
  `KENSHI_WORKSHOP_DIR` overrides, the silent skip when neither tree exists, and fixtures 42 and
  43a/43b. The 0.10 entry's "Still TODO, for a later job (not human-only)" bullet now says it is
  done in 0.11; the human-only TODO bullets (the `.mod` binary, real meshes) are unchanged.
- **README.md / AGENTS.md**: 43 case numbers / 44 assertions; `test-validate.sh` is described as
  pinning `validate.sh`, `test.sh` (cases 33–36) and `test-records.py`'s mesh resolution (42,
  43a/43b); the mesh check is described as "weapon and bench meshes are checked against the game
  install, and `./mods/<mod>/...` paths are also resolved against the Steam Workshop download; the
  whole check is skipped when neither tree is present".
- **mods/beastforge-weaponry/README.md**: the Checks block no longer says the six armour benches
  "point at the Workshop Beastforge mod folder and are not checked"; they are checked against the
  Workshop download (id 3282759164) and skipped when it is absent.
- **docs/plans/beastforge-bench-mesh-resolution.md**: the plan note already existed (planning commit
  `75e46e9`); this step added the evidence block and the measured "Done when" checklist, matching the
  shape of `docs/plans/validate-lua-literals.md`.
- **docs/plans/validate-lua-literals.md**: its follow-up paragraph is now "Follow-up for a later job
  — done in 0.11" and links to the new plan note.
- **assumptions.md**: the "deliberately out of scope" bullet is retired; the decisions (hardcoded id,
  env-var names, fixtures in `test-validate.sh`, skip when neither root exists) are listed there.

`mods/beastforge-weaponry/AGENTS.md` was left alone — it does not mention mesh checking.

## No Kenshi, FCS or Lua runtime was needed

The resolver is stdlib Python and the fixtures are bash against temp directories, so nothing in this
job runs the game, the FCS or a Lua interpreter — only `ls`, `cp`, `sed` and `python3`. The FCS
`.mod` binary (AGENTS.md rule 2) and real mesh art remain human steps.
