# Plan — make `validate.sh` enforce AGENTS.md rule 3 (every mod needs a brief)

## What and why

`AGENTS.md` rule 3 says "Every mod directory must have a `AGENTS.md` brief describing the
idea", but `scripts/validate.sh` — the structure gate that `scripts/test.sh` and CI run on
every push and PR — never looks for it. I reproduced the gap on this machine: a throwaway
`mods/newmod/` containing only a valid `records/weapons.json` (no brief) prints `OK` and
exits 0. That is the smallest remaining item that moves the repo forward, and it is the
obvious next step by the repo's own accounting: every `Still TODO` in the changelog is
human-only (the `beastforge-weaponry.mod` binary in FCS, real meshes), and the last
agent-doable roadmap items (0.10 Lua literals, 0.11 bench-mesh resolution) are already
done. So the job is a code-quality improvement: turn a documented, mandatory, unenforced
contract into a checked one, writing the fixtures first (red), then the gate.

Baseline measured on this branch (`machinist/t_472679533b0efdda`), before any change:

```
./scripts/test.sh                             -> 4 checks, 4 green          exit 0
./scripts/test-validate.sh                    -> 44 passed, 0 failed        exit 0   (43 case numbers)
KENSHIMOD_NO_SELFTEST=1 ./scripts/test-validate.sh -> 39 passed, 0 failed   exit 0
./scripts/validate.sh                         -> OK                         exit 0
```

A prototype of the change (repo copied to `/tmp/proto_check`, scripts patched there only —
nothing in the repo touched) was measured, so the numbers in the subtask prompts are real,
not estimates:

```
./scripts/test.sh                             -> 4 checks, 4 green          exit 0
./scripts/test-validate.sh                    -> 46 passed, 0 failed        exit 0   (45 case numbers)
KENSHIMOD_NO_SELFTEST=1 ./scripts/test-validate.sh -> 41 passed, 0 failed   exit 0
bash scripts/validate.sh (real repo, brief deleted) ->
  FAIL beastforge-weaponry: missing a non-empty AGENTS.md brief (AGENTS.md rule 3)  exit 1
```

Suite time: ~5 s → ~8 s in the prototype. Measured on the merged branch: `./scripts/test-validate.sh`
7.16 s / 7.54 s / 7.55 s before the gate (commit `9795e6f`) and 8.08 s / 8.08 s / 8.10 s after — the
three extra `validate.sh` fixture runs (case 44 plus the two halves of 45a/45b) cost about a second.
`./scripts/test.sh` timed 7.2 s / 7.8 s before and 6.7 s / 7.8 s / 8.3 s after, which is the same
order and noisy on this machine.

## Design decisions

1. **One gate, four checks.** New cases go into `scripts/test-validate.sh`, not a fifth
   check script: `test.sh` case 36 asserts every file in `scripts/` appears in its
   `run_check` lines, so adding a new check script would break it and expand the CI surface.
2. **Fixtures emit the brief themselves.** `validate.sh` iterates every `mods/*/`, so all
   44 existing fixture mod dirs (the 44 `fixture <case> <modname>` calls; cases 33-36 and
   42/43a/43b use `repo_copy` of the real `mods/`, which already carries a brief) would
   suddenly FAIL. Patching the `fixture()` helper to
   write a one-line `AGENTS.md` into every fixture mod dir keeps the existing 44 assertions
   green in one line, and matches the precedent already in the file (fixtures are written to
   satisfy the documented record contract). Cases 44 and 45b deliberately bypass `fixture()`
   (plain `mkdir`) so they have no brief.
3. **The brief must be non-empty** (`[ -s ]`): a zero-byte file is not "a brief describing
   the idea". Pinned by case 45b.
4. **Only `AGENTS.md` counts, not `README.md`.** Rule 3 names `AGENTS.md` specifically; the
   real mod already has both, so requiring either would be a feature nobody asked for.
5. **Cases 44/45 come after 43a/43b and must reset `RUNNER=run_validate`.** `RUNNER` is a
   global switched to `run_records` before case 42 and never restored, so a `check_two` after
   case 43 would otherwise run `test-records.py` instead of `validate.sh`.
