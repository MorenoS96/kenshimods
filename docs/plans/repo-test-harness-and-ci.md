# Plan — put every repo check behind one command, run it in CI, and fix the gate's false FAIL on an empty repo

## What and why (one paragraph)

AGENTS.md rule 4 makes `./scripts/validate.sh` a hard pre-PR gate, but the repo has **four**
checks and no command that runs them together, and nothing anywhere runs them automatically
(`git ls-files` = 25 files, no `.github/`). Three of the four are cwd-dependent: from `/tmp`,
`validate.sh` exits 1 printing garbage, `test-records.py` dies with a `FileNotFoundError`, and
`test-lua-settings.py` dies the same way — only `test-validate.sh` works from anywhere because it
resolves its own `SCRIPT_DIR`. So the next logical step is the smallest thing that makes the
existing tests actually protect the repo: add `scripts/test.sh` (one command, validate first, then
the three suites), run it on every push and PR with a 10-line GitHub Actions workflow, and fix one
reproduced bug the harness exposes — `validate.sh` reports a spurious `FAIL *` for a mod named
`*` when there is no `mods/` directory at all (glob fails to expand → the literal `mods/*/` is
iterated). All roadmap items in README/docs/plans/CHANGELOG are either done or explicitly human-only
(build the `.mod` in FCS, real meshes), so per the job rules this is a code-quality step, and it
needs no Kenshi, FCS or Lua runtime.

Baseline on this branch (all green, exit 0):
`validate.sh` OK · `test-validate.sh` 19 passed · `test-records.py` OK: 8 weapons, 12 benches, 13
settings · `test-lua-settings.py` 19 passed (lupa 2.9 installed).

## Design decisions

1. **New command is `scripts/test.sh`, bash** — matches the repo's only tooling (bash + python3
   stdlib; `test-validate.sh` is the closest sibling). No new dependency, no build step.
2. **`test.sh` does the `cd "$(dirname "$0")/.."`**, not `validate.sh`. `test-validate.sh` runs
   `validate.sh` with cwd inside a fixture temp dir; making `validate.sh` cd to its own repo root
   would break all 19 fixtures. Verified by reading `run_validate()` in `test-validate.sh`.
3. **Order: `validate.sh` first**, then `test-validate.sh`, `test-records.py`,
   `test-lua-settings.py` — rule 4 says the structure gate must pass, so a structure failure is
   reported before the deeper checks.
4. **Missing `lupa` does not break CI.** `test-lua-settings.py` already prints `SKIP` and exits 0;
   the workflow installs lupa with `continue-on-error: true` so the 19 cases really run in CI.
5. **`test.sh` gets no fixture suite of its own.** It is a loop over scripts whose behaviour is
   already pinned by 19 + 19 + record cases. It is verified by running it (repo root and from
   `/tmp`) and by showing it exits 1 against a temp copy of the repo with a broken settings file.
6. **Docs stay per-mod**: the repo has only `CHANGELOG-beastforge-weaponry.md`, and previous jobs
   recorded validator changes there, so the harness change is recorded there plus a new plan note in
   `docs/plans/`. `docs/mod-workflow.md` lists no commands, so it is untouched.

## Subtasks

| # | Title | Files | Depends on |
|---|---|---|---|
| 1 | `scripts/test.sh` + GitHub Actions workflow | `scripts/test.sh`, `.github/workflows/tests.yml` | — |
| 2 | Fix `validate.sh`'s spurious `FAIL *` when `mods/` is absent; delete the duplicate fixture line | `scripts/validate.sh`, `scripts/test-validate.sh` | — |
| 3 | Docs: name the one command, record the plan | `README.md`, `AGENTS.md`, `mods/beastforge-weaponry/README.md`, `mods/beastforge-weaponry/AGENTS.md`, `CHANGELOG-beastforge-weaponry.md`, `assumptions.md`, `docs/plans/repo-test-harness.md` | 1 |

1 and 2 touch disjoint files and run in parallel. 3 must come after 1 (it names the command and the
CI behaviour as fact). 3 also writes the changelog entry covering 2, so 2 must not touch any `.md`.

## Reproduced evidence

```
$ cd /tmp && bash <repo>/scripts/validate.sh
find: ‘mods/*/’: No such file or directory
FAIL *: needs a .mod file, scripts/init/*.lua or records/*.json     -> exit 1
$ cd /tmp && python3 <repo>/scripts/test-records.py
FileNotFoundError: mods/beastforge-weaponry/records/weapons.json    -> exit 1
$ cd /tmp && python3 <repo>/scripts/test-lua-settings.py
FileNotFoundError: mods/beastforge-weaponry/scripts/init/beastforge-weaponry.lua -> exit 1
$ cd /tmp && bash <repo>/scripts/test-validate.sh   -> 19 passed, 0 failed   (only cwd-safe check)
```

