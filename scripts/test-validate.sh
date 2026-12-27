#!/usr/bin/env bash
# Fixture tests for scripts/validate.sh.
#
# Builds a tiny temp repo (mods/<name>/...) per case, runs validate.sh with cwd
# set to that repo, and asserts the FAIL/OK lines and the exit code.
#
# Cases 3, 4, 6, 7 and 10 describe behaviour validate.sh does NOT have yet
# (records validation, lenient KEY = value, elseif-aware Lua block counting,
# settings files nested in subdirectories). They are expected to stay RED
# until that work lands; the rest pin the current behaviour.
set -u

SCRIPT_DIR=$(cd "$(dirname "$0")" && pwd)
VALIDATE="$SCRIPT_DIR/validate.sh"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

pass=0
fail=0

# fixture <case> <modname>  ->  $TMP/<case>/mods/<modname>/
fixture() { mkdir -p "$TMP/$1/mods/$2"; }

# run_validate <case>  ->  sets OUT and CODE globals
run_validate() {
  OUT=$(cd "$TMP/$1" && bash "$VALIDATE")
  CODE=$?
}

# check <case> <expected-exit> <expected-output-regex>
check() {
  if [ "$CODE" -eq "$2" ] && printf '%s\n' "$OUT" | grep -qE "$3"; then
    echo "PASS $1"
    pass=$((pass + 1))
  else
    echo "FAIL $1: expected exit $2 matching /$3/, got exit $CODE: $OUT"
    fail=$((fail + 1))
  fi
}

# 1. mod with no .mod, no scripts/init/*.lua, no records/*.json -> FAIL
fixture 1 emptymod
run_validate 1
check 1 1 '^FAIL emptymod: needs a \.mod file, scripts/init/\*\.lua or records/\*\.json$'

# 2. mod with only a valid records/x.json -> OK
fixture 2 jsonmod
mkdir -p "$TMP/2/mods/jsonmod/records"
printf '{"weapons":[{"bench":"workbench"}]}' > "$TMP/2/mods/jsonmod/records/x.json"
run_validate 2
check 2 0 '^OK$'

# 3. records/x.json is invalid JSON -> FAIL (RED until records validation lands)
fixture 3 badjson
mkdir -p "$TMP/3/mods/badjson/records"
printf '{ "weapons": [ }' > "$TMP/3/mods/badjson/records/x.json"
run_validate 3
check 3 1 '^FAIL badjson:.*records/x\.json'

# 4. records/weapons.json weapon object missing required keys -> FAIL (RED)
fixture 4 missingkeys
mkdir -p "$TMP/4/mods/missingkeys/records"
printf '{"weapons":[{"string_id":"test-blade"}]}' > "$TMP/4/mods/missingkeys/records/weapons.json"
run_validate 4
check 4 1 '^FAIL missingkeys:.*records/weapons\.json'

# 5. settings file with a junk line -> FAIL
fixture 5 junksettings
mkdir -p "$TMP/5/mods/junksettings/scripts/init"
printf 'print("hi")\n' > "$TMP/5/mods/junksettings/scripts/init/x.lua"
printf 'hello world\n' > "$TMP/5/mods/junksettings/settings.txt"
run_validate 5
check 5 1 '^FAIL junksettings: mods/junksettings/settings\.txt has lines that are not KEY=value or # comments$'

# 6. settings line 'damage_scale = 1.5' (spaces around =) -> OK (RED: currently FAILs)
fixture 6 spacesettings
mkdir -p "$TMP/6/mods/spacesettings/records"
printf '{"weapons":[]}' > "$TMP/6/mods/spacesettings/records/x.json"
printf 'damage_scale = 1.5\n' > "$TMP/6/mods/spacesettings/settings.txt"
run_validate 6
check 6 0 '^OK$'

# 7. Lua file with an elseif chain -> OK (RED: then/elseif counting is naive today)
fixture 7 elseiflua
mkdir -p "$TMP/7/mods/elseiflua/scripts/init"
printf 'if a then print(1) elseif b then print(2) end\n' > "$TMP/7/mods/elseiflua/scripts/init/x.lua"
run_validate 7
check 7 0 '^OK$'

# 8. genuinely unbalanced Lua block -> FAIL
fixture 8 unbalanced
mkdir -p "$TMP/8/mods/unbalanced/scripts/init"
printf 'function f() end\nif a then\n' > "$TMP/8/mods/unbalanced/scripts/init/x.lua"
run_validate 8
check 8 1 '^FAIL unbalanced: mods/unbalanced/scripts/init/x\.lua block keywords unbalanced'

# 9. empty .lua file -> skipped, no FAIL
fixture 9 emptylua
mkdir -p "$TMP/9/mods/emptylua/records" "$TMP/9/mods/emptylua/scripts"
printf '{"weapons":[]}' > "$TMP/9/mods/emptylua/records/x.json"
printf '' > "$TMP/9/mods/emptylua/scripts/empty.lua"
run_validate 9
check 9 0 '^OK$'

# 10. settings file nested in a subdirectory of the mod dir is checked -> FAIL (RED)
fixture 10 nestedsettings
mkdir -p "$TMP/10/mods/nestedsettings/records" "$TMP/10/mods/nestedsettings/sub"
printf '{"weapons":[]}' > "$TMP/10/mods/nestedsettings/records/x.json"
printf 'hello world\n' > "$TMP/10/mods/nestedsettings/sub/settings.txt"
run_validate 10
check 10 1 '^FAIL nestedsettings:.*sub/settings\.txt'

echo "-----"
echo "$pass passed, $fail failed"
[ "$fail" -eq 0 ]
