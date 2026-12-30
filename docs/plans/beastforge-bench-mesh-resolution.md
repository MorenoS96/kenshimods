# Plan — make `scripts/test-records.py` check the six Beastforge bench meshes

## What and why (one paragraph)

`scripts/test-records.py` is the record-spec gate: it verifies that every weapon
placeholder mesh and every *standalone* bench mesh referenced in
`mods/beastforge-weaponry/records/*.json` is a real file in the installed game, but it
`continue`s past the six Beastforge armour benches because their `./mods/BBGoatsBeastforge/Buildings/Meshes/*.mesh`
paths live in the Steam Workshop download (`…/workshop/content/233860/3282759164/`), not under
the game's `mods/` folder. Reproduced on this machine: renaming `Garrutable.mesh` in a throwaway
copy of the repo leaves both `./scripts/validate.sh` and `./scripts/test-records.py` printing `OK`
with exit 0 — a bench whose mesh does not exist anywhere ships unnoticed. Closing that gap is the
smallest remaining agent-doable item in the repo: `CHANGELOG-beastforge-weaponry.md` §"Still TODO,
for a later job (not human-only)" names exactly this, `docs/plans/validate-lua-literals.md` §"Follow-up
for a later job" names it too, and `assumptions.md` records it as deliberately out of scope. Every
other open item is human-only (build the `.mod` in FCS, supply real meshes — AGENTS.md rule 2).

## Evidence (run, not read)

Before the fix (code as of commit `75e46e9`), in a copy of the repo next to a copy of the Workshop
tree with `Garrutable.mesh` removed and the bench record renamed to a mesh that does not exist
anywhere:

```
$ cd /tmp/bf-proof/repo && KENSHI_WORKSHOP_DIR=/tmp/bf-proof/workshop/233860 python3 scripts/test-records.py
OK: 8 weapons, 12 benches, 13 settings          # exit 0 — the bad bench was never stat'd
```

The same tree after the resolver:

```
FAIL
  bench Garru Armour Crafting Bench: mesh ./mods/BBGoatsBeastforge/Buildings/Meshes/DoesNotExistTable.mesh is not in the game install or the Beastforge Workshop download
exit=1
```

The fixtures were written first and shown red against the unfixed script:

```
FAIL 42: expected exit 1 matching /^FAIL$/, got exit 0: OK: 8 weapons, 12 benches, 13 settings
```

and the whole gate on this branch:

```
./scripts/validate.sh          -> OK                                       exit 0
./scripts/test-validate.sh     -> 44 passed, 0 failed                      exit 0
./scripts/test-records.py      -> OK: 8 weapons, 12 benches, 13 settings   exit 0
./scripts/test-lua-settings.py -> 19 passed, 0 failed (lupa 2.9)           exit 0
./scripts/test.sh              -> 4 checks, 4 green                        exit 0
```

`test-validate.sh` prints `PASS 1` … `PASS 43a + 43b`: 43 case numbers, 44 assertions — case 34 is
two separate `check` calls (`PASS 34a`, `PASS 34b`) while the 15a/15b, 18a/18b, 24a/24b, 27a/27b,
29a/29b, 32a/32b, 38a/38b, 40a/40b, 41a/41b and 43a/43b pairs each print one `check_two` line. With
`KENSHIMOD_NO_SELFTEST=1` the suite prints `39 passed, 0 failed`.

## Design decisions

1. **One resolver, used by both mesh loops.** `./mods/<ModName>/…` is resolved against the Workshop
   download root as well as the game root; everything else (`.\data\…` vanilla paths) resolves
   against the game root as it does today. Backslashes are normalised to `/` first, as the weapon
   loop already does. Path comparison stays case-sensitive — the six real filenames
   (`Beakbench.mesh Bonedogtable.mesh Garrutable.mesh LeviathanBench.mesh Skimmerbench.mesh Turtable.mesh`)
   match `records/benches.json` exactly, verified by `ls`.
