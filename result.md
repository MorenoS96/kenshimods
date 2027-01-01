# result — docs step: recording the crash-is-FAIL fix (CHANGELOG 0.13)

Files touched: `CHANGELOG-beastforge-weaponry.md`, `README.md`, `AGENTS.md`,
`docs/plans/validate-check-crashes-fail.md` (new), `assumptions.md`, `result.md`. Nothing
under `scripts/`, `mods/`, `.github/` or any other doc was changed — this step is documentation
only; the code change is subtask 1's commit `7a000e4`.

## Which step this is, and why it was the logical next one

`docs/plans/validate-sh-crash-silent-fix.md` splits the job in two. Subtask 1 (already merged on
this branch, commit `7a000e4`) added fixtures 46a/46b and 47 to `scripts/test-validate.sh` and
patched `scripts/validate.sh` so a check that crashes reports FAIL instead of OK. Subtask 2 is this
one: record the change the way the repo keeps its record — changelog, README, AGENTS.md, plan note,
assumptions and this file. It is sequenced after 1 because it quotes 1's real terminal output.

Why closing the silent-crash gap was the step to take at all: the remaining roadmap is human work.
Every `Still TODO, by a human` bullet in `CHANGELOG-beastforge-weaponry.md` (0.10, 0.11, 0.12 and
now 0.13) is the `beastforge-weaponry.mod` binary built in the FCS and real Beastforge meshes
instead of vanilla placeholder meshes. The FCS is a Windows GUI app under Proton and there is no Lua
interpreter here (AGENTS.md rule 2), so those stay with a human. The last agent-doable roadmap items
were 0.10 (unfinished Lua literals), 0.11 (test-records.py resolving the six Beastforge bench
meshes) and 0.12 (the per-mod AGENTS.md brief), all done. What was left that a script could still
fix was a bug in the gate itself: two of its checks throw away their own failures, so a mod dir
containing a directory named `x.lua`, or an unreadable file, passed silently. That is the smallest
remaining improvement a machine can make here, and it was done test-first like the three previous
jobs. This step does not change behaviour; it makes the record match the code.

## The gap, reproduced (not read from the code)

`scripts/validate.sh` keeps only stdout from two Python heredocs:

```sh
err=$(python3 - "$lua" <<'PY'
import re, sys
src = open(sys.argv[1], encoding="utf-8", errors="replace").read()
...
PY
)
if [ -n "$err" ]; then echo "FAIL $name: $lua $err"; fail=1; fi
```

Run against the gate as of commit `2c3afb3` in a throwaway tree (`/tmp/crashgap/tree`) whose only mod
dir has an `AGENTS.md` brief and a **directory** named `mods/silentlua/scripts/init/x.lua`:

```
$ bash /tmp/crashgap/pre-fix-validate.sh
Traceback (most recent call last):
  File "<stdin>", line 3, in <module>
IsADirectoryError: [Errno 21] Is a directory: 'mods/silentlua/scripts/init/x.lua'
OK
exit=0
```

`chmod 000` on a genuinely unbalanced `x.lua` is the same shape and hides a real syntax error:
`PermissionError: [Errno 13] Permission denied: 'mods/perm/scripts/init/x.lua'`, then `OK`, `exit=0`.
The records check in the same script already reported its own failure (`FAIL silentrecords: …
records/x.json: invalid JSON: [Errno 21] Is a directory …`, exit 1) because it wraps `open()` in
`try/except` — the Lua check did not, and neither captured stderr.

The fixtures were written red first. Re-measured here by copying the branch to `/tmp/redproof` and
checking out `scripts/validate.sh` at `2c3afb3` inside that copy, so the new cases run against the
unpatched gate:

```
FAIL 46a/46b: got 0/OK and 0/OK
-----
44 passed, 4 failed
```

(33, 34a and 34b were red in the same run — those cases run a copy of this repo through `test.sh`,
whose inner suite then contains the red case; the 0.12 entry recorded the same collateral. Case 47
was green immediately, since the records path already behaves, and it is pinned to keep the two
checks symmetric.)

