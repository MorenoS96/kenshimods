# Plan — 0.14: the brief gate has to read the brief

## What and why (one paragraph)

`scripts/validate.sh`'s AGENTS.md-brief check is `if [ ! -s "$dir"AGENTS.md ]`. `-s` is true for a
**directory** named `AGENTS.md`, true for a file holding only whitespace, and it never notices a
brief that **cannot be read** (`chmod 000`) — all three print `OK` and exit 0. AGENTS.md rule 3 says
every mod directory carries "a brief describing the idea", so bytes-on-disk is not the requirement;
being readable text is. This is the last check in the gate that still has the silent-pass shape the
repo closed for the other three checks in 0.13 (`cannot read Lua file:`, `cannot read settings
file:`, `invalid JSON:`), so the fix reuses the same message pattern and the same fixture style.
The step is small, self-contained, fully testable headlessly, and it is the only remaining
agent-doable item in the changelog's own accounting.

## Evidence (reproduced on this machine, gate HEAD `d2d6351`)

Throwaway tree `/tmp/briefgap` with three mod dirs, each holding a `.mod`:
`dirbrief` has `AGENTS.md` as a **directory**, `ws` has 6 bytes of whitespace only, `perm` has real
text but `chmod 000`:

```
$ cd /tmp/briefgap && bash scripts/validate.sh
OK
exit=0
```

Patching the check in a copy of the script (`/tmp/v.sh`, repo untouched) and re-running:

```
FAIL dirbrief: mods/dirbrief/AGENTS.md cannot read brief: mods/dirbrief/AGENTS.md: Is a directory
FAIL perm: mods/perm/AGENTS.md cannot read brief: mods/perm/AGENTS.md: Permission denied
FAIL ws: missing a non-empty AGENTS.md brief (AGENTS.md rule 3)
exit=1
```

The patched script still prints `OK`, exit 0, against the real repo's mod directories.

Subtask 1 pinned the behaviour red first. Measured on this branch by copying it to `/tmp/redproof49b`
and checking out `scripts/validate.sh` at `ff92125` inside the copy, keeping the new fixtures:

```
FAIL 49a/49b: got 0/OK and 0/OK
FAIL 49c: expected exit 1 matching /^FAIL blankbrief: missing a non-empty AGENTS.md brief \(AGENTS.md rule 3\)$/, got exit 0: OK
-----
46 passed, 5 failed        # exit 1; 33, 34a and 34b are the usual test.sh collateral
```

After the patch, on this branch:

```
./scripts/test-validate.sh                          -> 51 passed, 0 failed   exit 0  (49 case numbers, 51 assertions)
KENSHIMOD_NO_SELFTEST=1 ./scripts/test-validate.sh  -> 46 passed, 0 failed   exit 0
./scripts/test.sh                                   -> 4 checks, 4 green     exit 0
bash scripts/validate.sh on the real repo           -> OK                    exit 0
```

## Design decisions

1. **Reuse the existing message for the blank case.** Cases 44 and 45b already pin "missing a
   non-empty AGENTS.md brief (AGENTS.md rule 3)". A whitespace-only brief uses that same wording, so
   the change is additive behaviour, not a redefinition of a pinned rule.
2. **A new message for the unreadable case**: `FAIL <mod>: <path> cannot read brief: <reason>`,
   mirroring 0.13's `cannot read Lua file:` / `cannot read settings file:`, with `cat: ` stripped
   from the captured stderr the same way `grep: ` was.
3. **One implementation, no new helpers.** `cat "$brief" 2>&1` + exit status, then
   `grep -q '[^[:space:]]'` on the content. This is the shape the settings loop already uses; no
   new dependency, no refactor of the other checks.
4. **Not `-type f` on the `find` calls.** Same reasoning as the 0.13 decision recorded in
   `assumptions.md`: a directory inside a mod tree is itself a structure problem worth reporting.
5. **Fixtures are written red first.** Repo pattern: add 49a/49b/49c, run against the unpatched
   gate, quote the red output, then patch and re-run to green. `fixture <case> <mod>` already writes
   an `AGENTS.md`, so the directory case must `rm` it before `mkdir`ing the directory of the same
   name — that ordering is part of the prompt because getting it wrong is how the naive fixture
   silently passes.

## Alternatives rejected

