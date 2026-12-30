# Plan — make `scripts/validate.sh` catch unfinished Lua literals

## What and why (one paragraph)

`scripts/validate.sh` is the repo's hard pre-PR gate (AGENTS.md rule 4, run by
`scripts/test.sh` and by `.github/workflows/tests.yml` on every push and PR). Its Lua check
strips comments and string literals with one regex and then counts block keywords, so a file
whose literal is *never closed* is either silently blessed or blamed on the wrong thing. This
is the one gap the repo itself names and defers: `docs/plans/validate-lua-long-comments.md`
("The unterminated-quote limit stays a shortcut … catching it needs a lexer, not a longer
regex") and the `shortcut:` comment on line 32 of `scripts/validate.sh`, whose stated upgrade
path is "a real Lua lexer". Every other roadmap item is done or explicitly human-only (build
`beastforge-weaponry.mod` in the FCS, real Beastforge meshes — AGENTS.md rule 2), so closing
this gap is the smallest step an agent can take that moves the project forward: it is the
check that gates every future mod script, and it currently lets broken Lua through.

## Evidence (run on this machine, not read)

Branch `machinist/t_e404f23b5f845871` @ `8bb8c0d`. Baseline: `./scripts/test.sh` → `4 checks,
4 green`, exit 0; `test-validate.sh` → `37 passed, 0 failed`; `test-records.py` → `OK: 8
weapons, 12 benches, 13 settings`; `test-lua-settings.py` → `19 passed, 0 failed` (lupa 2.9).
Throwaway `mods/m/scripts/init/x.lua`, `bash scripts/validate.sh` from that tree:

| x.lua contains | validate.sh today | Lua 5.1 (lupa `execute`) says |
|---|---|---|
| `local s = "an end here` | `FAIL … block keywords unbalanced (opens=0 ends=1)` (wrong reason) | `unfinished string near '"an end here'` |
| `--[[ never closed, and an end here` | `OK`, exit 0 (silently accepted) | `unfinished long comment (starting at line 1) near <eof>` |
| `local s = [=[ open` + `print(1)` | `OK`, exit 0 | `unfinished long string (starting at line 1) near <eof>` |

A prototype of the replacement scanner (written in `/tmp`, not in the repo) was run through the
whole existing suite: `bash scripts/test-validate.sh` with the prototype in place reports
`37 passed, 0 failed`, exit 0, i.e. none of the 37 pinned assertions change verdict, and the
three bad files above are all caught. `mods/beastforge-weaponry/scripts/init/beastforge-weaponry.lua`
(143 lines) also stays clean under the scanner, so the gate cannot break the only real mod.

## Design decisions

- **A ~30-line character scanner inside the existing python3 heredoc, not a dependency.**
  `validate.sh` declares itself dependency-free (bash, coreutils, python3 stdlib). Using `lupa`
  to compile every Lua file is rejected: CI installs lupa best-effort
  (`continue-on-error: true`), so the gate would need two code paths. Full syntax checking
  already exists where the dependency is optional, in `scripts/test-lua-settings.py`.
  Resolved (auto): keep the gate stdlib-only.
- **Scan left to right in Lua's order**: `--[=…][` long comment → `--` line comment →
  `"…"` / `'…'` short string (honouring `\` escapes) → `[=…[` long string. Everything else is
  kept as code and fed to the existing token stack. The existing block-keyword/repeat-until
  logic is byte-identical; only the stripping step is replaced.
- **A raw newline ends a short string.** Lua 5.1/KenshiLua rejects it — verified in lupa 2.9
  (`unfinished string near '"a'`). The older plan note claiming "Lua allows literal newlines
  inside `"..."`" is wrong; the scanner follows the game's Lua. Resolved (auto).
- **The first unfinished literal is the only error reported for that file** (report it and stop
  counting blocks), so a broken quote does not also produce a spurious `block keywords
  unbalanced` line. Wording, pinned by the fixtures: `unfinished string literal at line N`,
  `unfinished long comment at line N`, `unfinished long string at line N`, emitted through the
  existing `FAIL <mod>: <file> <error>` format. Resolved (auto).
- **Long comments/strings must close at the same `=` level**; Lua does not nest them. Same rule
  the current regex implements, so cases 22 and 24a/24b stay green.
- **Fixtures and fix land in one commit.** AGENTS.md rule 4 makes `./scripts/test.sh` the gate;
  merging red fixtures without the fix would leave main failing (precedent:
  `docs/plans/beastforge-weaponry-lua-settings-companion.md` decision 1). The implementer still
  records the pre-fix output as evidence.
- **New fixture numbering.** 37 (unterminated short string), 38a/38b (`check_two` pair: an
  unclosed `--[[` FAILs, the same text with `]]` is OK — the false-positive guard), 39
  (unterminated `[=[`). Four case numbers, three assertions: the suite goes from 37 to **40
  passed** assertions, 39 case numbers. Placed after the 33–36 harness block, before the
  summary line. Resolved (auto).
- **Deliberately left out of this job**: the other `shortcut:` in the repo —
  `scripts/test-records.py` skips bench-mesh existence because the six
  `records/benches.json` mesh paths (`./mods/BBGoatsBeastforge/Buildings/Meshes/*.mesh`)
  do not resolve under the game's `mods/`. They *do* exist in the Workshop download
  `~/.local/share/Steam/steamapps/workshop/content/233860/233860…/3282759164/Buildings/Meshes/`
  (all six names match: Bonedogtable, Beakbench, Garrutable, Skimmerbench, Turtable,
  LeviathanBench), so a later job can resolve them against the workshop folder. Bundling it
  here would make one PR two unrelated changes; it is recorded as a follow-up in `result.md`.
- **Scope guards**: nothing under `mods/`, `scripts/test.sh` (pinned by cases 33–36),
  `scripts/test-records.py`, `scripts/test-lua-settings.py`, `.github/**` or the data files
  changes. AGENTS.md rule 1 is not at risk — this job never touches the game install.

## Subtasks

1. **Scanner + fixtures** (`scripts/validate.sh`, `scripts/test-validate.sh`) — write cases
   37, 38a/38b, 39, confirm they are red against the current validator, then replace the regex
   strip with the scanner and run the whole gate green.
2. **Docs record** (after 1) — `CHANGELOG-beastforge-weaponry.md` (new `## 0.10` entry),
   `AGENTS.md` (count 36→39 cases, 37→40 assertions), `README.md`, a new
   `docs/plans/validate-lua-literals.md` in the landed-record shape of
   `docs/plans/validate-lua-long-comments.md`, `assumptions.md`. Needs subtask 1's final
   numbers, hence the `after`. Subtask 2 must not touch `result.md` (subtask 1 owns it) so the
   two branches never collide.

No other files are touched, so the two branches cannot conflict.

## Open questions

None. The step is named by the repo's own plans, the bug is reproduced, and the fix was
prototyped against the existing suite before this plan was written.

## Human-only follow-ups, unchanged

- Build `beastforge-weaponry.mod` in the FCS (AGENTS.md rule 2 — Windows GUI app under Proton,
  cannot be driven headlessly).
- Replace the placeholder meshes in `records/weapons.json` / `records/benches.json`.
- (New, from this job) resolve the Beastforge bench mesh paths in `scripts/test-records.py`
  against the Workshop download folder, if that mod is installed.

## plan.json

```json
{
  "task": "validate-lua-literals",
  "repo": "MorenoS96/kenshimods",
  "summary": "scripts/validate.sh is the repo's hard pre-PR gate, but its Lua check strips comments and strings with a regex and cannot tell a closed literal from an unclosed one: 'local s = \"an end here' is blamed on block keywords, and '--[[ never closed' or 'local s = [=[ open' pass silently (reproduced on this machine; lupa 2.9 calls all three syntax errors). This is the exact gap docs/plans/validate-lua-long-comments.md and the shortcut: comment in validate.sh name as the deferred upgrade. Replace the regex strip with a ~30-line stdlib character scanner inside the existing python3 heredoc, add fixture cases 37, 38a/38b, 39 that pin the new verdicts, and record the change in CHANGELOG 0.10, AGENTS.md, README.md, a new docs/plans/validate-lua-literals.md and assumptions.md. No dependency is added; all 37 existing assertions stay green (prototyped: 37 passed, 0 failed with the scanner in place).",
  "open_questions": [],
  "subtasks": [
    {
      "id": 1,
      "title": "Scanner in validate.sh + fixture cases 37-39",
      "prompt": "Repo: MorenoS96/kenshimods (Kenshi mod repo; follow AGENTS.md). Touch ONLY scripts/validate.sh and scripts/test-validate.sh. Do not touch scripts/test.sh, scripts/test-records.py, scripts/test-lua-settings.py, anything under mods/, .github/**, docs/, README.md, AGENTS.md, CHANGELOG-beastforge-weaponry.md or assumptions.md (another subtask owns the docs). result.md at the repo root is yours: write your job record there.\n\nThe bug, reproduce it first and paste the output into result.md. In a throwaway dir containing mods/m/scripts/init/x.lua, run `bash <repo>/scripts/validate.sh` with cwd in that dir:\n  x.lua = 'local s = \"an end here\\n'                 -> FAIL m: ... block keywords unbalanced (opens=0 ends=1)  (the real fault is the unclosed quote)\n  x.lua = '--[[ never closed, and an end here\\n'      -> OK, exit 0  (invalid Lua, silently accepted)\n  x.lua = 'local s = [=[ open\\nprint(1)\\n'           -> OK, exit 0  (invalid Lua, silently accepted)\nlupa 2.9 (installed) reports 'unfinished string', 'unfinished long comment (starting at line 1) near <eof>' and 'unfinished long string ... near <eof>' for the same three files, so all three ARE syntax errors in the game's Lua.\n\nStep 1 - write the fixtures FIRST (red). In scripts/test-validate.sh, after the cases 33-36 harness block and before the final 'echo \"-----\"' summary, add exactly these three cases, reusing the existing fixture/run_validate/check/check_two helpers:\n  # 37. an unterminated string literal is a syntax error, not a keyword imbalance\n  fixture 37 unterminatedstring\n  mkdir -p \"$TMP/37/mods/unterminatedstring/scripts/init\"\n  printf 'local s = \"an end here\\n' > \"$TMP/37/mods/unterminatedstring/scripts/init/x.lua\"\n  run_validate 37\n  check 37 1 '^FAIL unterminatedstring: mods/unterminatedstring/scripts/init/x\\.lua unfinished string literal at line 1$'\n  # 38a/38b. an unclosed --[[ long comment FAILs; the same text with the closing ]] is OK (false-positive guard)\n  fixture 38a unclosedlongcomment\n  mkdir -p \"$TMP/38a/mods/unclosedlongcomment/scripts/init\"\n  printf -- '--[[ never closed, and an end here\\n' > \"$TMP/38a/mods/unclosedlongcomment/scripts/init/x.lua\"\n  fixture 38b closedlongcomment\n  mkdir -p \"$TMP/38b/mods/closedlongcomment/scripts/init\"\n  printf -- '--[[ never closed, and an end here ]]\\n' > \"$TMP/38b/mods/closedlongcomment/scripts/init/x.lua\"\n  check_two 38a 1 '^FAIL unclosedlongcomment: mods/unclosedlongcomment/scripts/init/x\\.lua unfinished long comment at line 1$' 38b 0 '^OK$'\n  # 39. an unterminated [=[ long string\n  fixture 39 unterminatedlongstring\n  mkdir -p \"$TMP/39/mods/unterminatedlongstring/scripts/init\"\n  printf 'local s = [=[ open\\nprint(1)\\n' > \"$TMP/39/mods/unterminatedlongstring/scripts/init/x.lua\"\n  run_validate 39\n  check 39 1 '^FAIL unterminatedlongstring: mods/unterminatedlongstring/scripts/init/x\\.lua unfinished long string at line 1$'\nEvery fixture line above is literal bash, paste it as-is. Also add one line to the file's header comment listing what the suite now pins (add 'unfinished Lua string and long-comment literals' to the existing list).\nRun ./scripts/test-validate.sh and paste the output: 37 must PASS and 38a and 39 must FAIL before the fix. That is the red evidence.\n\nStep 2 - the fix, in scripts/validate.sh, inside the existing `python3 - \"$lua\" <<'PY'` heredoc in the `while IFS= read -r lua; do ... done < <(find \"$dir\" -name '*.lua' -size +0)` loop. Replace ONLY the SKIP regex + finditer strip. Keep the token-stack block counting and the repeat/until check byte-identical. Write a single left-to-right scanner `strip_literals(src)` that returns (code, err):\n  - at `--`: if followed by `[`, read the `=` level, require `[`, then find the matching `]` + same `=` count + `]`; if absent, return err 'unfinished long comment at line <line where --[[ starts>'. Otherwise it is a line comment: skip to the next newline (or EOF).\n  - at `\"` or `'`: scan with `\\` escapes to the matching quote; a raw newline or EOF before the closing quote is Lua 5.1's 'unfinished string' - return err 'unfinished string literal at line <line where the quote starts>'. Lua 5.1 does NOT allow raw newlines inside a short string (verified with lupa 2.9), so stopping at the newline is correct.\n  - at `[` followed by `=`* and `[`: a long string; find the matching close at the same level; if absent, err 'unfinished long string at line <line where [=[ starts>'. A bare `[` (no `[` after) is ordinary code.\n  - anything else: append to code and advance.\nIn the heredoc: code, err = strip_literals(src); if err: print(err); sys.exit(0). So an unfinished literal reports exactly one error and the block count is not also printed. Emit the FAIL through the existing `echo \"FAIL $name: $lua $err\"` path - no change to the message format. Replace the current `shortcut:` comment above the loop with one naming the real remaining limit in the repo's `shortcut: <limit>, <upgrade path>` form, e.g. the scanner only guarantees literals are closed and block keywords/repeat-until balance - it does not check Lua syntax inside code (no keyword, table or goto validation); upgrade path is compiling each file with lupa in scripts/test-lua-settings.py or running `luac -p`.\n\nStep 3 - verify and paste every command's real output into result.md:\n  ./scripts/test.sh                 -> '4 checks, 4 green', exit 0\n  ./scripts/test-validate.sh        -> '40 passed, 0 failed', exit 0 (39 case numbers, 40 assertions: 37, the 38a/38b pair as one, 39)\n  ./scripts/validate.sh             -> OK, exit 0 (the real beastforge-weaponry.lua still passes)\nAlso show that the three bad files from Step 1 now FAIL with the literal message and exit 1. State in result.md, per AGENTS.md rule 2, that no Kenshi, FCS or game Lua runtime was used - only bash and python3 stdlib (lupa only for the evidence in the table).\nCommit on the task branch with the fixture names in the commit message (precedent: 'fix(validate.sh): ...' plus 'test: pin ... fixtures 37-39'), and name in result.md why this was the logical next step: it is the only agent-doable item the repo's own plans still name as unfinished."
    },
    {
      "id": 2,
      "after": 1,
      "title": "Docs: changelog 0.10, counts, plan note",
      "prompt": "Repo: MorenoS96/kenshimods. Touch ONLY: CHANGELOG-beastforge-weaponry.md, AGENTS.md, README.md, the new file docs/plans/validate-lua-literals.md, and assumptions.md. Do NOT touch scripts/**, mods/** (including its README.md and AGENTS.md), .github/**, docs/plans/ other files, or result.md (subtask 1 owns it). Your branch already contains subtask 1's change, so run the commands and quote what you actually measure.\n\nWhat landed (state as fact, do not re-implement): scripts/validate.sh's Lua check no longer strips comments and strings with a regex; it uses a single left-to-right character scanner that reports an unclosed `\"...\"`, `'...'`, `--[[ ... ]]` or `[=[ ... ]=]` as `FAIL <mod>: <file> unfinished string literal at line N` / `unfinished long comment at line N` / `unfinished long string at line N`, then skips the block count for that file. Before the fix those files either silently passed or were blamed on 'block keywords unbalanced'. Fixture cases 37, 38a/38b, 39 pin it (38a/38b is one check_two assertion), so the suite is 39 case numbers and 40 assertions, up from 36/37.\n\nRun first and quote the real output: ./scripts/test.sh (expect '4 checks, 4 green', exit 0) and ./scripts/test-validate.sh (expect '40 passed, 0 failed'; if your branch differs, report what you measured and use those numbers in every doc you write).\n\n1. CHANGELOG-beastforge-weaponry.md: add '## 0.10 - validate.sh catches unfinished Lua literals (2026-12-30)' at the very top, in the same 'the gap / what was pinned / verification' shape as the 0.9 and 0.8 entries, including the before/after table of the three failing files and the note that repo-wide harness changes live in this file because it is the repo's only changelog. Keep the existing 'Still TODO, by a human' follow-ups.\n2. AGENTS.md: the Validate & test paragraph currently says 'All 36 cases - 37 assertions, since 34 is the pair 34a/34b - pass and pin the validator's behaviour (...)'. Update the numbers and add the new pinned rule to the parenthetical list (unfinished Lua string and long-comment literals). Keep the sentence about cases 33-36 pinning test.sh.\n3. README.md: update the test-validate.sh paragraph ('All cases currently pass and pin the validator's behaviour, and cases 33-36 also pin test.sh itself') so it names the literal-catch fix and the new count. Do not restructure the README or change the command block.\n4. docs/plans/validate-lua-literals.md: a job record in the exact shape of docs/plans/validate-lua-long-comments.md - 'What and why (one paragraph)', 'Evidence (run, not read)' with the reproduced FAIL/OK lines and the final gate output, 'Decisions' (scanner in the existing heredoc rather than adding lupa to the gate; the first unfinished literal is the only error printed for that file; Lua 5.1 rejects raw newlines inside short strings, so the scanner stops at the newline - the older note in docs/plans/validate-lua-long-comments.md that 'Lua allows literal newlines inside \"...\"' is wrong and this plan corrects it; fixtures and fix in one commit so the gate is never red; the new shortcut: comment names what is still unchecked), an 'Open questions: None' section, and 'Human-only follow-ups, unchanged by this job' (build beastforge-weaponry.mod in FCS, replace placeholder meshes) plus the follow-up that scripts/test-records.py still skips the Beastforge bench mesh paths because they only resolve in the Workshop download folder (workshop id 3282759164) - note it as someone else's later job, do not fix it here.\n5. assumptions.md: append one line per decision above (scanner keeps the gate stdlib-only; raw newline ends a short string; one error per file; fixtures 37-39 in the same commit as the fix; bench-mesh check deliberately out of scope).\n\nVerify after editing: ./scripts/test.sh still prints '4 checks, 4 green' exit 0. Commit with 'docs: record the validate.sh Lua literal fix'."
    }
  ]
}
```
