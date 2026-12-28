# Plan — teach `scripts/validate.sh` Lua's long comments and long strings

## What and why (one paragraph)

`scripts/validate.sh` is the repo's pre-PR gate (AGENTS.md rule 4, run by
`scripts/test.sh` and by `.github/workflows/tests.yml` on every push and PR). Its Lua
block-balance check strips comments and string literals with a regex before counting
`function|if|for|while|do|end`, and that regex only knows level-0 long forms
(`--[[ ... ]]`, `[[ ... ]]`). A perfectly valid Lua file that uses Lua's level-N long
forms — `--[==[ ... ]==]` or `[=[ ... ]=]` — is mis-tokenised: the words inside the
comment/string are counted as block keywords, so the gate reports a false FAIL and a
legitimate mod script can never merge. The validator itself admits this in a
`shortcut:` comment ("does not know `--[==[ ... ]==]` comments"), which is the repo's own
marker for the next upgrade. Every roadmap item the repo names is either done or
explicitly human-only (the `beastforge-weaponry.mod` binary and real meshes, per
`CHANGELOG-beastforge-weaponry.md` and `docs/plans/repo-test-harness.md`), so per the job
rules the logical next step is this pinned, self-contained bug fix: write the failing
fixtures first, fix the one regex, and record it in the changelog and a plan note. No
Kenshi, FCS or Lua runtime is needed.

## Evidence (reproduced on this machine, not read)

Baseline on branch `machinist/t_f7a4f4d5c8bbce5b`: `./scripts/test.sh` → `4 checks, 4 green`,
exit 0; `test-validate.sh` 21 passed; `test-records.py` "OK: 8 weapons, 12 benches, 13
settings"; `test-lua-settings.py` 19 passed (lupa 2.9 installed).

A throwaway repo in `/tmp/vtmp` with `mods/m/m.mod` (empty dummy, so the FAIL can only come
from the Lua check) and `mods/m/scripts/init/x.lua`:

```
$ printf -- '--[==[ line one\nline two with an end\n]==]\nif a then print(1) end\n' > x.lua
$ bash <repo>/scripts/validate.sh
FAIL m: mods/m/scripts/init/x.lua block keywords unbalanced (opens=1 ends=2)      -> exit 1

$ printf -- 'local s = [=[ an end here ]=]\nprint(s)\n' > x.lua
FAIL m: mods/m/scripts/init/x.lua block keywords unbalanced (opens=0 ends=1)      -> exit 1

$ printf -- 'if a then\n' > x.lua          # real imbalance, must still FAIL
FAIL m: mods/m/scripts/init/x.lua block keywords unbalanced (opens=1 ends=0)      -> exit 1
```

Both files are valid Lua; only the real `if`/`end` exist. Level 0 (`--[[ ... ]]`) is already
handled — fixture case 13 passes — which is why nobody noticed.

## Design decisions

- **Fix the regex, not the architecture.** Replace the two level-0 alternatives in the
  `SKIP` pattern with level-capturing ones:
  ```python
  SKIP = re.compile(r"--\[(=*)\[.*?\]\1\]|--[^\n]*|\[(=*)\[.*?\]\2\]|\"(?:\\.|[^\"\\])*\"|'(?:\\.|[^'\\])*'", re.S)
  ```
  Ordering must be preserved: long comment before the `--[^\n]*` line comment, long string
  before the short-string alternatives. **Gotcha:** the second capture group is group 2, so
  the long-string alternative must backreference `\2`, not `\1`; with `\1` that alternative
  never matches (verified). I checked this pattern against every Lua string in the 21
  existing fixtures and the real
  `mods/beastforge-weaponry/scripts/init/beastforge-weaponry.lua`: every expected PASS/FAIL
  is unchanged, and the two new cases become OK.