- **`find … -type f` on the `find` calls.** It would sweep the whole gate clean in one go, and it would
  also catch a directory named `x.mod` passing check 1 (`find "$dir" -name '*.mod'` matches a
  directory called `x.mod` today). Rejected here for the same reason 0.13 rejected it for the Lua and
  settings checks — a directory inside a mod tree is a structure problem the check that touches it
  should name — and because one behaviour change per job keeps the fixture set reviewable. The `*.mod`
  case is deferred to a later job that can pin it with its own fixtures.
- **Rejecting a brief that contains only `#` comment lines.** Rejected: Markdown has no comment
  grammar, so the only defensible rule is "some non-whitespace character", which is what
  `grep -q '[^[:space:]]'` checks. A `#` rule would import the settings-file grammar into a Markdown
  file and would make a legitimately commented-out brief layout FAIL for a reason rule 3 does not state.
- **Checking `[ -r ]` instead of reading the file.** Rejected: `-r` is true for a directory too, so it
  would not close the 49a case; the `cat` + exit-status shape is what cases 48a/48b already use.

## Subtasks

| # | Title | Files | Depends on |
|---|---|---|---|
| 1 | Make the brief check read the brief, pinned by fixtures 49a/49b/49c | `scripts/validate.sh`, `scripts/test-validate.sh` | — |
| 2 | Record 0.14 in the changelog, README, AGENTS.md, mod README, plan note, assumptions, result | `CHANGELOG-beastforge-weaponry.md`, `README.md`, `AGENTS.md`, `mods/beastforge-weaponry/README.md`, `docs/plans/brief-gate-reads-the-brief.md`, `assumptions.md`, `result.md` | 1 |

Subtask 2 must run after 1 because the docs quote counts measured from the run (case numbers,
assertions, PASS lines) and the exact FAIL wording; they cannot be written before the fix exists.
The two subtasks touch disjoint file sets.

## Open questions

None. Every ambiguity found was resolved from the repo's own contract and reproduced locally; the
resolutions are listed below.

## Resolved (auto)

- **Is a whitespace-only brief actually wrong?** Resolved: yes — rule 3 says "a brief describing the
  idea", and `-s` only proves bytes exist; reusing the existing message keeps 44/45b unchanged.
- **Which wording for an unreadable brief?** Resolved: `cannot read brief: <reason>`, because 0.13
  established `cannot read <thing> file: <reason>` for the other two checks and README/AGENTS.md
  already describe that wording.
- **Should a brief of only `#` comment lines fail?** Resolved: no — Markdown briefs have no comment
  grammar, so any non-whitespace character counts as a brief; adding a `#` rule would invent a rule
  the settings grammar does not transfer to.
- **Should the `find` calls get `-type f` (also catching a directory named `x.mod`)?** Resolved: out
  of scope — one behaviour change per job, and 0.13's assumptions entry already decided that a
  directory in a mod tree should be reported by the check that touches it. Recorded as a follow-up
  in the plan note.
- **Is `chmod 000` deterministic enough for a fixture in CI?** Resolved: keep it, but the load-bearing
  assertion is the directory shape (49a); the regex for 49b is written as `.*Permission denied`, and
  the prompt tells the implementer to drop 49b to a directory-shaped unreadable case if the runner
  executes as root and `cat` succeeds.
- **Where does the changelog version go?** Resolved: `## 0.14` at the top of
  `CHANGELOG-beastforge-weaponry.md` — it is the repo's only changelog and already carries
  repo-wide harness entries (0.6, 0.9, 0.10, 0.11, 0.12, 0.13).
- **Is there a ROADMAP/TODO that names a bigger next feature?** Resolved: no such file exists; every
  remaining changelog `Still TODO` bullet is "by a human" (the FCS `.mod` binary and real meshes),
  which AGENTS.md rule 2 puts out of an agent's reach. So the next step is the gate bug.

## Done when

All four are met on this branch, measured (not estimated):

- `./scripts/test.sh` prints `4 checks, 4 green` and exits 0.
- `./scripts/test-validate.sh` reports 51 passed, 0 failed (49 case numbers, 51 PASS lines) and
  `KENSHIMOD_NO_SELFTEST=1` gives 46 passed, 0 failed.
- Fixtures 49a, 49b, 49c each FAIL against the pre-fix gate and PASS after it, quoted in the plan
  note and the changelog entry.
- `result.md` names 0.14 as the chosen step and states that the `.mod` binary still requires FCS by
  hand (AGENTS.md rule 2).

## plan.json

