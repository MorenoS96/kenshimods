# Plan — pin `validate.sh`'s `records/*.json` rules with fixture cases 25–32

## What and why (one paragraph)

`scripts/validate.sh` is the repo's pre-PR gate (AGENTS.md rule 4, run by CI on every
push/PR), and it already validates every `mods/<name>/records/*.json`: the file must parse,
the top level must be an object, at least one array must be non-empty, every element must be
an object with a non-empty `name` and `string_id`, and a `weapons` array additionally
requires the craft fields (`scrap`, `bench`, `skill`, integer `scrap_count >= 1`) and the
numeric stats (`cut_mult`, `blunt_mult`, `reach`, `weight_kg`, `value`). Those rules are
tested only three times (fixtures 2, 3, 4) and none of them pin the numeric or structural
rules — the most recent landed plan note,
`docs/plans/validate-lua-long-comments.md`, names this as the deferred follow-up: "Records-schema
fixtures were left out … That is a separate, unrelated gap … It stays a follow-up."
Adding fixtures needs no validator change: every expectation below was run against the
current validator before this plan was written. The result is regression protection for
the next mod someone adds, which is the smallest item that closes a gap the repo itself
named and can be finished in one job.

Everything else outstanding is explicitly human-only (build the `.mod` in the FCS, replace
placeholder meshes) per AGENTS.md rule 2 and the "Human-only follow-ups" section of every
plan, so there is no agent-doable mod content to add next.

## Evidence (run, not read)

Reproduced on this machine in a throwaway `mods/` tree (cwd inside it,
`bash <repo>/scripts/validate.sh`), exit 1 with exactly these lines:

```
FAIL toparray: mods/toparray/records/x.json: top level must be an object of record arrays
FAIL strarray: mods/strarray/records/x.json: notes[0] is not a record object
FAIL emptyname: mods/emptyname/records/weapons.json: weapons[0]: missing or empty 'name'
FAIL missingcraft: mods/missingcraft/records/weapons.json: weapons[0]: missing or empty 'scrap'
FAIL zerocount: mods/zerocount/records/weapons.json: weapons[0]: 'scrap_count' must be an integer >= 1
FAIL boolcount: mods/boolcount/records/weapons.json: weapons[0]: 'scrap_count' must be an integer >= 1
FAIL strmult: mods/strmult/records/weapons.json: weapons[0]: missing or non-numeric 'cut_mult'
FAIL emptyarr: mods/emptyarr/records/x.json: no non-empty array of record objects
exit=1
```

and, in the same tree, `{"benches":[{"name":"Bench","string_id":"b1"}]}` and a complete
weapon record alongside `"meshes":[]` both report `OK` with exit 0.
`./scripts/test.sh` currently prints `4 checks, 4 green` and `test-validate.sh` prints
`24 passed, 0 failed`.
Re-verified on this branch during the answer-folding step (no `answers.md` was staged, so the
AUTO MODE resolutions below stand): the ten fixtures above reproduce exactly those eight FAIL
lines and exit 1, the two good fixtures print a bare `OK` and exit 0, `test-validate.sh` prints
`24 passed, 0 failed`, and the current changelog top entry is 0.7, so the new entry is 0.8. The `check` helper passes its third argument to `grep -qE`, so
`weapons\[0\]:` must be escaped: verified `printf '…weapons[0]: missing or empty '"'"'name'"'"'' |
grep -qE 'weapons\[0\]: missing or empty .name.$'` matches, while the unescaped
`weapons[0]:` does not.

## Decisions

- **Fixtures only, no validator change.** `docs/plans/beastforge-weaponry-records-and-validator.md`
  decides record validation is deliberately "generic + shallow". Two tempting extras —
  duplicate `string_id` detection, and `cost`/`research` checks for bench arrays — are new
  features nobody asked for and are already covered for the one real mod by
  `scripts/test-records.py`. Resolved (auto): pin existing behaviour, do not extend the schema.
- **New cases go in `scripts/test-validate.sh`, not a fifth script.** AGENTS.md and README list
  exactly four checks and CI runs `./scripts/test.sh`; a new script would change the
  documented gate for no benefit. Resolved (auto): extend the existing suite, numbered 25–32.