6. **`validate.sh` stays cwd-relative and dependency-free** (bash + coreutils + python3
   stdlib only), per `docs/plans/repo-test-harness.md` decision 1 and `validate-lua-literals.md`.
   The check is a `[ ! -s "$dir"AGENTS.md ]` guard inside the existing `for dir in mods/*/`
   loop, right after the mod-content check; `mods/scripts` is still skipped by name and
   `shopt -s nullglob` means a checkout with no `mods/` is unaffected (case 21 pins that).
7. **Fixtures and fix land in one commit**, red first, and the changelog entry quotes the
   real `FAIL` output, as the 0.10 and 0.11 entries did.

## Alternatives rejected

- **A fifth check script** (`scripts/test-briefs.sh`): `test.sh` case 36 asserts every file in
  `scripts/` appears in its `run_check` lines, so a new script forces edits to `test.sh`, cases
  33/34a/34b and four docs — and CI would have one more thing to break. Cases in the existing
  suite cost one line each.
- **Let `README.md` count as the brief, or require a minimum length/heading**: rule 3 names
  `AGENTS.md` specifically; the real mod has both files already, so accepting either is a
  feature nobody asked for, and a length check is a second rule nobody wrote.
- **Pin `test-records.py`'s record-consistency rules with fixtures instead**: that is a different
  gap (0.11 already extended `test-validate.sh` for the mesh resolver, cases 42/43a/43b), and it
  would make the brief gate carry checks it was not written for.
- **Compile every `.lua` with `lupa` in the gate**: rejected for the same reason as in
  `docs/plans/validate-lua-literals.md` — CI installs `lupa` best-effort and `test-lua-settings.py`
  prints `SKIP` when it is absent, so the gate stays stdlib-only.
- **Add `records/scraps.json`, or vendor the Beastforge meshes into the mod folder**: record and
  asset work that AGENTS.md rule 2 keeps with a human, and vendoring duplicates third-party
  Workshop assets in the repo.

## Subtasks

1. **Gate + fixtures** (`scripts/validate.sh`, `scripts/test-validate.sh`) — add the
   rule-3 check and cases 44, 45a/45b. Self-contained; must land before the docs, because
   the docs quote its output.
2. **Docs** (after 1) — `CHANGELOG-beastforge-weaponry.md` 0.12 entry, root `README.md`,
   root `AGENTS.md`, `mods/beastforge-weaponry/README.md`, new `docs/plans/mod-brief-gate.md`,
   `assumptions.md`, `result.md`. Touches no `scripts/` or `mods/**` file, so it cannot
   conflict with subtask 1.

## Resolved (auto)

- Does a mod with no brief currently pass the gate? **Yes** — reproduced: a `mods/newmod/`
  with a valid `records/weapons.json` and no `AGENTS.md` prints `OK`, exit 0.
- Is `README.md` an acceptable substitute for the brief? **No** — AGENTS.md rule 3 names
  `AGENTS.md` specifically.
- Must the brief be non-empty? **Yes** — a zero-byte `AGENTS.md` FAILs (case 45b).
- How do the 44 existing fixture mod dirs survive? **`fixture()` writes the brief.**
  Verified: without it, cases 2, 6, 7, 9, 11–13, 15a/15b, 16 … FAIL with the new message.
- Does case 1 (`emptymod`) now emit two FAIL lines and break its anchored regex? **No** —
  `fixture()` gives it a brief, so only the content FAIL is emitted; verified by running the
  patched suite (46 passed, 0 failed).
- Does the change affect CI on a checkout with no `mods/`? **No** — `nullglob` means the loop
  body never runs (case 21 pins it).
- Are cases 33/34 affected by new fixtures? Only if a new case is red; the prototype shows
  the inner suite still prints `4 checks, 4 green`.
- Are the plan's numbers real? Re-measured here by copying the repo to `/tmp/proto_verify`
  and patching only that copy: 44 assertions green before, 46 after (41 with
  `KENSHIMOD_NO_SELFTEST=1`), `test.sh` still `4 checks, 4 green` exit 0, and deleting
  `mods/beastforge-weaponry/AGENTS.md` makes `validate.sh` print `FAIL beastforge-weaponry:
  missing a non-empty AGENTS.md brief (AGENTS.md rule 3)` with exit 1. Patching the gate
  without patching `fixture()` drops the suite to 21 passed / 23 failed — that is the red
  run subtask 1 must capture before the fixture patch lands.
