# Plan — pin `scripts/test.sh` with fixture cases 33–36

## 1. What and why (one paragraph)

`scripts/test.sh` is the single command CI runs on every push and pull request
(`.github/workflows/tests.yml` → `./scripts/test.sh`), and it is the only behaviour in the
repo with **zero automated coverage**: 32 fixture cases pin `validate.sh`, 19 `lupa` cases
pin the Beastforge settings reader, `test-records.py` checks the records — but nothing
tests that the harness itself runs all four checks, works from any cwd, aggregates
`GREEN`/`RED` correctly, reports a missing check script as red, and exits 1 when anything
is red. The repo names this exact gap twice as the next follow-up:
`docs/plans/repo-test-harness.md` ("**No fixture suite for `test.sh` itself.** … the
harness is verified by running it from the repo root and from `/tmp`") and
`docs/plans/validate-records-fixtures.md` ("**`test.sh` itself still has no test.** … left
as **the next follow-up** rather than bundled here"), and `assumptions.md` repeats it as
its last line. Everything else outstanding is explicitly human-only (build the `.mod` in
the FCS, replace the placeholder meshes — AGENTS.md rule 2), so adding the harness's own
tests is the smallest step that moves the project forward and can be finished in one job.

**Deliverable:** cases 33–36 in `scripts/test-validate.sh` (the file the previous job
decided new cases belong in), plus a recursion guard, plus the docs updated to the new
count. **`test.sh` itself is not changed** — like the records-fixture job, this pins
current behaviour rather than changing it.

## 2. Baseline, measured on this branch (not read from docs)

```
./scripts/test.sh            -> 4 checks, 4 green, exit 0        (~1.1 s)
./scripts/test-validate.sh   -> 32 passed, 0 failed, exit 0      (~1.0 s)
./scripts/test-records.py    -> OK: 8 weapons, 12 benches, 13 settings
./scripts/test-lua-settings.py-> 19 passed, 0 failed (lupa 2.9 installed)
```

There is no `ROADMAP.md` or `TODO` file; `docs/plans/` holds the seven job records listed
above, and the two quoted lines are the only named unfinished work that an agent can do.
(The Obsidian vault was searched for "kenshi"/"kenshimods" — it contains no project notes
for this repo, only an unrelated `PersonalNotes/kenshi-keyboard-mouse-fix.md`, so it adds
nothing to this step.)

## 3. Design decisions

1. **Where the new cases go: `scripts/test-validate.sh`, cases 33–36 — not a fifth
   script.** Grounded in `docs/plans/validate-records-fixtures.md` decision "New cases go
   in `scripts/test-validate.sh`, not a fifth script", and in README/AGENTS.md/CI, which
   list exactly four checks. Reusing its `fixture`/`check` helpers keeps one style.
2. **Recursion guard: env var `KENSHIMOD_NO_SELFTEST=1`.** `test.sh` runs
   `test-validate.sh`, which would otherwise run `test.sh` again forever. Every inner
   `test.sh` invocation sets the guard; when it is set, this file skips the 33–36 block,
   so inner runs print `32 passed, 0 failed`. Verified: a prototype copy in `/tmp` printed
   `37 passed, 0 failed` at the top level and `32 passed, 0 failed` inside each inner run.
3. **Case 34 uses a separate broken mod dir, not a edit of the Beastforge settings file.**
   Overwriting `beastforge-weaponry_settings.txt` makes three checks red (validator,
   records test, Lua settings test), which turns `FAILED:` into a list and weakens the
   assertion. `mods/broken/` with an empty `broken.mod` plus a settings line containing an
   inline `#` makes exactly one check red, so `FAILED: ./scripts/validate\.sh` is a clean
   pin. Verified in the prototype.
4. **Do not "improve" `test.sh`.** A missing check script already behaves correctly:
   bash errors on stderr, `run_check` prints `RED … (exit 1)`, the summary counts it.
   Case 35 pins that. Smallest diff wins.
5. **Do not make `validate.sh` cwd-independent.** It would break all 32 existing fixtures
   (`docs/plans/repo-test-harness.md` decision 1).
6. **The suite gets slower: ~1 s → ~4.9 s** (three full inner runs of four checks).
   Measured. CI is unaffected in practice, and the cost is worth covering the gate.
   Record it in the changelog.
7. **Case 36 is a self-consistency check, not an assertion about output text**: it scans
   `scripts/*.sh` and `scripts/*.py` and fails if any check script is never listed in
   `test.sh`'s `run_check` lines, so a future check cannot be added and forgotten.

## 4. Verified prototype (no repo file touched)

A copy of `scripts/` + `mods/` in `/tmp/proto_plan` with this block inserted **after case
32 and before `echo "-----"`** gives `37 passed, 0 failed`, exit 0, 4.9 s; running
`./scripts/test.sh` there gives `4 checks, 4 green`, and running it from `/tmp` gives the
same. Implementer can paste this:

```bash
# ---- cases 33-36: scripts/test.sh, the harness CI runs ----
# Guard: test.sh runs this file, so every test.sh below is invoked with
# KENSHIMOD_NO_SELFTEST=1, which makes this file skip these cases and stop the recursion.
if [ "${KENSHIMOD_NO_SELFTEST:-0}" != "1" ]; then
  repo_copy() { mkdir -p "$TMP/$1"; cp -r "$SCRIPT_DIR" "$TMP/$1/scripts"; cp -r "$SCRIPT_DIR/../mods" "$TMP/$1/mods"; }
  run_test_sh() { OUT=$(cd "${2:-$TMP/$1}" && KENSHIMOD_NO_SELFTEST=1 bash "$TMP/$1/scripts/test.sh"); CODE=$?; }

  # 33. a clean repo copy run from OUTSIDE the repo root still runs all four checks
  repo_copy 33; run_test_sh 33 /tmp; check 33 0 '^4 checks, 4 green$'

  # 34a/34b. one bad settings line: validate.sh is RED, the other three still run, exit 1
  repo_copy 34
  mkdir -p "$TMP/34/mods/broken"
  printf '' > "$TMP/34/mods/broken/broken.mod"
  printf 'KEY=value # inline comment\n' > "$TMP/34/mods/broken/broken_settings.txt"
  run_test_sh 34
  check 34a 1 '^4 checks, 3 green$'
  check 34b 1 '^FAILED: ./scripts/validate\.sh$'

  # 35. a check script that is missing is reported RED, not silently skipped
  repo_copy 35; rm "$TMP/35/scripts/test-records.py"; run_test_sh 35
  check 35 1 '^RED ./scripts/test-records\.py'

  # 36. nothing in scripts/ escapes the harness: test.sh runs every check script it holds
  missing=""
  for f in "$SCRIPT_DIR"/*.sh "$SCRIPT_DIR"/*.py; do
    s=$(basename "$f"); [ "$s" = "test.sh" ] && continue
    grep -q "run_check ./scripts/$s" "$SCRIPT_DIR/test.sh" || missing="$missing $s"
  done
  if [ -z "$missing" ]; then echo "PASS 36"; pass=$((pass + 1))
  else echo "FAIL 36: test.sh never runs:$missing"; fail=$((fail + 1)); fi
fi
```

Notes the implementer needs: `cp -r` preserves exec bits; only `scripts/` and `mods/` are
needed in the copy (`test-records.py`/`test-lua-settings.py` use repo-root-relative paths,
`test.sh` finds its root via `dirname "$0"/..`); `check`'s third argument is an ERE for
`grep -qE`, so escape `.` and brackets; extend the file's header comment to name the
harness rules now pinned.

## 5. Subtasks

| # | Title | Files | Depends on |
|---|---|---|---|
| 1 | Add fixture cases 33–36 for `test.sh` to `scripts/test-validate.sh` | `scripts/test-validate.sh` only | — |
| 2 | Record it in the docs | all `.md` files; **no** `scripts/**` or `mods/**` | 1 (it must quote 1's real output) |

Subtask 2 is chained because the changelog and AGENTS.md must state the assertion count and
quote the actual `test.sh`/`test-validate.sh` output produced by subtask 1; running them in
parallel would make the docs guess a number.

## 6. Done when

- `./scripts/test.sh` → `4 checks, 4 green`, exit 0 (its own new cases run inside it).
- `./scripts/test-validate.sh` → `37 passed, 0 failed`, exit 0.
- `AGENTS.md`, root `README.md`, `mods/beastforge-weaponry/README.md`, `CHANGELOG-beastforge-weaponry.md`
  (new `## 0.9` entry at the top), and a new `docs/plans/test-sh-self-tests.md` state the new
  count and that the harness is now pinned; `docs/plans/repo-test-harness.md`'s "No fixture
  suite for `test.sh` itself" line is updated to point at cases 33–36.
- `assumptions.md` and `result.md` are committed; `result.md` names the chosen step, why it
  is the logical next one, and the unchanged human-only follow-ups (build
  `beastforge-weaponry.mod` in FCS, replace placeholder meshes) per AGENTS.md rule 2.

## 7. Open questions

None. Every ambiguity found was resolved from the sources and is recorded below.

- **Resolved (auto):** Do the `test.sh` tests go in `test-validate.sh` or a new script?
  `test-validate.sh` — the previous job's plan explicitly says new cases go there, not in a
  fifth script.
- **Resolved (auto):** How to stop the `test.sh → test-validate.sh → test.sh` recursion?
  Env guard `KENSHIMOD_NO_SELFTEST=1`, inherited by child processes; verified by a run.
- **Resolved (auto):** 36 case numbers but 37 assertions (34 has two)? Label them `34a`/`34b`
  and state the count in the docs, exactly as the 0.8 changelog entry does ("eleven fixture
  files … eight new assertions").
- **Resolved (auto):** Should `test.sh` be changed (e.g. check each script exists first)?
  No — current behaviour is already correct and is pinned by case 35; smaller diff wins.
- **Resolved (auto):** Is the `lupa`-missing `SKIP` path worth a case? No —
  `test-lua-settings.py` already exits 0 with `SKIP`, so a normal run is green.
- **Rejected alternatives, for the record:** pinning `validate.sh`'s documented
  unterminated-quote `shortcut:` limit (pins a known bug instead of closing a named gap);
  a `test-records.py` fixture for settings-quote stripping (an open question in
  `docs/plans/settings-grammar-consistency.md`, but not the named follow-up); the FCS
  `.mod` build and real meshes (human-only per AGENTS.md rule 2).

## 8. Job record — completed on this branch

Case 32's `check_two` line now has the §4 block after it, and the file's header comment names
the harness rules; `scripts/test.sh` was not touched. Measured on this branch after the edit:

```
$ ./scripts/test-validate.sh | tail -2
37 passed, 0 failed      (exit 0, 4.9 s)
$ KENSHIMOD_NO_SELFTEST=1 ./scripts/test-validate.sh | tail -2
32 passed, 0 failed      (exit 0 — the guard stops the recursion, as designed)
$ ./scripts/test.sh | tail -2
4 checks, 4 green        (exit 0)
$ cd /tmp && bash <repo>/scripts/test.sh | tail -2
4 checks, 4 green        (exit 0)
```

## plan.json

```json
{
  "task": "test-sh-self-tests",
  "repo": "MorenoS96/kenshimods",
  "summary": "scripts/test.sh is the command CI runs on every push and PR, but it has no tests of its own; the repo names this as the next follow-up in docs/plans/repo-test-harness.md and docs/plans/validate-records-fixtures.md. Add fixture cases 33-36 to scripts/test-validate.sh that pin the harness's behaviour: it runs all four checks from any cwd, a red check does not stop the run, a missing check script is reported RED with exit 1, and every check script in scripts/ is listed in its run_check lines. A KENSHIMOD_NO_SELFTEST=1 guard stops the test.sh -> test-validate.sh -> test.sh recursion. test.sh itself is not modified: the job pins current behaviour, then the docs record the new count.",
  "open_questions": [],
  "subtasks": [
    {
      "id": 1,
      "title": "Add fixture cases 33-36 for scripts/test.sh to scripts/test-validate.sh",
      "prompt": "Work ONLY in scripts/test-validate.sh. Do not touch scripts/test.sh, scripts/validate.sh, scripts/test-records.py, scripts/test-lua-settings.py, mods/**, .github/**, or any markdown file.\n\nGoal: scripts/test.sh is the command CI runs on every push and PR, but it has no tests of its own. Add cases 33-36 that pin its behaviour, following the file's existing style (helpers fixture, run_validate, check <case> <exit> <ERE> where the third argument is an ERE for grep -qE, and check_two). The file already has cases 1-32 and ends with echo \"-----\", then echo \"$pass passed, $fail failed\", then [ \"$fail\" -eq 0 ]. Insert the new block AFTER case 32 and BEFORE echo \"-----\", and extend the file's header comment to name the harness rules now pinned.\n\nBaseline before your change (run it and paste the output in result.md): ./scripts/test.sh -> '4 checks, 4 green' exit 0; ./scripts/test-validate.sh -> '32 passed, 0 failed' exit 0.\n\nAdd exactly this block, verified on this machine in a throwaway copy of scripts/ + mods/ that produced '37 passed, 0 failed' exit 0 in 4.9 s (paste it as-is; it is bash, indent as in the file):\n\n\n# ---- cases 33-36: scripts/test.sh, the harness CI runs ----\n# Guard: test.sh runs this file, so every test.sh below is invoked with\n# KENSHIMOD_NO_SELFTEST=1, which makes this file skip these cases and stop the recursion.\nif [ \"${KENSHIMOD_NO_SELFTEST:-0}\" != \"1\" ]; then\n  repo_copy() { mkdir -p \"$TMP/$1\"; cp -r \"$SCRIPT_DIR\" \"$TMP/$1/scripts\"; cp -r \"$SCRIPT_DIR/../mods\" \"$TMP/$1/mods\"; }\n  run_test_sh() { OUT=$(cd \"${2:-$TMP/$1}\" && KENSHIMOD_NO_SELFTEST=1 bash \"$TMP/$1/scripts/test.sh\"); CODE=$?; }\n\n  # 33. a clean repo copy run from OUTSIDE the repo root still runs all four checks\n  repo_copy 33; run_test_sh 33 /tmp; check 33 0 '^4 checks, 4 green$'\n\n  # 34a/34b. one bad settings line: validate.sh is RED, the other three still run, exit 1\n  repo_copy 34\n  mkdir -p \"$TMP/34/mods/broken\"\n  printf '' > \"$TMP/34/mods/broken/broken.mod\"\n  printf 'KEY=value # inline comment\\n' > \"$TMP/34/mods/broken/broken_settings.txt\"\n  run_test_sh 34\n  check 34a 1 '^4 checks, 3 green$'\n  check 34b 1 '^FAILED: ./scripts/validate\\.sh$'\n\n  # 35. a check script that is missing is reported RED, not silently skipped\n  repo_copy 35; rm \"$TMP/35/scripts/test-records.py\"; run_test_sh 35\n  check 35 1 '^RED ./scripts/test-records\\.py'\n\n  # 36. nothing in scripts/ escapes the harness: test.sh runs every check script it holds\n  missing=\"\"\n  for f in \"$SCRIPT_DIR\"/*.sh \"$SCRIPT_DIR\"/*.py; do\n    s=$(basename \"$f\"); [ \"$s\" = \"test.sh\" ] && continue\n    grep -q \"run_check ./scripts/$s\" \"$SCRIPT_DIR/test.sh\" || missing=\"$missing $s\"\n  done\n  if [ -z \"$missing\" ]; then echo \"PASS 36\"; pass=$((pass + 1))\n  else echo \"FAIL 36: test.sh never runs:$missing\"; fail=$((fail + 1)); fi\nfi\n\nWhy these details (do not change them): the broken mod must be a SEPARATE mods/broken/ directory, not an edit of mods/beastforge-weaponry/beastforge-weaponry_settings.txt, because editing the real settings file makes three checks red and turns FAILED: into a list; escaping '.' and brackets matters because check uses grep -qE; cp -r preserves exec bits; the copies need only scripts/ and mods/ because test-records.py and test-lua-settings.py use repo-root-relative paths and test.sh resolves its root via dirname \"$0\"/..\n\nVerify and paste in result.md: (a) ./scripts/test-validate.sh -> '37 passed, 0 failed' exit 0; (b) ./scripts/test.sh -> '4 checks, 4 green' exit 0, and inside it the inner test-validate.sh run prints '32 passed, 0 failed' (proof the guard stops recursion); (c) cd /tmp && bash <repo>/scripts/test.sh -> '4 checks, 4 green' exit 0. Do not commit anything under /tmp."
    },
    {
      "id": 2,
      "after": 1,
      "title": "Record the harness self-tests in the docs",
      "prompt": "Touch ONLY markdown files: CHANGELOG-beastforge-weaponry.md, AGENTS.md, README.md, mods/beastforge-weaponry/README.md, docs/plans/repo-test-harness.md, a new docs/plans/test-sh-self-tests.md, assumptions.md, result.md. Do NOT touch scripts/**, mods/** content (its README.md and AGENTS.md text excepted), .github/**.\n\nContext: subtask 1 added fixture cases 33-36 to scripts/test-validate.sh, which pin scripts/test.sh (the CI gate): it runs all four checks from any cwd, a red check does not stop the run, a missing check script is reported RED with exit 1, and every check script in scripts/ is listed in its run_check lines. It uses a KENSHIMOD_NO_SELFTEST=1 env guard so the inner test.sh runs do not recurse. test.sh itself was NOT changed. Total now 36 case numbers / 37 assertions (case 34 is 34a and 34b), suite time about 1 s -> about 4.9 s.\n\nRun ./scripts/test.sh and ./scripts/test-validate.sh in this clone FIRST and quote their real output in the docs; if subtask 1's count differs from 37, use what you measured and say so.\n\n1. CHANGELOG-beastforge-weaponry.md: a new '## 0.9 - scripts/test.sh, the CI gate, now has its own fixtures (2026-12-29)' entry at the top, in the same 'the gap / what was pinned / verification output' shape as the 0.8 entry. Note that repo-wide harness changes are recorded in this file because it is the repo's only changelog (precedent: the 0.6 entry).\n2. AGENTS.md: update the Validate & test paragraph ('All 32 cases pass') to the new count and mention the cases now also pin test.sh's behaviour.\n3. README.md: update the test-validate.sh sentence ('All cases currently pass and pin the validator's behaviour') so it also names the harness rules pinned; keep the four-check list intact.\n4. mods/beastforge-weaponry/README.md: in its Checks block, one line saying ./scripts/test.sh runs all four checks and is itself covered by test-validate.sh cases 33-36.\n5. docs/plans/repo-test-harness.md: change the design decision 'No fixture suite for test.sh itself' to say cases 33-36 now cover it, and link the new plan note.\n6. New docs/plans/test-sh-self-tests.md: the job record - what and why, the evidence (the measured outputs, including the recursion-guard behaviour), the design decisions (new cases go in test-validate.sh rather than a fifth script; case 34 uses a separate broken mod dir so exactly one check is red; test.sh is pinned, not changed; validate.sh stays cwd-independent-breaking-free), and the unchanged human-only follow-ups (build beastforge-weaponry.mod in FCS and replace placeholder meshes, per AGENTS.md rule 2).\n7. assumptions.md: replace the last line ('scripts/test.sh still has no test of its own; it remains the named follow-up') with the resolved state, and add one line per decision made (separate broken mod dir for case 34; 34a/34b counted as two assertions; test.sh unchanged).\n8. result.md: name the chosen step and why it is the logical next one (quote docs/plans/repo-test-harness.md and docs/plans/validate-records-fixtures.md), paste the final outputs of ./scripts/test.sh and ./scripts/test-validate.sh, state that no Kenshi, FCS or Lua runtime was used, and list the human-only follow-ups.\n\nVerify: ./scripts/test.sh prints '4 checks, 4 green' exit 0 after your doc edits (docs are not validated by validate.sh, but run it anyway to prove nothing broke)."
    }
  ]
}
```