`scripts/test-validate.sh:100-101` writes the same fixture file twice with identical content
(dead duplicate line, case 6).

## Resolved (auto)

- **Resolved (auto): is CI wanted when the repo has none?** Yes — AGENTS.md rule 4 makes the gate a
  PR requirement, and four checks can regress silently with no runner. A 10-line workflow adds no
  dependency. (No CI config exists anywhere in the 25 tracked files.)
- **Resolved (auto): should `validate.sh` become cwd-independent?** No — `test-validate.sh` runs it
  with cwd inside each fixture dir; `test.sh` does the cd instead.
- **Resolved (auto): does the Lua `--[==[ ]==]` false-FAIL deserve fixing in this job?** No — the
  code already labels it a `shortcut:` limit, nothing in the repo uses that syntax, and no KenshiLua
  script here triggers it. The empty-repo false-FAIL is smaller and reachable by CI on day one.
- **Resolved (auto): where does a repo-wide change get recorded?** `CHANGELOG-beastforge-weaponry.md`
  (the only changelog, per-mod) plus a new `docs/plans/repo-test-harness.md`.
- **Resolved (auto): should `test.sh` fail fast on the first failure?** No — run all four and report
  the summary, so a contributor sees every problem in one run. Exit code is 1 if any check failed.
- **Resolved (auto): `result.md`/`assumptions.md` at the repo root already exist** from previous jobs;
  subtask 3 appends to them rather than replacing them.
- **Resolved (auto): no `answers.md` was staged in the control directory**, so each question above is
  answered from the repo and the runs re-verified on this branch. Baseline confirmed: `validate.sh`
  OK (exit 0), `test-validate.sh` 19 passed, `test-records.py` "OK: 8 weapons, 12 benches, 13
  settings", `test-lua-settings.py` 19 passed; `git ls-files` = 25 files with no `.github/`; `scripts/`
  holds exactly the four checks, all mode 755; `docs/mod-workflow.md` names no commands; the `FAIL *`
  really comes from `for dir in mods/*/; do` at validate.sh line 5, and the duplicate printf is at
  test-validate.sh lines 100-101.
- **Resolved (auto): subtask 3 states subtask 2's fix as fact but only depends on 1.** Safe — 2 owns
  only `scripts/validate.sh` and `scripts/test-validate.sh`, 3 owns only `.md` files, so merge order
  changes nothing and no script is edited by two jobs.

## Open questions

None. Everything above is grounded in AGENTS.md, the repo files and the runs reproduced here. The
human-only work (build `beastforge-weaponry.mod` in FCS, replace placeholder meshes) is unchanged by
this job and stays in the mod README.

## plan.json