- Should the gate also require a README or a minimum brief length? **No** — rule 3 only names
  `AGENTS.md`; anything else is scope creep.

## Done when — measured on this branch

- `./scripts/validate.sh` → `OK`, exit 0 (every mod dir has its brief). ✔
- `./scripts/test.sh` → `4 checks, 4 green`, exit 0. ✔
- `./scripts/test-validate.sh` → `46 passed, 0 failed`, exit 0 — 45 case numbers, 46 `PASS` lines,
  with `PASS 44` and `PASS 45a + 45b`. ✔
- `KENSHIMOD_NO_SELFTEST=1 ./scripts/test-validate.sh` → `41 passed, 0 failed`. ✔
- The gate bites on the real repo: removing `mods/beastforge-weaponry/AGENTS.md` makes
  `validate.sh` print `FAIL beastforge-weaponry: missing a non-empty AGENTS.md brief (AGENTS.md rule 3)`
  and exit 1; restoring it gives `OK`, exit 0. ✔
- CHANGELOG 0.12, README.md, AGENTS.md, `mods/beastforge-weaponry/README.md`, this note,
  `assumptions.md` and `result.md` state the rule and the measured counts. ✔

## Open questions

None. Everything above is grounded in the repo (AGENTS.md, the scripts) and in output
measured on this machine.

## plan.json