2. **Hardcode the Workshop id, do not search.** `WORKSHOP_MODS = {"BBGoatsBeastforge": "3282759164"}`
   with a one-line comment; the id is already recorded in `AGENTS.md`, the mod README and the changelog.
   A recursive scan of ~250 download folders is slower and less predictable. Unknown mod names fall
   back to the game root, which is how a mod the human copies into `mods/` behaves.
3. **Make both roots env-overridable** — `KENSHI_GAME_DIR` and `KENSHI_WORKSHOP_DIR`, defaulting to
   the absolute paths AGENTS.md documents. This is the only way to make the new fixtures
   machine-independent (CI has no Kenshi and no Workshop content).
4. **Skip silently when neither root exists**, keeping CI green, and keep a `shortcut:` comment naming
   the upgrade path (vendor the meshes inside the mod folder). A bench whose mesh resolves in neither
   root is a FAIL that names the bench.
5. **No fifth check script.** New cases go in `scripts/test-validate.sh`, per the precedent in
   `docs/plans/validate-records-fixtures.md`; case 36 asserts every file in `scripts/` appears in a
   `run_check` line of `test.sh`, so a new script would force edits to `test.sh`, cases 33/34a and
   four docs. `test-validate.sh` is already the repo's fixture harness (it pins `test.sh` in 33–36),
   so it also pins `test-records.py`'s mesh resolution.
6. **Move `repo_copy()` out of the `KENSHIMOD_NO_SELFTEST` guard** so cases 42/43 can use it. Those
   cases run `test-records.py` directly, never `test.sh`, so there is no recursion risk.

## Subtasks

1. **Pin the bench-mesh rule with fixtures, then resolve Workshop paths in `test-records.py`**
   (no dependencies). Files: `scripts/test-records.py`, `scripts/test-validate.sh` only.
   Write cases **42** and **43a/43b** first, show them red against the current `test-records.py`
   (case 42 currently exits 0), then implement the resolver and show them green.
