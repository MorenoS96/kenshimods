# Plan — teach `scripts/validate.sh` Lua's long comments and long strings

Record of what landed for `validate-lua-long-comments` (the planning record it came
from, with the subtask breakdown and `plan.json`, is this same file as of commit
`d59193b`).

## What and why (one paragraph)

`scripts/validate.sh` is the repo's pre-PR gate (AGENTS.md rule 4, run by
`scripts/test.sh` and by `.github/workflows/tests.yml` on every push and pull request).
Its Lua block-balance check strips comments and string literals with a regex before
counting `function|if|for|while|do|end`, and that regex only knew the level-0 long forms
(`--[[ ... ]]`, `[[ ... ]]`). A perfectly valid mod script written with Lua's level-N long
forms — `--[==[ ... ]==]` or `[=[ ... ]=]` — was mis-tokenised: the `end` inside the comment
or string counted as a block keyword, so the gate rejected legitimate Lua. The validator
said so itself in a `shortcut:` comment ("does not know `--[==[ ... ]==]` comments"), which
is the repo's marker for the next upgrade. The fix is that one regex plus four fixtures;
nothing else in the gate changed. No Kenshi, FCS or Lua runtime is needed for any of it.

## Evidence (run, not read)

Before the fix, a throwaway `mods/` tree containing `mods/longcomment/longcomment.mod` (an
empty dummy, so any FAIL can only come from the Lua check) and `mods/longcomment/scripts/init/x.lua`:

```
$ printf -- '--[==[ line one\nline two with an end\n]==]\nif a then print(1) end\n' > x.lua
$ bash scripts/validate.sh
FAIL longcomment: mods/longcomment/scripts/init/x.lua block keywords unbalanced (opens=1 ends=2)  -> exit 1

$ printf 'local s = [=[ an end here ]=]\nprint(s)\n' > x.lua
FAIL longcomment: mods/longcomment/scripts/init/x.lua block keywords unbalanced (opens=0 ends=1)   -> exit 1
```

Both files are valid Lua — only the real `if`/`end` exist. After the fix, the same two files
run on this branch:

```
$ bash scripts/validate.sh
OK                                                              -> exit 0
$ printf 'if a then\n' > x.lua          # real imbalance, must still FAIL
FAIL longcomment: mods/longcomment/scripts/init/x.lua block keywords unbalanced (opens=1 ends=0)   -> exit 1
```

and the whole gate is green:

```
./scripts/validate.sh          -> OK                            exit 0
./scripts/test-validate.sh     -> 24 passed, 0 failed           exit 0
./scripts/test-records.py      -> OK: 8 weapons, 12 benches, 13 settings   exit 0
./scripts/test-lua-settings.py -> 19 passed, 0 failed (lupa 2.9)  exit 0
./scripts/test.sh              -> 4 checks, 4 green             exit 0
```

## Decisions

- **A regex, not a Lua lexer.** The gate's job is a block count, and the existing
  find-and-skip pattern already does that correctly for every form KenshiLua scripts use;
  swapping in `lupa` or a hand-written tokeniser would add a dependency and a new failure
  mode to a 60-line shell script for one regex group. The `shortcut:` comment keeps the
  upgrade path named for whoever wants it.
- **Only level ≥ 1 was broken.** Level 0 (`--[[ ... ]]`, `[[ ... ]]`) was already matched and
  is pinned by fixture case 13, so the change extends the two existing alternatives instead
  of rewriting the tokeniser — which is why the 21 old fixtures still pass untouched.
- **The long-string alternative backreferences `\2`, not `\1`.** The level of a long comment
  is capture group 1, so `[=[ ... ]=]` — its own level — is group 2. With `\1` the alternative
  matches nothing and the false FAIL survives; checked by running the fixtures red before
  the fix and green after.
- **The unterminated-quote limit stays a shortcut.** Correction (0.10): the claim here that
  "Lua allows literal newlines inside `"..."`" is wrong — Lua 5.1 and KenshiLua reject raw
  newlines inside a short string, and `validate.sh` now flags them; see
  [docs/plans/validate-lua-literals.md](validate-lua-literals.md), the superseding record.
  For well-formed input the greedy match behaves like a lexer; an unterminated quote is a
  syntax error the game's Lua would reject too, and catching it needs a lexer, not a longer
  regex. The `shortcut:` comment now names only this remaining gap.
- **Four fixture files, three assertions.** 22 covers the long comment, 23 the long string,
  and 24a/24b are the guard pair (a long comment beside a genuinely missing `end` still
  FAILs, and the same file with the `end` restored passes), mirroring the 15a/18a style.
  `check_two` counts the pair as one assertion, so the suite reports 24, not 25.
- **Records-schema fixtures were left out.** `validate.sh` also checks `records/*.json`
  (scrap-count types, empty arrays, non-object top level) with no fixtures pinning those
  rules. That is a separate, unrelated gap; adding it here would double a one-regex diff.
  It stays a follow-up.

## Open questions

None. The regex, the `shortcut:` comment and all 24 fixtures are on this branch and green.

## Human-only follow-ups, unchanged by this job

- Build `beastforge-weaponry.mod` in the FCS (AGENTS.md rule 2 — the FCS is a Windows GUI
  app under Proton and cannot be driven headlessly).
- Replace the vanilla placeholder meshes in `records/weapons.json` and `records/benches.json`
  with real Beastforge art.