- **Three new fixtures, not one.** Case 22: multi-line `--[==[ ... ]==]` containing `end` →
  OK. Case 23: `[=[ ... ]=]` long string containing `end` → OK. Case 24a/24b: a long comment
  next to a genuinely unterminated `if` still FAILs, paired with the same file where the `end`
  is restored → OK. The pair proves the fix does not hide real imbalance, matching the style
  of cases 15a/18a. Four Lua files, three new assertions: `check_two` counts the 24a/24b pair
  as one check, so the suite goes from `21 passed, 0 failed` to `24 passed, 0 failed` (run on
  this branch).
- **The `shortcut:` comment is updated by the same subtask that edits the regex**, so the
  comment never claims something the code no longer does. The remaining limit it should
  describe is "no real Lua lexer": a truly unterminated quote still swallows the rest of the
  file. That half is deliberately **not** fixed — Lua allows literal newlines inside `"..."`,
  so the greedy match behaves like a real lexer for well-formed input, and an unterminated
  quote is a syntax error the game's Lua would reject too. Fixing it needs a lexer, not a
  bigger regex.
- **Nothing else changes.** Settings grammar, records schema, the stack-based `do` pairing
  and `repeat/until` handling stay byte-identical; the 21 fixtures pin them.

## Subtasks

1. **Fix the Lua tokeniser in `scripts/validate.sh` and pin it with fixtures** — files:
   `scripts/validate.sh`, `scripts/test-validate.sh` only. Add cases 22, 23, 24a, 24b in the
   existing `fixture`/`run_validate`/`check`/`check_two` style; run the new cases before the
   regex change to show them RED (the 21 old cases must still pass), then change the regex and
   the `shortcut:` comment, then `./scripts/test.sh` green and `test-validate.sh` at
   `24 passed, 0 failed`.
2. **Record it in the docs** (after 1) — files: `CHANGELOG-beastforge-weaponry.md` (new `## 0.7`
   entry at the top, keeping the "Still TODO, by a human" line), a new
   `docs/plans/validate-lua-long-comments.md` shaped like `docs/plans/repo-test-harness.md`,
   and `assumptions.md`. No behaviour changes.

2 depends on 1 because the changelog states the fix as fact.

## Open questions

None.

## Resolved (auto)

- Resolved (auto): is `--[[ ]]` broken too? — No, level 0 already works (fixture 13); only
  level ≥ 1 breaks. Source: reproduction above and the `SKIP` regex in `scripts/validate.sh`.
- Resolved (auto): should the "unbalanced quote" half of the `shortcut:` comment also be fixed?
  — No; Lua allows literal newlines inside `"..."`, so greedy matching matches a real lexer,
  and an unterminated quote is a Lua syntax error anyway. The comment keeps only that limit.
- Resolved (auto): how many fixtures? — Four cases (22, 23, 24a, 24b), one per new grammar form
  plus a guard pair proving real imbalance is still caught, mirroring cases 15a/18a.
- Resolved (auto): what total will `test-validate.sh` print afterwards? — `24 passed, 0 failed`.
  It has 21 assertions today and `check_two` counts 24a/24b as one, so three assertions are
  added, not four. Verified by running the suite on this branch.
- Resolved (auto): who edits the `shortcut:` comment in `validate.sh`? — Subtask 1, since it
  owns that file; subtask 2 touches only `.md` files, so the two diffs cannot collide.
- Resolved (auto): should the records-schema rules in `validate.sh` (scrap_count type, empty
  array, non-object top level) also get fixtures? — Deliberately excluded: unrelated second
  improvement, would blow the diff past one job. Noted as a follow-up in the plan note.
- Resolved (auto): where does a repo-wide change get recorded? — `CHANGELOG-beastforge-weaponry.md`
  (the only changelog, per `docs/mod-workflow.md`) plus a new `docs/plans/<task>.md`, as prior
  jobs did.
- Resolved (auto): the step cannot produce a `.mod` binary (AGENTS.md rule 2: FCS is a Windows
  GUI app under Proton, no Lua interpreter here) — the deliverable is the validator fix, its
  fixtures and the docs; `result.md` must say so.

