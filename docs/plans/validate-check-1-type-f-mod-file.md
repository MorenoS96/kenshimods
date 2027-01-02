# Plan — 0.15: `validate.sh` check 1 must count only a *file* as mod evidence

## What and why (one paragraph)

`scripts/validate.sh`'s first check decides whether a `mods/<name>/` directory has any evidence at
all — a `.mod`, a `scripts/init/*.lua` or a `records/*.json`. Because it uses
`find "$dir" -name '*.mod' -o ...` with no `-type`, a **directory** named `x.mod` satisfies it, so a
mod that contains nothing but a folder called `x.mod` passes the repo's AGENTS.md rule-4 gate. This
is the one deferred bug the previous job named itself: `docs/plans/brief-gate-reads-the-brief.md`
("Alternatives rejected") says the `-type f` change "is deferred to a later job that can pin it with
its own fixtures", and `assumptions.md` repeats it. Fixing it is the smallest item that moves the
project forward and is fully headless: the gate is bash + coreutils, the fixtures are already the
repo's test medium, and every other remaining changelog `Still TODO` bullet is human-only (the FCS
`.mod` binary and real meshes — AGENTS.md rule 2).

## Evidence (measured on this branch, HEAD `0c783d1`)

Baseline:
- `./scripts/test.sh` → `4 checks, 4 green`, exit 0
- `./scripts/test-validate.sh` → `51 passed, 0 failed` (49 case numbers; `check_two` prints one PASS
  line per pair)
- `KENSHIMOD_NO_SELFTEST=1 ./scripts/test-validate.sh` → `46 passed, 0 failed`
- `./scripts/test-records.py` → `OK: 8 weapons, 12 benches, 13 settings`
- `./scripts/test-lua-settings.py` → `19 passed, 0 failed` (lupa installed)

Re-measured while folding the answers in (no human `answers.md` exists, so each open question was
resolved from the repo itself): all four baseline numbers above reproduce on this clone, and the red
gap is real — a throwaway tree with `mods/dirmodonly/AGENTS.md` plus a **directory** named `x.mod`,
and `mods/dirdecoy/AGENTS.md` plus `scripts/init/x.lua` plus a decoy directory named `x.mod`, both
print `OK`, exit 0. Fixture 6 (`printf '' > "$TMP/6/mods/spacesettings/spacesettings.mod"`) is
confirmed to pin an empty `.mod` file as valid evidence.

Red, against the **unpatched** gate, in a throwaway tree with `mods/dirmodonly/AGENTS.md` + a
directory named `x.mod`, and `mods/dirdecoy/AGENTS.md` + `scripts/init/x.lua` (balanced) + a
directory named `x.mod`:

```
$ bash scripts/validate.sh
OK
exit=0
```

Green, with the one-line patch applied to a copy of `scripts/` and fixtures 50a/50b added:

```
PASS 50a + 50b
-----
52 passed, 0 failed      # exit 0
KENSHIMOD_NO_SELFTEST=1 → 47 passed, 0 failed
./scripts/test.sh       → 4 checks, 4 green
bash validate.sh on the real repo → OK, exit 0
```

## Design decisions

1. **One behaviour change.** Only check 1's evidence rule changes. The repo's convention
   (`assumptions.md`, 0.13 and 0.14 entries) is one gate behaviour per job; the Lua-syntax upgrade,
   duplicate `string_id` detection and mesh vendoring stay for later jobs.
2. **Group the `-o` terms.** `find "$dir" -type f \( -name '*.mod' -o -path '*/scripts/init/*.lua' -o
   -path '*/records/*.json' \)`. Without the parentheses, `-type f` binds only to the first term.
   The FAIL message stays word-for-word as pinned by fixture 1 (`needs a .mod file, scripts/init/*.lua
   or records/*.json`), so no existing assertion moves.
3. **Do not name the impostor directory.** The existing message already says "a .mod **file**", and
   0.14 rejected extra wording for the same reason (reuse the pinned message; 1-token diff instead of
   ~6 lines).
4. **Red first.** Fixtures 50a/50b go into `scripts/test-validate.sh` before the patch, run against
   the unpatched gate, and the red output goes in the commit message and the changelog — the pattern
   of 0.10–0.14.
5. **Docs after code.** README, AGENTS.md, the mod README and the changelog all carry the measured
   case/assertion counts, so the docs round must run after the code round and quote the numbers it
   measured.

## Subtasks

