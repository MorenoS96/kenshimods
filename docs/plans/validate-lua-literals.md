# Plan — make `scripts/validate.sh` catch unfinished Lua literals

Record of what landed for `validate-lua-literals` (the planning record it came
from, with the subtask breakdown and `plan.json`, is this same file as of commit
`904b4dd`).

## What and why (one paragraph)

`scripts/validate.sh` is the repo's pre-PR gate (AGENTS.md rule 4, run by
`scripts/test.sh` and by `.github/workflows/tests.yml` on every push and pull request).
Its Lua check stripped comments and string literals with one regex before counting
`function|if|for|while|do|end`, and a regex cannot tell a closed literal from an
unclosed one: `local s = "an end here` was reported as `block keywords unbalanced`, while
`--[[ never closed` and `local s = [=[ open` were accepted silently even though the game's
Lua rejects them. That gap is the one the repo itself named and deferred — the
`shortcut:` comment above the Lua loop said "an unterminated quote still swallows the rest
of the file … the upgrade path is a real Lua lexer", and
`docs/plans/validate-lua-long-comments.md` said the same. The fix is a single left-to-right
character scanner inside the existing `python3` heredoc plus four fixture cases; the block
count itself, `test.sh`, `test-records.py`, `test-lua-settings.py` and everything under
`mods/` are untouched, so no Kenshi, FCS or game Lua runtime is involved.

## Evidence (run, not read)

Before the fix, a throwaway tree holding `mods/m/scripts/init/x.lua`, run with cwd inside
that tree (`bash <repo>/scripts/validate.sh`), against the validator as of commit `904b4dd`:

```
$ printf 'local s = "an end here\n' > x.lua
FAIL m: mods/m/scripts/init/x.lua block keywords unbalanced (opens=0 ends=1)   -> exit 1

$ printf -- '--[[ never closed, and an end here\n' > x.lua
OK                                                              -> exit 0

$ printf 'local s = [=[ open\nprint(1)\n' > x.lua
OK                                                              -> exit 0

$ printf 'local s = [[ an end here\nprint(1)\n' > x.lua
FAIL m: mods/m/scripts/init/x.lua block keywords unbalanced (opens=0 ends=1)   -> exit 1
```

`lupa` 2.9 (Lua 5.1) on those four snippets, plus the raw-newline case checked by the scanner,
confirms they are syntax errors, not merely ugly code:

```
local s = "an end here\n                      -> unfinished string near '"an end here'
--[[ never closed, and an end here\n          -> unfinished long comment near '<eof>'
local s = [=[ open\nprint(1)\n                -> unfinished long string near '<eof>'
local s = [[ an end here\nprint(1)\n          -> unfinished long string near '<eof>'
local s = "a\nb"\nprint(s)\n                  -> unfinished string near '"a'
```

Note the first line: Lua 5.1 refuses a raw newline inside a short string, so
`local s = "a\nb"` is not valid Lua either. After the fix the same four files on this
branch report the literal, not the keyword count:

```
$ bash scripts/validate.sh
FAIL m: mods/m/scripts/init/x.lua unfinished string literal at line 1     -> exit 1
FAIL m: mods/m/scripts/init/x.lua unfinished long comment at line 1       -> exit 1
FAIL m: mods/m/scripts/init/x.lua unfinished long string at line 1        -> exit 1
FAIL m: mods/m/scripts/init/x.lua unfinished long string at line 1        -> exit 1
```

and the closed forms stay green — `--[[ … ]]`, `[=[ … ]=]` and `[[ … ]]` containing an `end`
are stripped, and a genuinely missing `end` next to them still FAILs (cases 22, 23, 24a/24b,
40a). The whole gate, run on this branch:

```
./scripts/validate.sh          -> OK                                       exit 0
./scripts/test-validate.sh     -> 42 passed, 0 failed                      exit 0
./scripts/test-records.py      -> OK: 8 weapons, 12 benches, 13 settings   exit 0
./scripts/test-lua-settings.py -> 19 passed, 0 failed (lupa 2.9)           exit 0
./scripts/test.sh              -> 4 checks, 4 green                        exit 0
```