2. **Record the change in the docs** (`after: 1`, because it quotes case 1's real output). Files:
   `CHANGELOG-beastforge-weaponry.md` (new `## 0.11` entry at the top, retire the "Still TODO, for a
   later job (not human-only)" line), `README.md`, `AGENTS.md` (41→43 case numbers, 42→44 assertions),
   `mods/beastforge-weaponry/README.md` (the "are not checked" sentence), `assumptions.md`,
   `result.md`, and a new `docs/plans/beastforge-bench-mesh-resolution.md` in the existing plan-note
   shape; also mark the follow-up in `docs/plans/validate-lua-literals.md` as done. Must not touch
   `scripts/**`.

## Resolved (auto) — ambiguities and the decision taken

- **Where do the six bench mesh paths resolve?** Resolved (auto): the Workshop download
  `steamapps/workshop/content/233860/3282759164/Buildings/Meshes/` — confirmed by `ls` of that
  folder and by the game's `mods/` containing only `automatic-gates/` and `readme.txt`.
- **Hardcode the id or search for `BBGoatsBeastforge.mod`?** Resolved (auto): hardcode it in a dict;
  `find` shows exactly one download holds it, and the id is already documented in the repo.
- **Vendor the six meshes into the mod folder instead?** Resolved (auto): no — that duplicates
  third-party Workshop assets in the repo and is asset work, which AGENTS.md rule 2 keeps human.
- **Env var names?** Resolved (auto): `KENSHI_GAME_DIR` / `KENSHI_WORKSHOP_DIR`; no precedent in the
  repo, and AGENTS.md already lists those two absolute paths as the defaults.
- **Where do the new fixtures live?** Resolved (auto): `scripts/test-validate.sh`, not a new script —
  case 36 would otherwise force `test.sh` edits, and case 33/34a pin its `4 checks, 4 green` output.
- **What if the Workshop root is missing (CI)?** Resolved (auto): skip the mesh checks silently, same
  as the existing `if os.path.isdir(GAME):` guard, so the gate stays green on machines without Kenshi.
- **Should weapon meshes also be resolved against the Workshop?** Resolved (auto): no — all eight are
  vanilla `.\data\…` paths already checked against the game root; behaviour there is unchanged.
- **New error-message wording?** Resolved (auto):
  `bench <name>: mesh <path> is not in the game install or the Beastforge Workshop download`; the
  fixture regex is kept loose enough not to depend on the exact phrasing.

## What cannot be done here (stated, not guessed)

- The FCS is a Windows GUI app under Proton and there is no Lua interpreter; the `.mod` binary and
  real mesh art remain human work (AGENTS.md rule 2). This job changes only test code and docs.

## Done when — measured on this branch

- `./scripts/test.sh` → `4 checks, 4 green`, exit 0. ✔
- `./scripts/test-validate.sh` → `44 passed, 0 failed` (43 case numbers, 44 assertions), exit 0. ✔
- `./scripts/test-records.py` → `OK: 8 weapons, 12 benches, 13 settings`, exit 0, with the six Beastforge
  bench meshes actually stat'd from the Workshop download; deleting one file from a temp copy of the
  Workshop tree makes it FAIL. ✔
- Fixture 42 shown red before the resolver and green after, with output pasted in `result.md`. ✔
- CHANGELOG 0.11, READMEs, AGENTS.md, `assumptions.md` and `result.md` updated to the measured counts. ✔

## Open questions

None — every ambiguity above is resolved from the repo, the code, or measured output on this machine.
Both subtasks (the resolver plus fixtures, and this docs record) are on this branch and green.

## plan.json

```json
{
  "task": "beastforge-bench-mesh-resolution",
  "repo": "MorenoS96/kenshimods",
  "summary": "scripts/test-records.py silently skips the six Beastforge armour-bench mesh paths because ./mods/BBGoatsBeastforge/... lives in the Steam Workshop download (233860/3282759164), not under the game's mods/ folder — so a bench pointing at a mesh that does not exist passes both validate.sh and test-records.py (reproduced: renaming Garrutable.mesh in a repo copy still prints OK, exit 0). Resolve ./mods/<ModName>/... paths against a Workshop download root as well as the game root, with both roots overridable by KENSHI_GAME_DIR/KENSHI_WORKSHOP_DIR so the new fixtures work in CI, and pin the behaviour with fixture cases 42 and 43a/43b in scripts/test-validate.sh. This is the repo's only remaining agent-doable roadmap item (CHANGELOG 'Still TODO, for a later job (not human-only)'); everything else is human-only FCS/asset work.",
  "open_questions": [],
  "subtasks": [
    {
      "id": 1,
      "title": "Fixtures for bench-mesh resolution, then the resolver in test-records.py",
      "prompt": "Repo: MorenoS96/kenshimods. Task: make scripts/test-records.py verify the six Beastforge armour-bench meshes instead of skipping them, and pin it with fixtures. Touch ONLY scripts/test-records.py and scripts/test-validate.sh. Do not touch scripts/validate.sh, scripts/test.sh, scripts/test-lua-settings.py, mods/**, docs/**, README.md, AGENTS.md, assumptions.md, result.md, .github/**, or any record/settings/Lua file.\n\nContext you need: mods/beastforge-weaponry/records/benches.json has 12 benches; six have mesh paths like \"./mods/BBGoatsBeastforge/Buildings/Meshes/Garrutable.mesh\" and six use the vanilla \".\\\\data\\\\buildings\\\\crafting\\\\smithy_sword.mesh\". In scripts/test-records.py the bench loop currently has `if b[\"mesh\"].startswith(\"./mods/BBGoatsBeastforge\"): continue` inside an `if os.path.isdir(GAME):` block, with a preceding `shortcut:` comment explaining the skip. GAME is defined as the absolute path /home/morenoschuenemann/.local/share/Steam/steamapps/common/Kenshi. The real Beastforge meshes live in /home/morenoschuenemann/.local/share/Steam/steamapps/workshop/content/233860/3282759164/Buildings/Meshes/ (Beakbench.mesh, Bonedogtable.mesh, Garrutable.mesh, LeviathanBench.mesh, Skimmerbench.mesh, Turtable.mesh); the game's own mods/ folder contains only automatic-gates/ and readme.txt. The Steam Workshop id 3282759164 is already documented in AGENTS.md and the mod README.\n\nStep 1 — write the failing fixtures FIRST and show them red. In scripts/test-validate.sh: move the repo_copy() helper definition out of the `if [ \"${KENSHIMOD_NO_SELFTEST:-0}\" != \"1\" ]` guard (it is safe: cases 42/43 never run test.sh), add a `run_records <case> [ENV=VAL ...]` helper next to run_validate that runs `python3 \"$SCRIPT_DIR/test-records.py\"` with cwd set to the case directory (capture OUT and CODE like run_validate does), and add after case 41a/41b:\n  - case 42: repo_copy 42; create $TMP/42/workshop/3282759164/Buildings/Meshes/ with the other five real meshes copied in (cp from the Workshop path above, or write five small placeholder files with those exact names — do NOT write the one being tested); in the repo copy, sed the bench record's mesh to a name that does not exist (e.g. s/Garrutable\\.mesh/DoesNotExistTable.mesh/); run_records 42 KENSHI_WORKSHOP_DIR=\"$TMP/42/workshop\"; check 42 1 '^FAIL$' plus a line naming DoesNotExistTable.mesh. Before your fix this must print FAIL 42 (the current code exits 0) — paste that output in your result.\n  - case 43a/43b via check_two: 43a runs the unmodified repo copy with default roots and expects exit 0 matching '^OK: 8 weapons, 12 benches, 13 settings$' (no false positives); 43b runs with KENSHI_GAME_DIR=/nonexistent KENSHI_WORKSHOP_DIR=/nonexistent and expects exit 0 with no 'mesh' FAIL line, pinning the silent skip on machines without Kenshi (this is what CI does).\n  - Update the header comment at the top of test-validate.sh so it says the suite pins validate.sh, test.sh (cases 33-36) and test-records.py's mesh resolution (42, 43a/43b).\nStep 2 — implement in scripts/test-records.py, stdlib only, keeping the existing check()/errors style and the final `OK: 8 weapons, 12 benches, 13 settings` output: GAME = os.environ.get(\"KENSHI_GAME_DIR\", <the AGENTS.md absolute path>); WORKSHOP = os.environ.get(\"KENSHI_WORKSHOP_DIR\", /home/morenoschuenemann/.local/share/Steam/steamapps/workshop/content/233860); WORKSHOP_MODS = {\"BBGoatsBeastforge\": \"3282759164\"} with a short comment naming where the id is documented. Add one helper that normalises backslashes to slashes, normpaths the path, and yields the game-root candidate plus, for a path starting with mods/<name>/ where <name> is in WORKSHOP_MODS, the candidate <WORKSHOP>/<id>/<rest>. Delete the `continue` skip. Guard the mesh loops so they run when either root exists, and skip a root silently when it is not a directory; keep a `shortcut:` comment saying the check is skipped when neither the game nor the Workshop tree is present, and that the upgrade path is vendoring the meshes in the mod folder. Update the module docstring's sentence about meshes. Do not change the weapon loop's behaviour or any other check.\nStep 3 — verify and report: `bash scripts/test-validate.sh` must print `44 passed, 0 failed` and exit 0 (43 case numbers, 44 assertions); `./scripts/test.sh` must print `4 checks, 4 green` and exit 0; `python3 scripts/test-records.py` on this machine must still print `OK: 8 weapons, 12 benches, 13 settings`. Prove the new check is real: run test-records.py with KENSHI_WORKSHOP_DIR pointed at a temp copy of the Workshop mod folder with one mesh deleted and show the FAIL line. Commit on the task branch with the outputs in your result file."
    },
    {
      "id": 2,
      "after": 1,
      "title": "Record the bench-mesh fix in the changelog, READMEs, docs and result",
      "prompt": "Repo: MorenoS96/kenshimods. Subtask 1 has already changed scripts/test-records.py to resolve ./mods/BBGoatsBeastforge/... bench mesh paths against the Steam Workshop download root (…/workshop/content/233860/3282759164/), with KENSHI_GAME_DIR and KENSHI_WORKSHOP_DIR env overrides, and added fixture cases 42 and 43a/43b to scripts/test-validate.sh. Task: update the documentation only. Touch ONLY: CHANGELOG-beastforge-weaponry.md, README.md (root), AGENTS.md (root), mods/beastforge-weaponry/README.md, mods/beastforge-weaponry/AGENTS.md if it mentions mesh checking, assumptions.md, result.md, docs/plans/beastforge-bench-mesh-resolution.md (new), and docs/plans/validate-lua-literals.md. Do NOT touch scripts/**, .github/**, or any records/settings/Lua file.\n\nRun the checks yourself first and quote the real terminal output: `./scripts/test.sh` (expect `4 checks, 4 green`), `./scripts/test-validate.sh` (expect `44 passed, 0 failed`), `python3 scripts/test-records.py`. Then:\n- CHANGELOG-beastforge-weaponry.md: add a `## 0.11 — test-records.py checks the Beastforge bench meshes (2026-12-31)` entry at the top, in the same style as 0.10: the gap, the reproduction (renaming a bench mesh in a repo copy printed OK with exit 0 before the fix), the resolver design (Workshop id hardcoded in a dict, env overrides for the roots, silent skip when neither tree exists), and the fixture cases added. Replace the `## 0.10` entry's bullet `Still TODO, for a later job (not human-only)` with a note that it is done in 0.11, and keep the human-only TODO bullets (the .mod binary, real meshes).\n- README.md and AGENTS.md (root): the counts are currently 'All 41 cases — 42 assertions'; change to 43 case numbers / 44 assertions (cases 42 and the 43a/43b pair are new; check_two prints one PASS line per pair), say that test-validate.sh also pins test-records.py's mesh resolution, and describe test-records.py's mesh check as 'weapon and bench meshes are checked against the game install, and ./mods/<mod>/... paths are also resolved against the Steam Workshop download; the whole check is skipped when neither tree is present'.\n- mods/beastforge-weaponry/README.md: the Checks block says the six armour benches 'point at the Workshop Beastforge mod folder and are not checked' — update it to say they are checked against the Workshop download (id 3282759164) and skipped when it is absent.\n- docs/plans/beastforge-bench-mesh-resolution.md: a new plan note in the same shape as docs/plans/validate-lua-literals.md (problem, evidence, design, subtask split, done criteria) recording this job.\n- docs/plans/validate-lua-literals.md: its 'Follow-up for a later job (not done here)' paragraph about Workshop resolution — mark it done and link to the new plan note.\n- assumptions.md: retire the bullet that says the six bench meshes are 'deliberately out of scope' and add one line per decision taken (Workshop id hardcoded rather than searched; env-var names KENSHI_GAME_DIR/KENSHI_WORKSHOP_DIR; fixtures live in test-validate.sh rather than a fifth script; skip when neither root exists so CI stays green).\n- result.md: rewrite as this job's record, following the existing result.md structure — the chosen step and why it was the logical next one (the CHANGELOG's 'Still TODO, for a later job (not human-only)' line and the docs/plans/validate-lua-literals.md follow-up are the only agent-doable roadmap items left; the rest is human-only FCS/asset work per AGENTS.md rule 2), the bug reproduced, the fixture outputs, and an explicit note that no Kenshi, FCS or Lua runtime was needed for this change (the FCS .mod binary remains a human step).\nVerify `./scripts/test.sh` still prints `4 checks, 4 green` before committing, and commit on the task branch."
    }
  ]
}
```