## plan.json

```json
{
  "task": "validate-lua-long-comments",
  "repo": "MorenoS96/kenshimods",
  "summary": "scripts/validate.sh is the repo's hard pre-PR gate, but its regex Lua tokeniser only understands level-0 long comments and long strings (--[[ ]]] and [[ ]]). A valid mod script using --[==[ ]==] or [=[ ]=] is mis-tokenised and the gate reports a false FAIL, so legitimate Lua can never merge. The validator's own shortcut: comment names this exact gap. Reproduced on this machine: a valid file with a long comment containing 'end' reports 'block keywords unbalanced (opens=1 ends=2)' and exit 1. The step writes the failing fixtures first, then replaces the two level-0 alternatives in the SKIP regex with level-capturing ones (using backreference \\1 for the comment and \\2 for the string), keeps the order long-comment-before-line-comment and long-string-before-short-string, and pins the behaviour with four new fixture cases including a guard pair proving genuine imbalance is still caught. Everything else in validate.sh stays byte-identical.",
  "open_questions": [],
  "subtasks": [
    {
      "id": 1,
      "title": "Fix validate.sh Lua tokeniser for --[==[ ]==] and [=[ ]=] and pin it with fixtures",
      "prompt": "Repo: MorenoS96/kenshimods. Files you may touch: scripts/validate.sh and scripts/test-validate.sh. Nothing else — no .md, no scripts/test.sh, scripts/test-records.py, scripts/test-lua-settings.py, mods/** or records/*.json.\n\nBUG (reproduce it yourself before editing). In scripts/validate.sh the Lua block-balance check strips comments/strings with:\n  SKIP = re.compile(r\"--\\[\\[.*?\\]\\]|--[^\\n]*|\\[\\[.*?\\]\\]|\\\"(?:\\\\.|[^\\\"\\\\])*\\\"|'(?:\\\\.|[^'\\\\])*'\", re.S)\nIt only handles level 0. Create a temp dir with mods/m/m.mod (empty) and mods/m/scripts/init/x.lua containing a level-1 long comment with 'end' inside plus a real 'if a then print(1) end', run bash scripts/validate.sh with cwd in that temp dir, and you get: FAIL m: mods/m/scripts/init/x.lua block keywords unbalanced (opens=1 ends=2), exit 1. A level-1 long string local s = [=[ an end here ]=] gives the same kind of false FAIL (opens=0 ends=1). The file is valid Lua; this is a false rejection of a real mod script.\n\nDo it test-first.\n1. Add fixture cases 22, 23, 24a, 24b to scripts/test-validate.sh using the existing helpers, matching the style of cases 15a/18a (comment above the case, fixture <case> <modname>, printf the Lua file, run_validate <case>, check <case> <expected-exit> <regex>). Give each Lua-only fixture an empty dummy .mod (printf '' > .../<name>.mod) so the FAIL/OK can only come from the Lua check, like cases 6/9/19. Expected outcomes:\n   - 22 longcommentlevel1: the file --[==[ line one\\nline two with an end\\n]==]\\nif a then print(1) end\\n -> exit 0, output '^OK$'\n   - 23 longstringlevel1: 'local s = [=[ an end here ]=]\\nprint(s)\\n' -> exit 0, '^OK$'\n   - 24a unbalancednexttolongcomment: a long comment --[==[ an end inside ]==] plus 'if a then' with no end -> exit 1, regex '^FAIL unbalancednexttolongcomment: mods/unbalancednexttolongcomment/scripts/init/x\\.lua block keywords unbalanced \\(opens=1 ends=0\\)$'\n   - 24b the same file with the missing end restored -> exit 0, '^OK$' (use check_two for the 24a/24b pair).\n   Run ./scripts/test-validate.sh and show that the new cases FAIL while the old 21 still pass — this is the red state; put its exact output in your result notes.\n2. Fix the regex in scripts/validate.sh, keeping the alternatives in this order (long comment, line comment, long string, double-quoted, single-quoted):\n  SKIP = re.compile(r\"--\\[(=*)\\[.*?\\]\\1\\]|--[^\\n]*|\\[(=*)\\[.*?\\]\\2\\]|\\\"(?:\\\\.|[^\\\"\\\\])*\\\"|'(?:\\\\.|[^'\\\\])*'\", re.S)\n  The long-string alternative must backreference \\2 (its own group), not \\1; with \\1 it never matches.\n3. Update the shortcut: comment above that loop so it no longer claims --[==[ ]==] is unhandled. It should say the remaining limit is that regex stripping still miscounts a file with an unterminated quote, and that the upgrade path is a real Lua lexer (lupa or a tokenising parser).\n4. Verify: ./scripts/test.sh must print '4 checks, 4 green' and exit 0 (test-lua-settings.py may print SKIP if lupa is absent; that is expected, not a failure). Also re-run ./scripts/test-validate.sh alone and confirm '24 passed, 0 failed' — three new assertions, because check_two counts the 24a/24b pair as one check. Do not change any other part of validate.sh: the settings grammar, the records schema and the stack-based do/for pairing are pinned by the 21 existing fixtures and must still pass.\n5. Commit on the task branch with a message like 'fix(validate.sh): handle Lua level-N long comments and long strings; add fixtures 22-24'. In result.md, name the chosen step (the validator false-FAIL reproduced above) and note that no .mod binary is produced because the FCS is a Windows GUI app and there is no Lua interpreter on this machine (AGENTS.md rule 2)."
    },
    {
      "id": 2,
      "after": 1,
      "title": "Record the validator fix in the changelog, plan note and assumptions",
      "prompt": "Repo: MorenoS96/kenshimods. Subtask 1 has already landed: scripts/validate.sh now tokenises Lua level-N long comments (--[==[ ]==]) and long strings ([=[ ]=]), its shortcut: comment was updated, and scripts/test-validate.sh has fixture cases 22, 23 and the 24a/24b guard pair (24 assertions in the suite now). Files you may touch: CHANGELOG-beastforge-weaponry.md, docs/plans/validate-lua-long-comments.md (create it), assumptions.md. Do not change any script or test.\n\n1. CHANGELOG-beastforge-weaponry.md: add a new '## 0.7 — validate.sh understands Lua long comments and long strings (2026-12-28)' entry at the TOP, above '## 0.6'. Write it in the same voice as 0.6: state the false FAIL that was reproduced ('FAIL ... block keywords unbalanced (opens=1 ends=2)' on a valid file with --[==[ ... ]==] containing 'end'), the regex change, the four new fixture files (three assertions, 24a/24b sharing one check_two), and keep the closing 'Still TODO, by a human' line (the .mod binary and real meshes) unchanged. Link the new plan note.\n2. docs/plans/validate-lua-long-comments.md: follow the shape of docs/plans/repo-test-harness.md — 'What and why (one paragraph)', 'Evidence (run, not read)' with the actual before/after validate.sh output, 'Decisions' (why a regex and not a Lua lexer; why the unterminated-quote limit is left as a shortcut; why the long-string alternative must use backreference \\2; why records-schema fixtures were left out), 'Open questions: None', and 'Human follow-ups' (the .mod binary and meshes).\n3. assumptions.md: append a section for this step with one line per decision, matching the existing bullet style (the level-0 forms already worked so only level >= 1 was broken; the fix does not add a Lua lexer; 4 fixtures chosen to cover both new forms plus a guard pair; no .mod produced because FCS cannot run headlessly).\n4. Verify nothing broke: run ./scripts/test.sh and confirm '4 checks, 4 green' (test-lua-settings.py printing SKIP is fine). Commit on the task branch with a message like 'docs: record the validate.sh Lua long-comment fix'."
    }
  ]
}
```