After the fix, the same throwaway tree reports:

```
FAIL silentlua: mods/silentlua/scripts/init/x.lua cannot read Lua file: [Errno 21] Is a directory: 'mods/silentlua/scripts/init/x.lua'
FAIL perm2: mods/perm2/scripts/init/x.lua cannot read Lua file: [Errno 13] Permission denied: 'mods/perm2/scripts/init/x.lua'
exit=1
```

and a genuinely unbalanced file still FAILs on its own terms:
`FAIL unbal: mods/unbal/scripts/init/x.lua block keywords unbalanced (opens=1 ends=0)`.

## Checks run on this branch

```
$ ./scripts/test.sh
GREEN ./scripts/validate.sh
GREEN ./scripts/test-validate.sh
GREEN ./scripts/test-records.py
GREEN ./scripts/test-lua-settings.py
-----
4 checks, 4 green
exit=0

$ ./scripts/test-validate.sh
PASS 1
…
PASS 45a + 45b
PASS 46a + 46b
PASS 47
-----
48 passed, 0 failed
exit=0              # 47 case numbers, 48 PASS lines

$ KENSHIMOD_NO_SELFTEST=1 ./scripts/test-validate.sh
43 passed, 0 failed
exit=0

$ ./scripts/test-records.py
OK: 8 weapons, 12 benches, 13 settings

$ ./scripts/test-lua-settings.py
19 passed, 0 failed
```

Timing, measured three runs: `./scripts/test-validate.sh` 8.31 s / 8.31 s / 8.33 s on this branch,
against 8.08 s / 8.08 s / 8.10 s measured for 0.12 — the three extra `validate.sh` fixture runs
(46a, 46b, 47) add about a quarter of a second. The counts written into README.md, AGENTS.md,
CHANGELOG 0.13 and the plan note are these measured numbers: 47 case numbers / 48 assertions (case
34 prints two `check` lines; the 15a/15b, 18a/18b, 24a/24b, 27a/27b, 29a/29b, 32a/32b, 38a/38b,
40a/40b, 41a/41b, 43a/43b, 45a/45b and 46a/46b pairs each print one `check_two` line), up from
45/46 in 0.12.

## What the docs now say

- **CHANGELOG 0.13** (new entry at the top): the gap, the pre-fix traceback plus `OK` / `exit=0`, the
  red run (`FAIL 46a/46b: got 0/OK and 0/OK`, `44 passed, 4 failed`), the three-line fix, what cases
  46a/46b and 47 pin, the after-fix `FAIL … cannot read Lua file: [Errno 21] Is a directory: …` line,
  the measured verification output, and the `Still TODO, by a human` bullet carried forward unchanged.
- **README.md / AGENTS.md**: `validate.sh` now described as reporting FAIL when one of its own checks
  crashes (unreadable Lua file, unreadable records file); counts updated to 47 case numbers / 48
  assertions; cases 46a/46b and 47 named alongside 33–36, 37–41, 42/43a/43b and 44/45a/45b.
- **docs/plans/validate-check-crashes-fail.md**: the record note — what and why, the evidence, the
  decisions (stderr captured on both heredocs; `try/except OSError` in the Lua check mirroring the
  records check; no `-type f` on the `find`; fixtures in `test-validate.sh` because case 36 pins the
  four checks; `lupa` still not required) and the alternatives rejected (checking the substitution's
  exit status; failing when `python3` is missing; making `test-lua-settings.py` fail without `lupa`;
  verifying scrap/bench names against `BBGoatsBeastforge.mod`), with "Open questions: None".
- **assumptions.md**: one line per decision, in the existing `Resolved (auto): …` style.

## No Kenshi, FCS or Lua runtime was needed

The gate is bash and coreutils, the fixtures are shell against temp directories, and this step
changed only Markdown. Per AGENTS.md rule 2 the binary `beastforge-weaponry.mod` still has to be
built by a human in the FCS, and the records still use vanilla placeholder meshes until real art
exists — both are the `Still TODO, by a human` items in the changelog.