```json
{
  "task": "mod-brief-gate",
  "repo": "MorenoS96/kenshimods",
  "summary": "AGENTS.md rule 3 requires every mods/<name>/ directory to carry an AGENTS.md brief, but scripts/validate.sh - the structure gate run by scripts/test.sh and CI on every push and PR - never checks for it, so a mod can merge with no brief. Pin the rule with fixtures first (new case 44 and the 45a/45b pair), then enforce it in validate.sh, and record the change in the changelog, the READMEs, AGENTS.md, a plan note, assumptions.md and result.md. Measured baseline: 44 assertions passing (39 with KENSHIMOD_NO_SELFTEST=1); measured target: 46 assertions (41 with the selftest guard), test.sh still 4 checks 4 green, suite about 5 s -> 8 s.",
  "open_questions": [],
  "subtasks": [
    {
      "id": 1,
      "title": "Enforce the per-mod AGENTS.md brief in validate.sh, pinned by fixtures 44 and 45a/45b",
      "prompt": "Repo: MorenoS96/kenshimods. Task: make scripts/validate.sh enforce AGENTS.md rule 3 (\"Every mod directory must have a AGENTS.md brief describing the idea\"), which today it does not check at all. Write the fixtures first, watch them FAIL red, then fix validate.sh, and land everything in one commit on the task branch.\n\nFiles you may touch: ONLY scripts/validate.sh and scripts/test-validate.sh. Do NOT touch any .md file, anything under mods/, .github/, scripts/test.sh, scripts/test-records.py or scripts/test-lua-settings.py.\n\n1. In scripts/validate.sh, inside the existing `for dir in mods/*/; do` loop, immediately after the block that checks for a .mod / scripts/init/*.lua / records/*.json, add:\n\n  # AGENTS.md rule 3: every mod directory carries a brief describing the idea.\n  if [ ! -s \"$dir\"AGENTS.md ]; then\n    echo \"FAIL $name: missing a non-empty AGENTS.md brief (AGENTS.md rule 3)\"; fail=1\n  fi\n\nKeep validate.sh dependency-free (bash + coreutils + python3 stdlib) and cwd-relative; do not make it resolve its own repo root. `$dir` already ends in a slash; `mods/scripts` is still skipped by name.\n\n2. In scripts/test-validate.sh, make the fixture helper satisfy the new rule so the existing 44 assertions stay green. Replace the one-line\n\n  fixture() { mkdir -p \"$TMP/$1/mods/$2\"; }\n\nwith a version that also writes a one-line brief, plus a comment saying fixtures model the repo's rule:\n\n  # fixture <case> <modname> -> $TMP/<case>/mods/<modname>/, plus the AGENTS.md brief that\n  # validate.sh now requires (AGENTS.md rule 3), so every fixture models that rule.\n  fixture() { mkdir -p \"$TMP/$1/mods/$2\"; printf 'Fixture mod for case %s.\\n' \"$1\" > \"$TMP/$1/mods/$2/AGENTS.md\"; }\n\nThen, after the case 43a/43b block and before the final `echo \"-----\"`, add cases 44 and 45a/45b. Build the no-brief mod dirs with plain `mkdir` (not `fixture()`) so they have no brief, and set `RUNNER=run_validate` first, because `RUNNER` is a global left pointing at run_records by case 42.\n\n  # ---- cases 44-45: validate.sh requires an AGENTS.md brief in every mod dir (AGENTS.md rule 3) ----\n  # 44. records only, no brief at all -> FAIL naming the missing brief\n  mkdir -p \"$TMP/44/mods/nobrief/records\"\n  printf '{\"weapons\":[{\"name\":\"Test blade\",\"string_id\":\"test_blade\",\"scrap\":\"iron\",\"bench\":\"Beakbench\",\"skill\":\"Smithing\",\"scrap_count\":2,\"cut_mult\":1.2,\"blunt_mult\":0.5,\"reach\":1.5,\"weight_kg\":3,\"value\":100}]}' > \"$TMP/44/mods/nobrief/records/weapons.json\"\n  run_validate 44\n  check 44 1 '^FAIL nobrief: missing a non-empty AGENTS.md brief \\(AGENTS.md rule 3\\)$'\n\n  # 45a/45b. a one-line brief passes; a zero-byte AGENTS.md is not a brief\n  fixture 45a withbrief\n  printf 'A fixture mod with a brief.\\n' > \"$TMP/45a/mods/withbrief/AGENTS.md\"\n  mkdir -p \"$TMP/45a/mods/withbrief/records\"\n  printf '{\"weapons\":[{\"name\":\"Test blade\",\"string_id\":\"test_blade\",\"scrap\":\"iron\",\"bench\":\"Beakbench\",\"skill\":\"Smithing\",\"scrap_count\":2,\"cut_mult\":1.2,\"blunt_mult\":0.5,\"reach\":1.5,\"weight_kg\":3,\"value\":100}]}' > \"$TMP/45a/mods/withbrief/records/weapons.json\"\n  mkdir -p \"$TMP/45b/mods/emptybrief/records\"\n  printf '{\"weapons\":[{\"name\":\"Test blade\",\"string_id\":\"test_blade\",\"scrap\":\"iron\",\"bench\":\"Beakbench\",\"skill\":\"Smithing\",\"scrap_count\":2,\"cut_mult\":1.2,\"blunt_mult\":0.5,\"reach\":1.5,\"weight_kg\":3,\"value\":100}]}' > \"$TMP/45b/mods/emptybrief/records/weapons.json\"\n  : > \"$TMP/45b/mods/emptybrief/AGENTS.md\"\n  RUNNER=run_validate\n  check_two 45a 0 '^OK$' 45b 1 '^FAIL emptybrief: missing a non-empty AGENTS.md brief \\(AGENTS.md rule 3\\)$'\n\nThe weapon record must be written out in full in both places: validate.sh's schema requires name, string_id, scrap, bench, skill, an integer scrap_count >= 1 and numeric cut_mult/blunt_mult/reach/weight_kg/value, so 45a must reach the OK verdict rather than fail on the record. Also add the brief rule to the file's header comment list of pinned behaviours.\n\n3. Verify with real output and paste it in the commit message:\n  - `./scripts/test-validate.sh` must print `46 passed, 0 failed` (was 44), with `PASS 44` and `PASS 45a + 45b`.\n  - `KENSHIMOD_NO_SELFTEST=1 ./scripts/test-validate.sh` must print `41 passed, 0 failed` (was 39).\n  - `./scripts/test.sh` must still print `4 checks, 4 green` and exit 0.\n  - Prove the gate bites on the real repo: `cp mods/beastforge-weaponry/AGENTS.md /tmp/brief-backup && rm mods/beastforge-weaponry/AGENTS.md && bash scripts/validate.sh; echo $?` prints `FAIL beastforge-weaponry: missing a non-empty AGENTS.md brief (AGENTS.md rule 3)` and exits 1; restore the file afterwards.\n  Before fixing validate.sh, capture the new cases failing red (`FAIL 44: ...`) and quote that in the commit message, as the 0.10 and 0.11 entries did.\n\n4. Commit on the task branch. Do not merge or push to main."
    },
    {
      "id": 2,
      "after": 1,
      "title": "Record the brief gate: changelog 0.12, READMEs, AGENTS.md, plan note, assumptions, result",
      "prompt": "Repo: MorenoS96/kenshimods. Subtask 1 is already merged on the task branch: scripts/validate.sh now requires a non-empty AGENTS.md in every mods/<name>/, and scripts/test-validate.sh has cases 44 and the 45a/45b pair. Your job is documentation only: record the change the way earlier jobs did.\n\nFiles you may touch: CHANGELOG-beastforge-weaponry.md, README.md, AGENTS.md, mods/beastforge-weaponry/README.md, docs/plans/mod-brief-gate.md (new), assumptions.md, result.md. Do NOT touch scripts/**, mods/**/records/, the settings file, any .lua, .github/**, or any AGENTS.md brief inside mods/.\n\nRun the suite yourself on the branch and quote the numbers you measure. Expected, as measured in a prototype of this change:\n  - `./scripts/test.sh` -> `4 checks, 4 green`, exit 0\n  - `./scripts/test-validate.sh` -> `46 passed, 0 failed` (45 case numbers, 46 assertions)\n  - `KENSHIMOD_NO_SELFTEST=1 ./scripts/test-validate.sh` -> `41 passed, 0 failed`\n  - suite time about 5 s -> about 8 s\n\nWrite:\n1. CHANGELOG-beastforge-weaponry.md: a new `## 0.12 - validate.sh now requires a brief in every mod directory (2026-12-31)` entry at the top, in the shape of the 0.10 and 0.11 entries: the gap (rule 3 was documented but never checked), the reproduction (a throwaway mods/newmod/ with a valid records/weapons.json and no AGENTS.md printed OK, exit 0), what was pinned (cases 44 and 45a/45b; fixture() now emits a brief so the existing 44 assertions stay green), the verification output including the real `FAIL ... missing a non-empty AGENTS.md brief (AGENTS.md rule 3)` line, and the `Still TODO, by a human` line (the .mod binary in FCS, real meshes) carried forward unchanged.\n2. README.md (root): add the brief requirement to the paragraph describing what validate.sh checks, update `All 43 case numbers - 44 assertions` to the measured `45 case numbers - 46 assertions`, and name cases 44 and the 45a/45b pair alongside the mentions of cases 33-36, 37-41 and 42/43a/43b.\n3. AGENTS.md (root): in the `## Validate & test` section, state that validate.sh checks each mods/<name>/ has a non-empty AGENTS.md brief, and update the `All 43 case numbers - 44 assertions ...` sentence to the measured numbers.\n4. mods/beastforge-weaponry/README.md: in its checks section, note that the mod's own AGENTS.md brief is now required by the gate.\n5. docs/plans/mod-brief-gate.md: a new plan note in the same shape as docs/plans/validate-lua-literals.md and docs/plans/beastforge-bench-mesh-resolution.md: goal, decisions (fixtures first, fixture() emits the brief, the brief must be non-empty, no fifth check script because test.sh case 36 pins the four checks, RUNNER must be reset to run_validate), the alternatives rejected (pinning test-records.py's consistency rules with fixtures, compiling every .lua with lupa, adding records/scraps.json, vendoring meshes), and the measured verification output.\n6. assumptions.md: append one line per decision, e.g. \"Resolved (auto): README.md does not satisfy rule 3 - the rule names AGENTS.md\"; \"Resolved (auto): a zero-byte AGENTS.md is not a brief (case 45b)\"; \"Resolved (auto): counts are the measured ones (46 assertions, 41 with KENSHIMOD_NO_SELFTEST=1), not the plan's estimate\".\n7. result.md: name the chosen step (close the rule-3 gap in the gate) and why it was the logical next one (every remaining changelog TODO is human-only: the FCS .mod binary and real meshes; the last agent-doable items were 0.10 and 0.11), the reproduction, the measured verification output, and note per AGENTS.md rule 2 that the binary .mod still needs a human in FCS.\n\nCommit on the task branch. Do not merge or push to main."
    }
  ]
}
```
