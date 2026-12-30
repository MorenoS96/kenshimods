# result — `scripts/test.sh`, the CI gate, now has fixture cases 33–36 of its own

## The chosen step, and why it is the logical next one

`scripts/test.sh` is the command CI runs on every push and pull request, yet it was the only
behaviour in the repo with zero automated coverage. The repo names this exact gap twice:
`docs/plans/repo-test-harness.md` ("**No fixture suite for `test.sh` itself** … the harness
is verified by running it from the repo root and from `/tmp`") and
`docs/plans/validate-records-fixtures.md` ("**`test.sh` itself still has no test.** … left as
**the next follow-up** rather than bundled here"). Everything else outstanding is human-only
(build `beastforge-weaponry.mod` in the FCS, replace the placeholder meshes — AGENTS.md
rule 2), so adding the harness's own tests is the smallest step an agent can take.

The plan for it is `docs/plans/test-sh-self-tests.md`; this branch implements it. Like the
records-fixture job, the job **pins current behaviour rather than changing it**:
`scripts/test.sh` was not modified.

## Files changed

- `scripts/test-validate.sh` — cases 33–36 inserted after case 32 and before the summary,
  plus a header-comment line naming the harness rules now pinned, plus the
  `KENSHIMOD_NO_SELFTEST=1` recursion guard.
- `CHANGELOG-beastforge-weaponry.md` — new `## 0.9` entry at the top.
- `AGENTS.md`, `README.md`, `mods/beastforge-weaponry/README.md` — new case count and what
  the harness cases pin.
- `docs/plans/repo-test-harness.md` — the "No fixture suite for `test.sh` itself" decision now
  points at cases 33–36.
- `docs/plans/test-sh-self-tests.md` — §8 job record with the measured outputs.
- `assumptions.md` — the last follow-up line replaced with the resolved state plus the
  decisions taken (separate broken mod dir for 34; 34a/34b count as two assertions; `test.sh`
  pinned, not changed).

## Baseline before the change (measured on this branch)

```
$ ./scripts/test.sh          -> 4 checks, 4 green, exit 0 (~1.1 s)
$ ./scripts/test-validate.sh -> 32 passed, 0 failed, exit 0
```

## Final gate, measured after the change

```
$ ./scripts/test-validate.sh | tail -2
PASS 34a
PASS 34b
PASS 35
PASS 36
-----
37 passed, 0 failed
exit=0            (4.9 s; 36 case numbers, 37 assertions, 34a/34b like 15a/15b etc.)

$ ./scripts/test.sh
== ./scripts/validate.sh
OK
GREEN ./scripts/validate.sh
== ./scripts/test-validate.sh
...
37 passed, 0 failed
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
```

Recursion-guard proof: the `test.sh` runs nested inside cases 33–36 are invoked with
`KENSHIMOD_NO_SELFTEST=1`, and `./scripts/test-validate.sh` with that variable set prints
`32 passed, 0 failed` — the inner runs do not recurse.

Case 34 uses its own `mods/broken/` fixture (an empty `broken.mod` plus a settings line with
an inline `#`) rather than editing `mods/beastforge-weaponry/beastforge-weaponry_settings.txt`:
touching the real settings file would make three checks red and turn `FAILED:` into a list.
Case 36 scans `scripts/` and fails if any check script is missing from `test.sh`'s
`run_check` lines.

**No Kenshi, FCS or game-Lua runtime was used by this job.** Only bash and python3 (plus
`lupa` inside `test-lua-settings.py`) run the repo's own checks.

## Human-only follow-ups, unchanged

- Build `beastforge-weaponry.mod` in the FCS (AGENTS.md rule 2 — the FCS is a Windows GUI app
  under Proton and cannot be driven headlessly).
- Replace the vanilla placeholder meshes in `records/weapons.json` and `records/benches.json`
  with real Beastforge art.