```json
{
  "task": "brief-gate-reads-the-brief",
  "repo": "MorenoS96/kenshimods",
  "summary": "scripts/validate.sh's AGENTS.md brief check uses [ ! -s ], which passes for a directory named AGENTS.md, for a whitespace-only file, and never notices a brief it cannot read - all three print OK. AGENTS.md rule 3 requires a readable brief, so make the check read the file, report 'cannot read brief: <reason>' in the same shape as the 0.13 'cannot read Lua file' / 'cannot read settings file' messages, keep the existing 'missing a non-empty AGENTS.md brief' wording for a blank brief, pin it with fixtures 49a/49b/49c written red first, and record the fix as CHANGELOG 0.14. This is the logical next step because every other changelog TODO is human-only (the FCS .mod binary and real meshes) and 0.14 is the same bug class, one check away, in the same script.",
  "open_questions": [],
  "subtasks": [
    {
      "id": 1,
      "title": "Make the brief check read the brief; pin it with fixtures 49a/49b/49c",
      "prompt": "Work only in scripts/validate.sh and scripts/test-validate.sh. Do not touch scripts/test.sh, scripts/test-records.py, scripts/test-lua-settings.py, anything under mods/, .github/, or docs/.\n\nContext: validate.sh currently has, inside the `for dir in mods/*/` loop:\n\n  # AGENTS.md rule 3: every mod directory carries a brief describing the idea.\n  if [ ! -s \"$dir\"AGENTS.md ]; then\n    echo \"FAIL $name: missing a non-empty AGENTS.md brief (AGENTS.md rule 3)\"; fail=1\n  fi\n\n`[ -s ]` is true for a DIRECTORY named AGENTS.md and for a file containing only whitespace, and it never reports a brief that cannot be read (chmod 000). Verified on the current HEAD: a tree with mods/dirbrief/AGENTS.md as a directory, mods/ws/AGENTS.md containing only spaces/tabs, and mods/perm/AGENTS.md with real text and chmod 000 all print OK, exit 0.\n\nDo it test-first. FIRST add three fixtures at the end of scripts/test-validate.sh, after case 48 and before the `echo \"-----\"` summary, using the existing helpers (`fixture <case> <modname>` creates $TMP/<case>/mods/<modname>/ and writes an AGENTS.md brief, so the directory case must delete it before making the directory of the same name; `run_validate <case>` sets OUT and CODE; `check <case> <expected-exit> <regex>`; `check_two` runs a pair in one PASS line):\n\n- 49a `dirbrief`: a .mod plus AGENTS.md as a directory -> expect exit 1 and a line matching '^FAIL dirbrief: mods/dirbrief/AGENTS\\.md cannot read brief: .*Is a directory'\n- 49b `unreadablebrief`: a .mod plus a real text brief with chmod 000 -> expect exit 1 and a line matching '^FAIL unreadablebrief: .*AGENTS\\.md cannot read brief: .*Permission denied'\n- 49c `blankbrief`: a .mod plus AGENTS.md containing only '   \\n\\t\\n' -> expect exit 1 and a line matching '^FAIL blankbrief: missing a non-empty AGENTS.md brief \\(AGENTS.md rule 3\\)$'\n\nRun `bash scripts/test-validate.sh` against the UNPATCHED gate and record the red output in your commit message (the three new cases must FAIL). If CI-style root execution makes 49b's chmod case read successfully, replace 49b with a directory-shaped unreadable brief and say so - 49a is the load-bearing assertion.\n\nTHEN replace the four lines of the brief check in validate.sh with the same read-the-file shape the settings loop already uses:\n\n  # AGENTS.md rule 3: every mod directory carries a brief describing the idea.\n  # [ -s ] is true for a directory and for a whitespace-only file, and it never notices\n  # a brief that cannot be read - all three printed OK. Read the brief, like cases 46-48.\n  brief=\"${dir}AGENTS.md\"\n  if [ ! -e \"$brief\" ]; then\n    echo \"FAIL $name: missing a non-empty AGENTS.md brief (AGENTS.md rule 3)\"; fail=1\n  else\n    err=$(cat \"$brief\" 2>&1); status=$?\n    if [ \"$status\" -gt 0 ]; then\n      echo \"FAIL $name: $brief cannot read brief: ${err#cat: }\"; fail=1\n    elif ! printf '%s' \"$err\" | grep -q '[^[:space:]]'; then\n      echo \"FAIL $name: missing a non-empty AGENTS.md brief (AGENTS.md rule 3)\"; fail=1\n    fi\n  fi\n\nDo not add -type f to the find calls (a directory in a mod tree is itself a structure problem worth reporting, same decision as 0.13).\n\nVerify: `bash scripts/test-validate.sh` prints '51 passed, 0 failed' (49 case numbers, 51 assertions; it was 49 lines / 48 case numbers), `KENSHIMOD_NO_SELFTEST=1 bash scripts/test-validate.sh` prints 46 passed, and `./scripts/test.sh` prints '4 checks, 4 green' and exits 0. Also confirm the real repo still prints OK, exit 0. Commit on the task branch with the red-then-green output in the message."
    },
    {
      "id": 2,
      "after": 1,
      "title": "Record 0.14 in the changelog, README, AGENTS.md, mod README, plan note, assumptions and result",
      "prompt": "Work only in CHANGELOG-beastforge-weaponry.md, README.md, AGENTS.md, mods/beastforge-weaponry/README.md, docs/plans/brief-gate-reads-the-brief.md, assumptions.md and result.md. Do NOT touch anything under scripts/ - subtask 1 owns those files and its commit is already on the branch.\n\nWhat was done in subtask 1: validate.sh's AGENTS.md brief check no longer uses `[ ! -s ]`. It reads the brief with cat, reports 'FAIL <mod>: <path> cannot read brief: <reason>' when cat fails (a directory named AGENTS.md, or chmod 000), and reports the existing 'missing a non-empty AGENTS.md brief (AGENTS.md rule 3)' message when the brief is empty or whitespace-only. Fixtures 49a (directory-shaped brief), 49b (unreadable brief), 49c (whitespace-only brief) pin it; test-validate.sh now has 49 case numbers and 51 PASS assertions (46 when KENSHIMOD_NO_SELFTEST=1 skips cases 33-36), and ./scripts/test.sh still prints '4 checks, 4 green'.\n\nWrite:\n1. CHANGELOG-beastforge-weaponry.md: a new '## 0.14 — the brief gate now reads the brief (2027-01-01)' entry at the top, above ## 0.13, in the same shape as the 0.10-0.13 entries: the gap with the old code quoted, the reproduced red output, the fix quoted, the new fixtures, the measured before/after counts (48 case numbers/49 assertions -> 49/51), and keep every existing 'Still TODO, by a human' bullet (the .mod binary and real meshes).\n2. README.md: extend the validate.sh paragraph (it currently describes the 0.13 crash-is-FAIL behaviour) to say a brief that is a directory or cannot be read is reported as 'cannot read brief: <reason>' and that a whitespace-only brief is not a brief; update the 'All 48 case numbers — 49 assertions' sentence to the measured 49 case numbers / 51 assertions and mention cases 49a/49b/49c.\n3. AGENTS.md: update the validate.sh description paragraph (the 0.13 sentence) and the 'All 48 case numbers — 49 assertions' sentence in the Validate & test section to the measured counts, mentioning rule 3 now means a readable brief. Also note rule 3's wording is unchanged.\n4. mods/beastforge-weaponry/README.md: the brief paragraph that cites cases 44/45a/45b should also cite 49a/49b/49c.\n5. docs/plans/brief-gate-reads-the-brief.md: a new plan note following the shape of docs/plans/validate-sh-crash-silent-fix.md - What and why, Evidence (the red output you measured in subtask 1), Decisions, Alternatives rejected, Done when, Open questions. In Alternatives rejected, record two things considered and deliberately not done: (a) adding -type f to the find calls, which would also catch a directory named x.mod passing check 1 - deferred to a later job; (b) rejecting briefs that contain only # comment lines - Markdown has no comment grammar. Leave docs/plans/validate-check-crashes-fail.md alone.\n6. assumptions.md: append one line per decision made here (whitespace-only brief counts as missing; unreadable brief wording; no -type f; 49b may be swapped to a directory shape if the runner is root).\n7. result.md: rewrite it as this job's record - the chosen step (0.14, the brief gate), why it is the logical next step (every other changelog TODO is human-only per AGENTS.md rule 2: the FCS .mod binary and real meshes cannot be produced headlessly), what was changed, the test output that proves green, and the note that a human still has to build mods/beastforge-weaponry/beastforge-weaponry.mod in FCS.\n\nVerify before committing: `./scripts/test.sh` prints '4 checks, 4 green' and exits 0 (this runs the scripts from subtask 1, so if it is not green, report it in result.md rather than editing scripts/). Quote the actual counts you measured, never estimated ones."
    }
  ]
}
```