```json
{
  "task": "repo-test-harness-and-ci",
  "repo": "MorenoS96/kenshimods",
  "summary": "AGENTS.md rule 4 makes scripts/validate.sh a hard pre-PR gate, but the repo has four separate checks, no command that runs them together, and no CI at all; three of the four are cwd-dependent and break when run from anywhere but the repo root (reproduced from /tmp). The next logical step is the harness itself: add scripts/test.sh that runs validate.sh, test-validate.sh, test-records.py and test-lua-settings.py in one command from any cwd, run it on every push and PR with a small GitHub Actions workflow, fix validate.sh's spurious 'FAIL *' when mods/ does not exist (reproduced: it reports a mod named '*' and exits 1), and name the one command in README, AGENTS.md, the mod README/AGENTS, the changelog and a new docs/plans note. Every roadmap item in README, docs/plans and the changelog is done or explicitly human-only (the .mod binary and real meshes), so this is the code-quality step the job rules point to.",
  "open_questions": [],
  "subtasks": [
    {
      "id": 1,
      "title": "scripts/test.sh: one command that runs every repo check",
      "prompt": "Repo: MorenoS96/kenshimods (Kenshi mod repo; follow AGENTS.md). Touch ONLY these two files: scripts/test.sh (new) and .github/workflows/tests.yml (new). Do not touch scripts/validate.sh, scripts/test-validate.sh, scripts/test-records.py, scripts/test-lua-settings.py, any mods/** file, or any .md (other subtasks own those).\n\nProblem, reproduced on this machine: the repo has four checks and no command that runs them all. From /tmp, `bash <repo>/scripts/validate.sh` exits 1, `python3 <repo>/scripts/test-records.py` exits 1 with FileNotFoundError, and `python3 <repo>/scripts/test-lua-settings.py` exits 1 with FileNotFoundError; only test-validate.sh works from any cwd because it resolves SCRIPT_DIR.\n\nBuild scripts/test.sh in the same style as scripts/test-validate.sh (bash, set -u, short header comment explaining what it runs and why):\n- `cd \"$(dirname \"$0\")/..\"` first, so it works from any cwd. Do NOT make validate.sh cwd-independent — test-validate.sh runs it with cwd inside fixture temp dirs and all 19 fixtures depend on that.\n- Run, in this order: ./scripts/validate.sh (the AGENTS.md rule-4 gate must run first), ./scripts/test-validate.sh, ./scripts/test-records.py, ./scripts/test-lua-settings.py.\n- For each, print a `== <script>` header, then the script's own output, then a `GREEN <script>` / `RED <script> (exit N)` line. Keep running the remaining checks after a failure so a contributor sees every problem in one run.\n- Finish with a summary line like `4 checks, 4 green` and, on failure, `FAILED: <script names>`; exit 1 if any check exited non-zero, else 0.\n- chmod +x scripts/test.sh (the other scripts in scripts/ are 755).\n\nThen build .github/workflows/tests.yml: `on: [push, pull_request]`, `runs-on: ubuntu-latest`, actions/checkout@v4, a best-effort `pip install lupa` step marked `continue-on-error: true` (test-lua-settings.py prints SKIP and exits 0 when lupa is absent, so CI must not fail on it), then a single step running ./scripts/test.sh. No build step, no dependencies beyond python3 stdlib and lupa.\n\nVerify and paste the exact commands and output into result.md on your branch (AGENTS.md rule 2: state that the .mod binary still requires a human in FCS):\n- ./scripts/test.sh -> 4 checks, 4 green, exit 0\n- cd /tmp && <repo>/scripts/test.sh -> same result, exit 0 (proves the cd handling)\n- prove it reports failure: copy the repo to a temp dir, add mods/broken/mod with a settings.txt containing 'DAMAGE_SCALE=1.5 # inline comment' and an empty .mod, run ./scripts/test.sh there -> must print RED validate.sh and exit 1\n- ./scripts/validate.sh, ./scripts/test-validate.sh, ./scripts/test-records.py, ./scripts/test-lua-settings.py individually still pass unchanged."
    },
    {
      "id": 2,
      "title": "validate.sh: stop reporting a spurious FAIL when mods/ is absent",
      "prompt": "Repo: MorenoS96/kenshimods. Touch ONLY scripts/validate.sh and scripts/test-validate.sh. Do not touch any .md file, scripts/test.sh, scripts/test-records.py or scripts/test-lua-settings.py (other subtasks own those).\n\nBug, reproduced on this machine: running validate.sh from a directory that has no mods/ subdirectories (e.g. `cd /tmp && bash <repo>/scripts/validate.sh`) prints:\n  find: ‘mods/*/’: No such file or directory\n  FAIL *: needs a .mod file, scripts/init/*.lua or records/*.json\nand exits 1. `for dir in mods/*/; do` does not expand when there is no match, so bash iterates the literal string `mods/*/`, basename gives `*`, and the mod-existence check fails for a mod that does not exist. A repo with no mods (or a CI checkout where mods/ is empty) must report OK and exit 0: an empty mods/ directory is not a structure violation.\n\nWrite the test first (red), then fix (green), using the existing fixture style in scripts/test-validate.sh (cases 1-19 exist; `fixture()` builds $TMP/<case>/mods/<modname>/ and `run_validate` runs validate.sh with cwd in $TMP/<case>):\n1. Add a fixture case for a repo that has NO mods/ directory at all: expect exit 0 and output matching `OK`. Also add a case for a repo with an EMPTY mods/ directory (mkdir mods but no mod inside): expect exit 0 and `OK`. Run ./scripts/test-validate.sh first and show these two new cases FAIL before the fix.\n2. In scripts/validate.sh, fix the loop so it does not iterate when there is no match — the smallest fix consistent with the file (bash 4+ `shopt -s nullglob`, or an explicit `[ -d mods ] || { echo OK; exit 0; }` guard). Keep the rest of the file byte-identical: the settings grammar, the Lua block checker and the records schema check are load-bearing and pinned by the other fixtures. Do not change the error message wording used by any existing fixture.\n3. While in test-validate.sh, delete the duplicated line: case 6 writes $TMP/6/mods/spacesettings/settings.txt twice with identical content (two identical printf lines). One deletion only; the fixture output must stay the same.\n\nVerify and report the exact output in your commit and in result.md:\n- ./scripts/test-validate.sh -> all cases PASS (21 cases after the two new ones), exit 0\n- ./scripts/validate.sh -> OK, exit 0\n- cd /tmp && bash <repo>/scripts/validate.sh -> OK, exit 0\n- ./scripts/test-records.py -> OK, exit 0 (unchanged)\n- ./scripts/test-lua-settings.py -> 19 passed, exit 0 (unchanged)"
    },
    {
      "id": 3,
      "after": 1,
      "title": "Docs: name ./scripts/test.sh as the single gate, and record the plan",
      "prompt": "Repo: MorenoS96/kenshimods. Touch ONLY README.md, AGENTS.md, mods/beastforge-weaponry/README.md, mods/beastforge-weaponry/AGENTS.md, CHANGELOG-beastforge-weaponry.md, assumptions.md and the new file docs/plans/repo-test-harness.md. Do not touch scripts/** or mods/beastforge-weaponry/scripts/**, records/*.json or the settings file.\n\nFacts about what the other subtasks landed (state them, do not re-implement them):\n- `./scripts/test.sh` is now the one command that runs all four checks in order: validate.sh (structure gate), test-validate.sh (validator fixtures), test-records.py (record specs), test-lua-settings.py (the settings reader in lupa). It works from any cwd, prints per-check PASS/FAIL plus a `4 checks, 4 green` summary, and exits 1 if any check fails.\n- `.github/workflows/tests.yml` runs ./scripts/test.sh on every push and pull request; it installs lupa best-effort and still passes when lupa is missing (the Lua test prints SKIP and exits 0).\n- `scripts/validate.sh` no longer reports a spurious `FAIL *` when there is no mods/ directory; an empty or absent mods/ now reports OK, and scripts/test-validate.sh gained two fixtures pinning that (21 cases total).\n\nWrite, in each file's existing voice and structure:\n1. README.md 'Validate & test' block: put `./scripts/test.sh   # runs every check below in one command` at the top of the code block, keep the four individual commands listed beneath it, and add one sentence that CI runs ./scripts/test.sh on every push and PR.\n2. AGENTS.md: in the layout table, add `scripts/test.sh        # run all checks; MUST pass before any PR`; in the 'Validate & test' section make ./scripts/test.sh the first command; and in rule 4 change 'files exist, `./scripts/validate.sh` passes' to 'files exist, `./scripts/test.sh` passes'. Keep the existing explanation paragraphs accurate.\n3. mods/beastforge-weaponry/README.md 'Checks' block: add ./scripts/test.sh as the first line, keeping the existing per-script comments.\n4. mods/beastforge-weaponry/AGENTS.md: the line 'Run `./scripts/validate.sh` before the PR; it must pass.' becomes 'Run `./scripts/test.sh` before the PR; it must pass.'\n5. CHANGELOG-beastforge-weaponry.md: add a `## 0.6 — one test command, wired into CI (2026-12-28)` entry at the top, above 0.5, describing test.sh, the GitHub Actions workflow and the validate.sh empty-mods fix, and keep the existing 'Still TODO, by a human' note about the .mod binary and real meshes.\n6. assumptions.md: append one line per decision (test.sh does the cd rather than validate.sh, because test-validate.sh depends on validate.sh being cwd-relative; CI does not fail when lupa is missing; test.sh has no fixture suite of its own because every check it runs is already pinned).\n7. docs/plans/repo-test-harness.md: a plan note in the same shape as docs/plans/settings-grammar-consistency.md — what and why, the reproduced evidence (the /tmp runs: validate.sh FAIL * exit 1, test-records.py FileNotFoundError, test-lua-settings.py FileNotFoundError, while test-validate.sh passes), the decisions listed above, an 'Open questions: None' section, and the unchanged human follow-ups (build beastforge-weaponry.mod in FCS, replace placeholder meshes).\n\nVerify and report in your commit: ./scripts/validate.sh -> OK, ./scripts/test-validate.sh -> all PASS, ./scripts/test-records.py -> OK, ./scripts/test-lua-settings.py -> 19 passed. If ./scripts/test.sh already exists on your branch, run it too and report its output; if it does not exist yet, do not create it."
    }
  ]
}
```