| # | Title | Files | After |
|---|---|---|---|
| 1 | Pin it red, then patch check 1 with `-type f` | `scripts/validate.sh`, `scripts/test-validate.sh` (incl. its header docstring) | — |
| 2 | Record 0.15: changelog, README, AGENTS.md, mod README, plan note, assumptions, result | `CHANGELOG-beastforge-weaponry.md`, `README.md`, `AGENTS.md`, `mods/beastforge-weaponry/README.md`, `docs/plans/mod-evidence-must-be-a-file.md`, `assumptions.md`, `result.md` | 1 |

Subtask 1 must not touch `docs/`, `mods/`, `.github/`, `README.md`, `AGENTS.md`,
`CHANGELOG-beastforge-weaponry.md`, `assumptions.md` or `result.md`. Subtask 2 must not touch
anything under `scripts/`.

## Resolved (auto)

- **Resolved (auto): should `-type f` also apply to the Lua/records/settings loops?** — No, only
  check 1. Cases 46a, 47, 48a, 49a deliberately keep directory-shaped fixtures so their own loops
  report `cannot read Lua file` / `invalid JSON` / `cannot read settings file` / `cannot read brief`;
  measured, all 51 pre-existing assertions stay green after the patch.
- **Resolved (auto): is a zero-byte `.mod` also a hole?** — Leave it. Fixture 6 already pins an empty
  `spacesettings.mod` as valid evidence, and AGENTS.md rule 4 only says a mod "has … a `.mod`".
  Re-pinning it would be a second behaviour change.
- **Resolved (auto): is `-type f` enough, or must the file also be readable?** — `-type f` is enough:
  the gate never reads `.mod` content (it is a binary produced by FCS, AGENTS.md rule 2), and
  unreadable `.lua`/`.json`/settings files are already caught by their own checks (0.13).
