# result — `scripts/validate.sh` now catches unfinished Lua literals (fixtures 37–41)

## The chosen step, and why it is the logical next one

`docs/plans/validate-lua-literals.md` is the only plan on the repo's roadmap whose work is
still unfinished, and it is the only one an agent *can* do: the remaining items are human-only
(build `beastforge-weaponry.mod` in the FCS, replace the placeholder meshes — AGENTS.md rule 2).
`validate.sh` is the hard pre-PR gate (`scripts/test.sh`, `.github/workflows/tests.yml`), and its
Lua check strips comments and strings with one regex, so a never-closed literal is either blessed
or blamed on the wrong thing. The gap the code itself admits — the `shortcut:` comment on the Lua
loop ("regex stripping still miscounts a file with an unterminated quote … the upgrade path is a
real Lua lexer") — is closed here with a stdlib character scanner.

Subtask branch `validate-lua-literals-1` touched: `scripts/validate.sh`,
`scripts/test-validate.sh`, `result.md` (this record). The merged `validate-lua-literals`
branch additionally touched `AGENTS.md`, `README.md`, `CHANGELOG-beastforge-weaponry.md`,
`assumptions.md`, `docs/plans/validate-lua-literals.md` (docs subtasks) and, in review round 3,
`docs/plans/validate-lua-long-comments.md` and the fixture suite again.

## The bug, reproduced before any change

Throwaway tree `mods/m/scripts/init/x.lua`, run as `bash <repo>/scripts/validate.sh` with cwd in
that tree (branch `validate-lua-literals-1` @ `904b4dd`, validator unmodified):

```
$ printf 'local s = "an end here\n'          > mods/m/scripts/init/x.lua
$ bash scripts/validate.sh
FAIL m: mods/m/scripts/init/x.lua block keywords unbalanced (opens=0 ends=1)
exit=1                       # wrong reason; the real fault is the unclosed quote

$ printf -- '--[[ never closed, and an end here\n' > mods/m/scripts/init/x.lua
$ bash scripts/validate.sh
OK
exit=0                       # invalid Lua, silently accepted

$ printf 'local s = [=[ open\nprint(1)\n'    > mods/m/scripts/init/x.lua
$ bash scripts/validate.sh
OK
exit=0                       # invalid Lua, silently accepted
```

A real Lua runtime (lupa 2.9 installed on this machine, `lua.compile`) calls all three syntax
errors, so the gate is wrong, not the fixtures:

| x.lua contains | validate.sh before | lupa says |
|---|---|---|
| `local s = "an end here` | `FAIL … block keywords unbalanced (opens=0 ends=1)` | `unfinished string near '"an end here'` |
| `--[[ never closed, and an end here` | `OK`, exit 0 | `unfinished long comment (starting at line 1) near <eof>` |
| `local s = [=[ open` + `print(1)` | `OK`, exit 0 | `unfinished long string (starting at line 1) near <eof>` |

## Step 1 — fixtures first (red)

Cases 37, 38a/38b and 39 were added verbatim to `scripts/test-validate.sh` after the 33–36
harness block, before the `echo "-----"` summary, reusing the existing `fixture`,
`run_validate`, `check` and `check_two` helpers, plus a header-comment line naming the new rule.
Run against the *old* validator (`HEAD:scripts/validate.sh`, self-test guard set so the nested
`test.sh` runs do not recurse):

```
$ KENSHIMOD_NO_SELFTEST=1 bash scripts/test-validate.sh
PASS 1 … PASS 32a + 32b        (all 32 non-harness cases still green)
FAIL 37: expected exit 1 matching /^FAIL unterminatedstring: mods/unterminatedstring/scripts/init/x\.lua unfinished string literal at line 1$/, got exit 1: FAIL unterminatedstring: mods/unterminatedstring/scripts/init/x.lua block keywords unbalanced (opens=0 ends=1)
FAIL 38a/38b: got 0/OK and 0/OK
FAIL 39: expected exit 1 matching /^FAIL unterminatedlongstring: mods/unterminatedlongstring/scripts/init/x\.lua unfinished long string at line 1$/, got exit 0: OK
-----
32 passed, 3 failed
exit=1
```

Note on the plan's wording ("37 must PASS and 38a and 39 must FAIL before the fix"): case 37 is
also red before the fix — the old validator names the file but blames block keywords, so the
message regex does not match. The 37 *existing* assertions do stay green, which is the real point.
Without the `KENSHIMOD_NO_SELFTEST` guard the run prints `34 passed, 6 failed`, because cases
33/34a/34b each run a full `test.sh` against a copy of the repo that at that moment contains the
red fixtures — expected, and it disappears once the fix lands.

## Step 2 — the fix

In `scripts/validate.sh`, only the `SKIP` regex + `finditer` strip inside the existing
`python3 - "$lua" <<'PY'` heredoc is replaced by one left-to-right scanner `strip_literals(src)`
returning `(code, err)`:

- `--` followed by `[`: read the `=` level, require the second `[`, then look for `]` + the same
  number of `=` + `]`. Missing close → `unfinished long comment at line N` (N = the line of `--[[`).
  `--` otherwise skips to the next newline (or EOF).
- `"` or `'`: scan honouring `\` escapes to the matching quote; a raw newline or EOF first is
  Lua 5.1's "unfinished string" → `unfinished string literal at line N` (N = the line of the quote).
  Lua 5.1 does not allow raw newlines inside a short string (checked with lupa 2.9:
  `local s = 'a` + newline + `b'` → `unfinished string near ''a'`), so stopping at the newline is
  correct; `\` + newline is still an escape and is skipped.
- `[` followed by `=`* and `[`: long string, closed at the same level, else
  `unfinished long string at line N`. A bare `[` (no `=`) is ordinary code.
- Everything else is appended to `code` and counted as before.

In the heredoc: `code, err = strip_literals(src)`, and if `err` is truthy it is printed and the
script exits 0 for that file, so an unfinished literal produces exactly one error and the block
count is not also printed. The FAIL line still comes from the unchanged
`echo "FAIL $name: $lua $err"`. The token-stack block counting and the repeat/until check are
byte-identical — checked programmatically against `HEAD` (`block-counting identical: True`).

The `shortcut:` comment above the loop now names the real remaining limit: the scanner only
guarantees literals are closed and block keywords / repeat-until balance; it does not check Lua
syntax inside the code (no keyword, table or goto validation). The upgrade path is compiling every
file with lupa in `scripts/test-lua-settings.py`, or running `luac -p`.

## Extra scanner-vs-runtime spot checks (measured, not in the fixture suite)

Nine files run through both the new scanner and lupa; the verdicts agree on every one:

| x.lua | validate.sh now | lupa |
|---|---|---|
| `local s = "a "b" end` (unescaped quote inside the string) | `FAIL … unfinished string literal at line 1` | `unfinished string near '" end'` |
| `local s = "a \"b\" end"` (escaped quotes) + `if x then print(s) end` | `OK` | OK |
| `--[[ line one\nend here\n]]` + `if a then print(1) end` | `OK` | OK |
| `local t = { [1] = "x" }` + `if t then print(1) end` | `OK` | OK |
| `local s = "unterminated at eof` (no trailing newline) | `FAIL … unfinished string literal at line 1` | `unfinished string near <eof>` |
| `print("ok")` then `--[[ unclosed` on line 2 | `FAIL … unfinished long comment at line 2` | `unfinished long comment (starting at line 2) near <eof>` |
| `local s = [=[ ]] incomplete` | `FAIL … unfinished long string at line 1` | `unfinished long string (starting at line 1) near <eof>` |
| `local s = 'a` + newline + `b'` | `FAIL … unfinished string literal at line 1` | `unfinished string near ''a'` |
| `local s = [=[ a ]==]` (wrong level) | `FAIL … unfinished long string at line 1` | `unfinished long string (starting at line 1) near <eof>` |
| `--[==[ closed ]==]` + `repeat print(1) until x` | `OK` | OK |

## Step 3 — verification (real output)

```
$ ./scripts/test.sh
== ./scripts/validate.sh
OK
GREEN ./scripts/validate.sh
== ./scripts/test-validate.sh
…
PASS 37
PASS 38a + 38b
PASS 39
PASS 40a + 40b
PASS 41a + 41b
-----
42 passed, 0 failed
GREEN ./scripts/test-validate.sh
== ./scripts/test-records.py
OK: 8 weapons, 12 benches, 13 settings
GREEN ./scripts/test-records.py
== ./scripts/test-lua-settings.py
19 passed, 0 failed
GREEN ./scripts/test-lua-settings.py
-----
4 checks, 4 green
exit=0

$ ./scripts/test-validate.sh
42 passed, 0 failed
exit=0                    (41 case numbers, 42 assertions: 37, 38a+38b, 40a+40b and 41a+41b,
                          each pair counted as one assertion; re-run at the end of the branch)

$ ./scripts/validate.sh
OK
exit=0                    (the real mods/beastforge-weaponry/scripts/init/beastforge-weaponry.lua
                          still passes; the other checks also stay green)
```

And the three bad files from the repro now FAIL with the literal message:

```
FAIL m: mods/m/scripts/init/x.lua unfinished string literal at line 1     exit=1
FAIL m: mods/m/scripts/init/x.lua unfinished long comment at line 1       exit=1
FAIL m: mods/m/scripts/init/x.lua unfinished long string at line 1        exit=1
```

## Assumptions and decisions (this job may not touch `assumptions.md` — docs subtask owns it)

- The gate stays dependency-free: scanner in the existing heredoc, no `lupa`/`luac` requirement.
- A raw newline ends a short string (Lua 5.1 behaviour, verified with lupa 2.9); `\` + newline is
  still an escape.
- The first unfinished literal is the only error printed for that file.
- Fixtures 37–39 and the fix land in one commit, so the gate is never left red on the branch.
- Long comments/strings must close at the same `=` level (no nesting), same rule as before.
- lupa here is 2.9 with its default runtime (`lupa.lua55`); `lupa.LuaRuntime().compile` is what was
  run. It reports the same unfinished-literal messages as the game's Lua for these cases.

## Not done here, on purpose

- `scripts/test-records.py` still skips the six Beastforge bench mesh paths because they only
  resolve inside the Workshop download (`233860/3282759164`), not under this repo's `mods/`. That
  is a separate job; bundling it would make one PR two unrelated changes.
- Full Lua syntax checking (`luac -p` or compiling every file in lupa) is named in the new
  `shortcut:` comment as the upgrade path, not implemented.

**No Kenshi, FCS or game Lua runtime was used by this job** (AGENTS.md rule 2): only bash and
python3 stdlib run the validator and its fixtures. `lupa` appears only as evidence in the tables
above, and `scripts/test-lua-settings.py` uses it as before (unchanged by this job). The
`beastforge-weaponry.mod` binary still has to be produced by a human in the FCS.

## Review round 2 — level-0 long strings `[[ … ]]` were a regression, fixed

The review's finding (the one marked unambiguous): the scanner only recognised a long string when
`[` was immediately followed by `=`, but the regex it replaced, `r'\[(=*)\[.*?\]\1\]'`, matched
level 0 too. So a valid `[[ … ]]` long string was counted as code and the gate produced false FAILs.

Reproduced on the branch **before** the fix, throwaway tree with three mods, cwd in that tree:

```
$ bash <repo>/scripts/validate.sh
FAIL m: mods/m/scripts/init/x.lua block keywords unbalanced (opens=0 ends=1)     # local s = [[ end ]]
FAIL m2: mods/m2/scripts/init/x.lua block keywords unbalanced (opens=1 ends=0)   # local s = [[ a do here ]]
FAIL m3: mods/m3/scripts/init/x.lua unfinished string literal at line 1           # local s = [[ it's fine ]]
exit=1
```

lupa 2.9 `load` on those same three files returns a Lua function, i.e. all three are valid Lua, so
the FAILs are false positives:

```
$ python3 -c "import lupa; lua=lupa.LuaRuntime(); f=lua.eval('function(s) return load(s) end');
  print(f('local s = [[ end ]]'), f('local s = [[ a do here ]]'), f("local s = [[ it's fine ]]"))"
<Lua function …> <Lua function …> <Lua function …>
```

Fix, two lines in `scripts/validate.sh`: the guard becomes
`if c == "[" and src[i + 1:i + 2] in ("=", "["):` so the existing `=`-counting loop also handles
level 0 (`close = "]]"`), and the stale comment on the fall-through line is corrected — a *lone*
`[` (a table index) is code, `[[` is not. The block-counting and repeat/until code is untouched.

Fixtures 40a/40b pin both sides of the rule: `[[ an end here\nstill in the string ]]` is OK (the
`end` inside is not counted), and the same file without the closing `]]` FAILs as
`unfinished long string at line 1`, not as a keyword imbalance. lupa agrees: 40a compiles, 40b
reports `unfinished long string (starting at line 1) near <eof>`. Header comment of the suite now
lists level-0 long strings.

After the fix, the same throwaway tree:

```
$ bash <repo>/scripts/validate.sh
FAIL longcomment: mods/longcomment/scripts/init/x.lua unfinished long comment at line 1
FAIL longstring: mods/longstring/scripts/init/x.lua unfinished long string at line 1
FAIL lvl0unclosed: mods/lvl0unclosed/scripts/init/x.lua unfinished long string at line 1
FAIL str: mods/str/scripts/init/x.lua unfinished string literal at line 1
exit=1
```

The three Step-1 bad files still FAIL with the literal message (exit 1), and the three level-0
long-string files now sit in a mod that reports no FAIL at all.

```
$ ./scripts/test-validate.sh        → 41 passed, 0 failed   exit 0
$ ./scripts/test.sh                 → 4 checks, 4 green    exit 0
$ ./scripts/validate.sh             → OK                   exit 0
```

(41 assertions, 40 case numbers: 37, 38a+38b as one pair, 39, 40a+40b as one pair. The suite is
not self-referential about its own count, so adding a case does not break cases 33–36.)

Decision recorded here rather than in `assumptions.md`, which this job may not touch (docs subtask
owns it): the new case is numbered 40a/40b — a pair, matching the style of 15/18/24/27/29/32 — so
the false-positive guard and the error message are both pinned.

## Review round 3 — the raw-newline rule had no fixture, and two docs contradicted the branch

All three review findings were marked unambiguous.

1. **No fixture pinned the changed behaviour.** The old regex allowed a raw newline inside
   `"..."`; the scanner now FAILs on it. Measured before this round, on the same throwaway tree:
   `origin/HEAD` validate.sh → `OK` exit 0 for `local s = "a` newline `b"`; HEAD →
   `FAIL … unfinished string literal at line 1` exit 1; lupa 2.9 says `unfinished string near '"a'`.
   Added cases 41a/41b (one `check_two`): 41a, `local s = "a` newline `b"` →
   `unfinished string literal at line 1`, exit 1; 41b, `local s = "a\` newline `b"` (Lua's
   backslash-newline escape) → `OK`, exit 0. lupa confirms 41b compiles to `'a\nb'`.
2. **Stale figures in this record.** Step 3's block said `40 passed, 0 failed` and
   `39 case numbers, 40 assertions` — those were the Step-1-era numbers; the merged branch runs
   `42 passed, 0 failed`, 41 case numbers, 42 assertions (inner guarded runs: `37 passed`).
   The title and the "Files touched" line were fixed the same way.
3. **`docs/plans/validate-lua-long-comments.md` still claimed** "Lua allows literal newlines
   inside `"..."`" — wrong, and the CHANGELOG 0.10 and this branch's plan say so. The sentence is
   now corrected in place and points at `docs/plans/validate-lua-literals.md` as the superseding
   record.

Final gate, re-run after this round:

```
$ ./scripts/test-validate.sh        → 42 passed, 0 failed  exit 0
$ KENSHIMOD_NO_SELFTEST=1 ./scripts/test-validate.sh → 37 passed, 0 failed  exit 0
$ ./scripts/test.sh                 → 4 checks, 4 green   exit 0
$ ./scripts/validate.sh             → OK                  exit 0
```