`test-validate.sh` prints `PASS 1` … `PASS 41a + 41b`: 41 case numbers, 42 assertions — case 34 is
two separate `check` calls and prints two lines (`PASS 34a`, `PASS 34b`), while the 38a/38b, 40a/40b
and 41a/41b pairs each print one `check_two` line, up from 36/37. With the recursion guard
`KENSHIMOD_NO_SELFTEST=1` — the same guard case 33 uses for nested `test.sh` runs — the suite
prints `37 passed, 0 failed`. `mods/beastforge-weaponry/scripts/init/beastforge-weaponry.lua`
(143 lines) stays `OK` under the scanner, so the gate does not reject the only real mod.

## Decisions

- **A character scanner in the existing heredoc, not `lupa` in the gate.** `validate.sh` is
  dependency-free by design (bash, coreutils, python3 stdlib). Compiling every `.lua` file
  with `lupa` would need a second code path, because CI installs `lupa` best-effort
  (`continue-on-error: true`) and `test-lua-settings.py` prints `SKIP` when it is absent. Full
  syntax checking already lives where the dependency is optional.
- **One error per file.** The scanner returns at the first unfinished literal and the heredoc
  exits before the block count, so a broken quote does not also print `block keywords
  unbalanced`. Verbs pinned by the fixtures: `unfinished string literal at line N`,
  `unfinished long comment at line N`, `unfinished long string at line N`, emitted through the
  existing `FAIL <mod>: <file> <error>` format.
- **A raw newline ends a short string.** Lua 5.1 / KenshiLua rejects literal newlines inside
  `"..."` (lupa: `unfinished string near '"a'`), so the scanner stops at the newline; cases
  41a/41b pin both sides of this rule (raw newline FAILs, `\` + newline escape passes). This
  corrects the older note in `docs/plans/validate-lua-long-comments.md` ("Lua allows literal
  newlines inside `"..."`") — that belief is why the old greedy regex silently swallowed an
  unterminated quote instead of failing.
- **Level 0 long strings are handled like level 1.** The regex era matched `[[ … ]]` but not an
  unclosed one, which is why `local s = [[ an end here` was misread as a stray `end`. Case
  40a/40b pins both sides, so the scanner cannot regress to the keyword-imbalance verdict.
- **Fixtures and fix in one commit.** AGENTS.md rule 4 makes `./scripts/test.sh` the gate; red
  fixtures without the scanner would leave main failing. The pre-fix output above is the record
  of the red state, per the precedent in
  `docs/plans/beastforge-weaponry-lua-settings-companion.md`.
- **The new `shortcut:` comment names what is still unchecked**: the scanner proves literals are
  closed and that block keywords and `repeat`/`until` balance, nothing more — no keyword, table
  or `goto` validation. The upgrade path it names is compiling every file with `lupa` in
  `scripts/test-lua-settings.py` or running `luac -p`.

## Open questions

None. The scanner, the four fixture cases and the counts in AGENTS.md/README/CHANGELOG 0.10 are
all on this branch and green.

## Human-only follow-ups, unchanged by this job

- Build `beastforge-weaponry.mod` in the FCS (AGENTS.md rule 2 — the FCS is a Windows GUI app
  under Proton and cannot be driven headlessly).
- Replace the vanilla placeholder meshes in `records/weapons.json` and `records/benches.json`
  with real Beastforge art.

## Follow-up for a later job — done in 0.11

`scripts/test-records.py` used to skip the six Beastforge bench-mesh paths in
`records/benches.json` (`./mods/BBGoatsBeastforge/Buildings/Meshes/*.mesh`) because they only
resolve inside the Steam Workshop download folder
(`…/steamapps/workshop/content/233860/3282759164/Buildings/Meshes/`), not under the game's
`mods/` directory. Resolving them against that folder was kept out of this PR so one PR stayed one
change. It landed as CHANGELOG **0.11**, recorded in
[docs/plans/beastforge-bench-mesh-resolution.md](beastforge-bench-mesh-resolution.md): one
`mesh_paths()` helper resolves `./mods/<mod>/…` against the Workshop download as well as the game
root, both roots are overridable with `KENSHI_GAME_DIR` / `KENSHI_WORKSHOP_DIR`, and fixtures 42 and
43a/43b pin it.