- **Ten fixture files, eight assertions.** Pairs that test one rule from both sides
  (`name` empty vs. filled, `scrap_count` 0 vs. `true`, non-weapon record OK vs. empty array)
  use `check_two`, the precedent set by 15a/15b, 18a/18b and 24a/24b, so the suite reads
  `32 passed, 0 failed`, not 34. Resolved (auto): the docs must state the file/assertion
  counts explicitly, as the 24a/24b note does.
- **Each fixture carries only the record file** (no `.mod`, no Lua, no settings), so the
  PASS/FAIL can only come from the records rule. Fixture 2 already shows that a
  `records/x.json` alone satisfies the "has a mod" requirement.
- **A top-level array of strings is a violation, not a tolerated field.** It currently FAILs
  as "not a record object"; fixture 26 pins it so any future loosening is a deliberate change.
- **`test.sh` itself still has no test.** It is a real gap named in
  `docs/plans/repo-test-harness.md`, but it is a 20-line wrapper whose four checks are each
  pinned elsewhere; left as the next follow-up rather than bundled here.

## Subtasks

1. **Add fixture cases 25–32 for the `records/*.json` rules** — only `scripts/test-validate.sh`.
2. **Record the change in the docs** (after 1, because it must quote 1's real output) —
   `CHANGELOG-beastforge-weaponry.md`, `assumptions.md`, `result.md`, and the `AGENTS.md`
   line that describes what `test-validate.sh` pins.

## Open questions

None. The validator's behaviour, the message wording and the fixture numbering were all
verified by running the current scripts; no human decision is needed before implementation.

Sources read: repo README, AGENTS.md, `scripts/*`, `docs/plans/*`, the CHANGELOG. The Obsidian
vault at `/home/morenoschuenemann/obsidian/VaultForPi/ObsidianPi` contains no note mentioning
kenshimods (grep found nothing), so it added nothing to this plan.

## plan.json

```json
{
  "task": "validate-records-fixtures",
  "repo": "MorenoS96/kenshimods",
  "summary": "scripts/validate.sh already validates mods/<name>/records/*.json (must parse, top level an object, at least one non-empty array, every element an object with non-empty name and string_id, and for a weapons array the craft fields and numeric stats), but only fixtures 2, 3 and 4 touch records and none pin the numeric or structural rules. The most recent plan note names this as a deferred follow-up. Add ten fixture files (cases 25-32, eight assertions, using the existing fixture/run_validate/check/check_two helpers) that pin those rules against the validator as it stands - no validator logic change - then record the change in the changelog, assumptions.md, result.md and AGENTS.md. Verification is ./scripts/test.sh printing 4 checks, 4 green and ./scripts/test-validate.sh printing 32 passed, 0 failed.",
  "open_questions": [],
  "subtasks": [
    {
      "id": 1,
      "title": "Fixture cases 25-32 pin validate.sh's records rules",
      "prompt": "Extend scripts/test-validate.sh with fixture cases numbered 25-32 that pin the records/*.json rules of scripts/validate.sh. Do NOT change scripts/validate.sh, scripts/test.sh, scripts/test-records.py, scripts/test-lua-settings.py, mods/**, .github/** or any doc - this subtask edits only scripts/test-validate.sh.\n\nUse the helpers already in the file: `fixture <case> <modname>` creates $TMP/<case>/mods/<modname>/, you then write the record file with mkdir -p \"$TMP/<case>/mods/<modname>/records\" and printf, `run_validate <case>` sets OUT and CODE, `check <case> <exit> <ERE>` asserts, and `check_two` counts a good/bad pair as ONE assertion. Give each fixture only a records file (no .mod, no Lua, no settings) so the result can only come from the records rule.\n\nWrite the expected messages exactly as the current validator emits them, and note that check's third argument is an extended regex for grep -qE, so escape the bracket: weapons\\[0\\]:. Verified expectations (each run against the current validate.sh before this plan was written):\n- 25 top-level array: [{\"name\":\"x\",\"string_id\":\"y\"}] -> exit 1, '^FAIL toparray:.*top level must be an object of record arrays$'\n- 26 array of strings: {\"notes\":[\"a\",\"b\"]} -> exit 1, '^FAIL strarray:.*notes\\[0\\] is not a record object$'\n- 27a/27b pair (check_two): a full weapon record with \"name\":\"\" -> exit 1 matching weapons\\[0\\]: missing or empty 'name'; the same record with \"name\":\"Bone Club\" -> exit 0 '^OK$'\n- 28 whitespace-only string_id: {\"weapons\":[{\"name\":\"Bone Club\",\"string_id\":\"   \"}]...other weapon fields valid} -> exit 1 matching weapons\\[0\\]: missing or empty 'string_id'\n- 29a/29b pair (check_two): \"scrap_count\":0 -> exit 1 matching 'scrap_count' must be an integer >= 1; \"scrap_count\":true -> exit 1 same message\n- 30 weapon record missing the craft field scrap (has name, string_id, bench, skill, scrap_count and all stats) -> exit 1 matching weapons\\[0\\]: missing or empty 'scrap'\n- 31 string stat: \"cut_mult\":\"0.1\" with every other field valid -> exit 1 matching weapons\\[0\\]: missing or non-numeric 'cut_mult'\n- 32a/32b pair (check_two): {\"benches\":[{\"name\":\"Beakthing Bench\",\"string_id\":\"bfw_bench\"}]} (a non-weapons array needs only name and string_id) -> exit 0 '^OK$'; {\"weapons\":[]} -> exit 1 matching no non-empty array of record objects\n\nAdd a one-line comment above each case saying which rule it pins, and extend the file's header comment to name the record rules now pinned. Before editing, run ./scripts/test-validate.sh and record the output; after editing, run it again and quote both in your commit message or result notes: it must read 32 passed, 0 failed. Also run ./scripts/test.sh and confirm 4 checks, 4 green with exit 0. If any expectation does not match the validator's actual output, quote the actual output and pin that instead - do not change validate.sh."
    },
    {
      "id": 2,
      "after": 1,
      "title": "Record the records fixtures in CHANGELOG, assumptions.md, result.md and AGENTS.md",
      "prompt": "Subtask 1 (already merged on this branch) added fixture cases 25-32 to scripts/test-validate.sh, pinning validate.sh's records/*.json rules with no change to the validator itself. Write the documentation for it. Files you may touch: CHANGELOG-beastforge-weaponry.md, assumptions.md, result.md, AGENTS.md. Do NOT touch scripts/**, mods/**, .github/** or docs/plans/** (docs/plans/validate-records-fixtures.md already holds this plan).\n\n- CHANGELOG-beastforge-weaponry.md: add a new '## 0.8 — ...' entry at the top (the current top entry is 0.7), following the style of 0.7: what the gap was, the rule list now pinned, the fixture count before and after, and the verification output.\n- AGENTS.md: update the sentence describing test-validate.sh so it names the record rules now pinned (top level must be an object, at least one non-empty array, every element an object with non-empty name and string_id, weapons arrays need scrap/bench/skill and an integer scrap_count >= 1 plus numeric cut_mult/blunt_mult/reach/weight_kg/value), and keep the rest of the file unchanged.\n- assumptions.md: append a short section with one line per decision: fixtures only (no validator change, per the generic+shallow decision in docs/plans/beastforge-weaponry-records-and-validator.md); ten fixture files counted as eight assertions because check_two counts a pair as one, so the suite reads 32 passed; brackets must be escaped in check's regex; the top-level-array-of-strings case stays a violation and is pinned; scripts/test.sh still has no test of its own and stays a named follow-up.\n- result.md: name the chosen step and why it is the logical next one (the deferred follow-up named in docs/plans/validate-lua-long-comments.md), list the files changed, and record the human-only follow-ups unchanged: the .mod binary must still be built by a human in the FCS (AGENTS.md rule 2) and the placeholder meshes still need real art.\n\nBefore writing, run ./scripts/test.sh and ./scripts/test-validate.sh on this branch and quote their real output in the changelog and result.md - never claim a check passed without having run it. Note that no Kenshi, FCS or Lua runtime is used by this job; state that in result.md. Finish with ./scripts/test.sh printing 4 checks, 4 green."
    }
  ]
}
```