- **Resolved (auto): does an empty `scripts/init/x.lua` as the only evidence still pass?** — Yes, it
  still passes (check 1's `-path` match, and the Lua loop skips it with `-size +0`). Out of scope for
  this job; record it as the next follow-up in the new plan note so it is not lost.
- **Resolved (auto): is there a ROADMAP/TODO naming a bigger next feature?** — No such file exists.
  `docs/plans/` (14 job records, counted on HEAD `0c783d1`) is the roadmap substitute, and it names this `-type f` gap explicitly.
- **Resolved (auto): should the stale-doc cleanups found while reading
  (`docs/kenshilua-scripting.md` § "API surface" listing `BindingsReference.md` and friends that are
  not in `docs/`; the 0.3 changelog's `mods/beastforge-weaponry_settings.txt` path;
  `docs/plans/validate-records-fixtures.md`'s "`test.sh` itself still has no test" line) be part of
  this job?** — No. They are documentation-only, untested, and would widen the diff. The new plan note
  lists them as follow-ups. `docs/plans/*` are historical job records, so the stale line there is left
  as written for its own job rather than rewritten.
- **Resolved (auto): how to count the new cases?** — `check_two` prints one PASS line for a pair, so
  50a/50b is one case number and one assertion pair; the suite goes from 49 case numbers / 51 PASS
  lines to 50 / 52 (46 → 47 under `KENSHIMOD_NO_SELFTEST=1`). Verified by running the patched suite.

## Open questions

None. Everything needed to implement is pinned by the repo's own docs and reproduced above.

## plan.json

```json
{
  "task": "validate-check-1-type-f-mod-file",
  "repo": "MorenoS96/kenshimods",
  "summary": "scripts/validate.sh's first check accepts a directory named x.mod as mod evidence, because `find \"$dir\" -name '*.mod' -o ...` has no -type filter. This is the gap docs/plans/brief-gate-reads-the-brief.md explicitly deferred to a later job. Reproduced on HEAD 0c783d1: a mods/dirmodonly/ containing only a directory named x.mod prints OK, exit 0. The fix is one token - require the evidence to be a regular file with -type f and parenthesised -o terms - pinned by new fixtures 50a/50b written red-first, then recorded in the changelog, README, AGENTS.md, the mod README, a new plan note, assumptions.md and result.md with the measured counts (49 case numbers / 51 PASS lines -> 50 / 52; 46 -> 47 under KENSHIMOD_NO_SELFTEST=1).",
  "open_questions": [],
  "subtasks": [
    {
      "id": 1,
      "title": "Fixtures 50a/50b, then -type f in validate.sh check 1",
      "prompt": "Work ONLY in scripts/validate.sh and scripts/test-validate.sh. Do not touch scripts/test.sh, scripts/test-records.py, scripts/test-lua-settings.py, anything under mods/, docs/, .github/, README.md, AGENTS.md, CHANGELOG-beastforge-weaponry.md, assumptions.md or result.md.\n\nThe gap: inside `for dir in mods/*/` in scripts/validate.sh, check 1 currently reads:\n\n  if ! find \"$dir\" -name '*.mod' -o -path '*/scripts/init/*.lua' -o -path '*/records/*.json' | grep -q .; then\n    echo \"FAIL $name: needs a .mod file, scripts/init/*.lua or records/*.json\"; fail=1\n  fi\n\n`find -name '*.mod'` matches a DIRECTORY named x.mod, so a mod directory whose only 'evidence' is a folder called x.mod passes the gate. Verified on this branch: a tree with mods/dirmodonly/AGENTS.md plus a directory mods/dirmodonly/x.mod, and mods/dirdecoy/AGENTS.md plus scripts/init/x.lua (balanced, `function f()\\nend\\n`) plus a directory mods/dirdecoy/x.mod, both print OK with exit 0.\n\nDo it test-first.\n\n1. FIRST append two fixtures to scripts/test-validate.sh after case 49c and before the `echo \"-----\"` summary, using the existing helpers. `fixture <case> <modname>` creates $TMP/<case>/mods/<modname>/ AND writes an AGENTS.md brief; `run_validate <case>` sets OUT and CODE; `check_two <caseA> <exitA> <regexA> <caseB> <exitB> <regexB>` prints one PASS line for the pair:\n\n   - 50a `dirmodonly`: brief plus a DIRECTORY named x.mod and nothing else -> expect exit 1 and exactly '^FAIL dirmodonly: needs a \\.mod file, scripts/init/\\*\\.lua or records/\\*\\.json$' (the message is unchanged; only the exit code and the FAIL appear).\n   - 50b `dirdecoy`: brief plus a real, balanced scripts/init/x.lua AND a decoy DIRECTORY named x.mod -> expect exit 0 and '^OK$' (false-positive guard: a genuine .lua still counts).\n\n   Run `bash scripts/test-validate.sh` against the UNPATCHED gate and record the red output (both new cases must FAIL) in your commit message.\n\n2. THEN change that one line in validate.sh to require a regular file:\n\n  # The evidence must be a FILE: find -name '*.mod' matches a directory named x.mod.\n  if ! find \"$dir\" -type f \\( -name '*.mod' -o -path '*/scripts/init/*.lua' -o -path '*/records/*.json' \\) | grep -q .; then\n\nKeep the FAIL message word-for-word identical to the one pinned by fixture 1. Do NOT add -type f to any other find call in the file: the settings, Lua and records loops deliberately still match directory-shaped fixtures (cases 46a, 47, 48a) so their own checks report 'cannot read settings file', 'cannot read Lua file' and 'invalid JSON'. Do not make an empty .mod invalid - fixture 6 pins an empty spacesettings.mod as valid evidence.\n\n3. Update the header docstring of scripts/test-validate.sh (the block that lists every pinned behaviour) to add one clause: a directory named x.mod does not count as mod evidence (case 50a) while a real scripts/init/*.lua still does next to it (50b).\n\nVerify, quoting real output in the commit message: `bash scripts/test-validate.sh` prints '52 passed, 0 failed' exit 0 (was 51 passed / 49 case numbers; now 52 PASS lines / 50 case numbers); `KENSHIMOD_NO_SELFTEST=1 bash scripts/test-validate.sh` prints 47 passed; `./scripts/test.sh` prints '4 checks, 4 green' exit 0; `bash scripts/validate.sh` run from the repo root still prints OK, exit 0. Commit on the task branch."
    },
    {
      "id": 2,
      "after": 1,
      "title": "Record 0.15 in the changelog, README, AGENTS.md, mod README, plan note, assumptions, result",
      "prompt": "Work ONLY in CHANGELOG-beastforge-weaponry.md, README.md, AGENTS.md, mods/beastforge-weaponry/README.md, a NEW file docs/plans/mod-evidence-must-be-a-file.md, assumptions.md and result.md. Do NOT touch anything under scripts/ - subtask 1 owns those files and its commit is already on the branch.\n\nWhat subtask 1 changed, in scripts/validate.sh check 1: `find \"$dir\" -name '*.mod' -o -path '*/scripts/init/*.lua' -o -path '*/records/*.json'` became `find \"$dir\" -type f \\( -name '*.mod' -o -path '*/scripts/init/*.lua' -o -path '*/records/*.json' \\)`, so a DIRECTORY named x.mod no longer counts as mod evidence. Fixtures 50a (a mod dir whose only evidence is a directory named x.mod -> FAIL with the unchanged message) and 50b (a real scripts/init/x.lua plus a decoy directory named x.mod -> still OK) pin it. The suite went from 49 case numbers / 51 PASS lines to 50 / 52, and from 46 to 47 under KENSHIMOD_NO_SELFTEST=1. ./scripts/test.sh still prints '4 checks, 4 green'.\n\nBefore writing anything, run `./scripts/test.sh`, `./scripts/test-validate.sh`, `KENSHIMOD_NO_SELFTEST=1 ./scripts/test-validate.sh`, `./scripts/test-records.py` and `./scripts/test-lua-settings.py` in this clone and quote the real numbers you measured; if they differ from the numbers above, use what you measured and say so.\n\n1. CHANGELOG-beastforge-weaponry.md: add a new '## 0.15 — a directory named x.mod is no longer mod evidence (2027-01-02)' entry at the top, above ## 0.14, in the same shape as the 0.10-0.14 entries: the gap with the old code quoted, the reproduced red output, the one-line fix quoted, the new fixtures, the measured before/after counts, and keep every existing 'Still TODO, by a human' bullet (the beastforge-weaponry.mod binary and real Beastforge meshes, per AGENTS.md rule 2). Note again that repo-wide harness changes are recorded in this file because it is the repo's only changelog.\n2. README.md: in the validate.sh paragraph, add that the evidence rule requires a regular FILE - a directory named x.mod is reported as missing evidence (0.15). Update 'All 49 case numbers — 51 assertions' to the measured counts and mention cases 50a/50b.\n3. AGENTS.md: update the Validate & test paragraph the same way (counts, and one sentence that a directory named *.mod is not a .mod for rule 4's evidence check), and in the layout section keep the `mods/<modname>/<modname>.mod` line intact - the rule is now 'a .mod FILE'. Do not change the numbering or wording of the numbered Rules section beyond that.\n4. mods/beastforge-weaponry/README.md: where it cites the validator cases (44/45a/45b/49a/49b/49c), add 50a/50b for the mod-evidence rule.\n5. docs/plans/mod-evidence-must-be-a-file.md: the job record, following the shape of docs/plans/brief-gate-reads-the-brief.md and docs/plans/validate-sh-crash-silent-fix.md - What and why, Evidence (the red output measured against the unpatched gate and the green output after), Decisions, Alternatives rejected, Done when, Open questions. In Alternatives rejected record: (a) naming the impostor directory in the FAIL message - rejected, the message already says '.mod file' and 0.14 set the precedent of reusing pinned wording; (b) requiring the .mod to be non-empty - rejected, fixture 6 pins an empty spacesettings.mod as valid evidence; (c) the full lupa/luac Lua syntax upgrade named by validate.sh's own shortcut: comment - a separate job. In Open questions / follow-ups list, for the next job: an empty scripts/init/x.lua as the only evidence still passes check 1 while the Lua loop skips it with -size +0; and the stale docs found while reading this job - docs/kenshilua-scripting.md's 'API surface (docs in the repo's docs/)' table names BindingsReference.md and friends that do not exist in docs/, CHANGELOG 0.3 cites mods/beastforge-weaponry_settings.txt while the file is at mods/beastforge-weaponry/beastforge-weaponry_settings.txt, and docs/plans/validate-records-fixtures.md still says test.sh itself has no test (closed by 0.9, cases 33-36).\n6. assumptions.md: append one line per decision made in this job (only check 1 gets -type f; the FAIL message is reused unchanged; an empty .mod stays valid evidence; unreadable files are still caught by their own checks; docs cleanups are deferred).\n7. result.md: rewrite it as this job's record. Name the chosen step (0.15, the -type f gap) and why it is the logical next one: docs/plans/brief-gate-reads-the-brief.md explicitly deferred it, assumptions.md repeats it, no ROADMAP.md or TODO file exists in the repo, and every other changelog 'Still TODO' bullet is human-only per AGENTS.md rule 2. Paste the test output that proves green, and state that no Kenshi, FCS or Lua runtime was used - a human still has to build mods/beastforge-weaponry/beastforge-weaponry.mod in the FCS.\n\nVerify before committing: `./scripts/test.sh` prints '4 checks, 4 green' and exits 0. Docs are not checked by validate.sh, but run it anyway to prove nothing broke."
    }
  ]
}
```
