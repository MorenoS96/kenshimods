#!/usr/bin/env bash
# Fixture tests for scripts/validate.sh, scripts/test.sh and scripts/test-records.py.
#
# Builds a tiny temp repo (mods/<name>/...) per case, runs validate.sh with cwd
# set to that repo, and asserts the FAIL/OK lines and the exit code. Cases 42 and
# 43a/43b run scripts/test-records.py the same way and pin how it resolves bench
# meshes (game root vs Steam Workshop download).
#
# All cases pass and pin validate.sh's behaviour: records/*.json validation
# (top level must be an object of arrays, every array element a record object,
# name/string_id non-empty, weapons needing scrap/bench/skill strings, an
# integer scrap_count >= 1 and numeric cut_mult/blunt_mult/reach/weight_kg/value,
# at least one non-empty record array),
# KEY = value settings where a value may not contain '#' (no inline comments),
# whole-line # comments and blank lines, elseif-aware Lua block counting, level-N Lua long comments/long strings,
# settings files nested in subdirectories,
# unfinished Lua string and long-comment literals (cases 37-39), level-0 long strings (40a/40b),
# raw newlines inside short strings (41a/41b),
# the AGENTS.md brief required in every mod directory (cases 44, 45a/45b),
# and scripts/test.sh itself (cases 33-36): it runs all four checks from any cwd, a RED check does
# not stop the run, a missing check script is reported RED with exit 1, and every check script in
# scripts/ appears in its run_check lines,
# and scripts/test-records.py's bench-mesh resolution (cases 42, 43a/43b): a bench mesh that
# points at the Beastforge Workshop download FAILs when that mesh is missing, real records pass,
# and the whole mesh check is skipped silently when neither Kenshi nor the Workshop tree exists,
# and scripts/test-records.py's record-consistency rules (cases 46-55): quoted settings values,
# settings keys the init Lua does not read, settings ranges, duplicate string_id, a weapon whose
# bench is not in benches.json, a zero-count build cost, the animal/bench pairing, a weapon's
# scrap item belonging to its animal, and every animal's standalone fallback bench existing.
set -u

SCRIPT_DIR=$(cd "$(dirname "$0")" && pwd)
VALIDATE="$SCRIPT_DIR/validate.sh"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

pass=0
fail=0

# fixture <case> <modname> -> $TMP/<case>/mods/<modname>/, plus the AGENTS.md brief that
# validate.sh now requires (AGENTS.md rule 3), so every fixture models that rule.
fixture() { mkdir -p "$TMP/$1/mods/$2"; printf 'Fixture mod for case %s.\n' "$1" > "$TMP/$1/mods/$2/AGENTS.md"; }

# repo_copy <case>  ->  $TMP/<case>/ with this repo's scripts/ and mods/ copied in
repo_copy() { mkdir -p "$TMP/$1"; cp -r "$SCRIPT_DIR" "$TMP/$1/scripts"; cp -r "$SCRIPT_DIR/../mods" "$TMP/$1/mods"; }

# run_validate <case>  ->  sets OUT and CODE globals
run_validate() {
  OUT=$(cd "$TMP/$1" && bash "$VALIDATE")
  CODE=$?
}

# run_records <case> [ENV=VAL ...]  ->  run test-records.py with cwd in the case dir
run_records() {
  OUT=$(cd "$TMP/$1" && env "${@:2}" python3 "$SCRIPT_DIR/test-records.py")
  CODE=$?
}

# which runner check/check_two use; switched to run_records for the test-records.py cases
RUNNER=run_validate

# check_two <caseA> <exitA> <regexA> <caseB> <exitB> <regexB> [ENV=VAL for B] -> one PASS/FAIL line for a pair
check_two() {
  $RUNNER "$1"
  code1=$CODE out1=$OUT
  ok=1
  { [ "$code1" -eq "$2" ] && printf '%s\n' "$out1" | grep -qE "$3"; } || ok=0
  $RUNNER "$4" "${@:7}"
  { [ "$CODE" -eq "$5" ] && printf '%s\n' "$OUT" | grep -qE "$6"; } || ok=0
  if [ "$ok" -eq 1 ]; then
    echo "PASS $1 + $4"
    pass=$((pass + 1))
  else
    echo "FAIL $1/$4: got $code1/$out1 and $CODE/$OUT"
    fail=$((fail + 1))
  fi
}

# check <case> <expected-exit> <expected-output-regex> [extra-output-regex]
check() {
  if [ "$CODE" -eq "$2" ] && printf '%s\n' "$OUT" | grep -qE "$3" &&
     { [ $# -lt 4 ] || printf '%s\n' "$OUT" | grep -qE "$4"; }; then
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
# The record is a complete weapon record, not a stub: once records/*.json are
# validated (subtask 2) these fixtures must still be green, so they have to
# satisfy the documented contract in docs/plans/beastforge-weaponry-records-and-validator.md.
fixture 2 jsonmod
mkdir -p "$TMP/2/mods/jsonmod/records"
printf '{"weapons":[{"name":"Bone Club","string_id":"bfw_bone_club","scrap":"Bonedog Scraps","scrap_count":2,"bench":"Beakthing Armour Crafting Bench","skill":"weapon smithing","class":"club","cut_mult":0.15,"blunt_mult":0.85,"reach":20,"weight_kg":16,"value":120}]}' > "$TMP/2/mods/jsonmod/records/x.json"
run_validate 2
check 2 0 '^OK$'

# 3. records/x.json is invalid JSON -> FAIL
fixture 3 badjson
mkdir -p "$TMP/3/mods/badjson/records"
printf '{ "weapons": [ }' > "$TMP/3/mods/badjson/records/x.json"
run_validate 3
check 3 1 '^FAIL badjson:.*records/x\.json'

# 4. records/weapons.json weapon object missing required keys -> FAIL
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

# 6. settings line 'damage_scale = 1.5' (spaces around =) -> OK
# Evidence is a dummy .mod, not an empty records array, so the future records
# validator has nothing to reject.
fixture 6 spacesettings
printf '' > "$TMP/6/mods/spacesettings/spacesettings.mod"
printf 'damage_scale = 1.5\n' > "$TMP/6/mods/spacesettings/settings.txt"
run_validate 6
check 6 0 '^OK$'

# 7. Lua file with an elseif chain -> OK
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
mkdir -p "$TMP/9/mods/emptylua/scripts"
printf '' > "$TMP/9/mods/emptylua/emptylua.mod"
printf '' > "$TMP/9/mods/emptylua/scripts/empty.lua"
run_validate 9
check 9 0 '^OK$'

# 10. settings file nested in a subdirectory of the mod dir is checked -> FAIL
# The FAIL must come from the nested settings file, so the mod's other content is clean.
fixture 10 nestedsettings
mkdir -p "$TMP/10/mods/nestedsettings/sub"
printf '' > "$TMP/10/mods/nestedsettings/nestedsettings.mod"
printf 'hello world\n' > "$TMP/10/mods/nestedsettings/sub/settings.txt"
run_validate 10
check 10 1 '^FAIL nestedsettings:.*sub/settings\.txt'

# 11. settings file with a # comment, a blank line and KEY = value -> OK
fixture 11 commentsettings
mkdir -p "$TMP/11/mods/commentsettings/scripts/init"
printf 'print("hi")\n' > "$TMP/11/mods/commentsettings/scripts/init/x.lua"
printf '# a comment\n\nKEY = value\n' > "$TMP/11/mods/commentsettings/settings.txt"
run_validate 11
check 11 0 '^OK$'

# 12. Lua with a -- comment and a string containing 'end' -> OK (they are not keywords)
fixture 12 luacomments
mkdir -p "$TMP/12/mods/luacomments/scripts/init"
printf -- '-- an end here\nlocal s = "the end"\nif a then print("do") end\n' > "$TMP/12/mods/luacomments/scripts/init/x.lua"
run_validate 12
check 12 0 '^OK$'

# 13. Lua with a --[[ block comment ]] containing end/do plus a balanced for loop -> OK
fixture 13 luablockcomment
mkdir -p "$TMP/13/mods/luablockcomment/scripts/init"
printf -- '--[[ an end and a do live here ]]\nfor i = 1, 3 do print(i) end\n' > "$TMP/13/mods/luablockcomment/scripts/init/x.lua"
run_validate 13
check 13 0 '^OK$'

# 14. Lua with a genuinely unterminated if -> FAIL naming the file
fixture 14 unterminatedif
mkdir -p "$TMP/14/mods/unterminatedif/scripts/init"
printf 'if a then\nprint("the end")\n' > "$TMP/14/mods/unterminatedif/scripts/init/x.lua"
run_validate 14
check 14 1 '^FAIL unterminatedif: mods/unterminatedif/scripts/init/x\.lua block keywords unbalanced'

# 15. repeat...until balance: matched repeat/until -> OK, missing until -> FAIL
fixture 15a repeatok
mkdir -p "$TMP/15a/mods/repeatok/scripts/init"
printf 'repeat print(1) until x\nif a then print(2) end\n' > "$TMP/15a/mods/repeatok/scripts/init/x.lua"
fixture 15b repeatbad
mkdir -p "$TMP/15b/mods/repeatbad/scripts/init"
printf 'repeat print(1)\nif a then print(2) end\n' > "$TMP/15b/mods/repeatbad/scripts/init/x.lua"
check_two 15a 0 '^OK$' 15b 1 '^FAIL repeatbad: mods/repeatbad/scripts/init/x\.lua repeat/until unbalanced'

# 16. a '--' inside a string literal is not a line comment, so the quotes stay paired
# and the real if/end still balances (comment passes before strings miscounted them)
fixture 16 stringwithdashes
mkdir -p "$TMP/16/mods/stringwithdashes/scripts/init"
printf 'local lines = {\n  "-- end"\n}\nif x then print("hi") end\n' > "$TMP/16/mods/stringwithdashes/scripts/init/x.lua"
run_validate 16
check 16 0 '^OK$'

# 17. a for header that spans several lines with a nested loop inside it: the outer
# do belongs to the outer for, not to the nested one
fixture 17 multilineforheader
mkdir -p "$TMP/17/mods/multilineforheader/scripts/init"
printf 'for _, b in ipairs({\n  { function() for i = 1, 2 do print(i) end end }\n}) do\n  print(b)\nend\n' > "$TMP/17/mods/multilineforheader/scripts/init/x.lua"
run_validate 17
check 17 0 '^OK$'

# 18. a '#' inside a settings value is not a comment the in-game reader can parse:
# 'DAMAGE_SCALE=1.5 # doubled by the smith' FAILs, and the same file with the inline
# comment removed is OK. Evidence is a dummy .mod so the FAIL comes from settings.txt.
fixture 18a inlinehash
printf '' > "$TMP/18a/mods/inlinehash/inlinehash.mod"
printf 'DAMAGE_SCALE=1.5 # doubled by the smith\n' > "$TMP/18a/mods/inlinehash/settings.txt"
fixture 18b inlinehashclean
printf '' > "$TMP/18b/mods/inlinehashclean/inlinehashclean.mod"
printf 'DAMAGE_SCALE=1.5\n' > "$TMP/18b/mods/inlinehashclean/settings.txt"
check_two 18a 1 '^FAIL inlinehash: mods/inlinehash/settings\.txt has lines that are not KEY=value or # comments$' 18b 0 '^OK$'

# 19. a quoted value, e.g. LOG_FILE="" (the documented way to disable logging), stays legal
fixture 19 quotedvalue
printf '' > "$TMP/19/mods/quotedvalue/quotedvalue.mod"
printf 'LOG_FILE=""\n' > "$TMP/19/mods/quotedvalue/settings.txt"
run_validate 19
check 19 0 '^OK$'

# 20. a repo with no mods/ directory at all is not a structure violation -> OK
mkdir -p "$TMP/20"
run_validate 20
check 20 0 '^OK$'

# 21. an empty mods/ directory (no mod inside) -> OK
mkdir -p "$TMP/21/mods"
run_validate 21
check 21 0 '^OK$'

# 22. a level-1 long comment --[==[ ... ]==] containing 'end' is stripped, so the
# real if/end still balances. Evidence is a dummy .mod so the result comes from Lua.
fixture 22 longcommentlevel1
printf '' > "$TMP/22/mods/longcommentlevel1/longcommentlevel1.mod"
mkdir -p "$TMP/22/mods/longcommentlevel1/scripts/init"
printf -- '--[==[ line one\nline two with an end\n]==]\nif a then print(1) end\n' > "$TMP/22/mods/longcommentlevel1/scripts/init/x.lua"
run_validate 22
check 22 0 '^OK$'

# 23. a level-1 long string [=[ ... ]=] containing 'end' is stripped the same way
fixture 23 longstringlevel1
printf '' > "$TMP/23/mods/longstringlevel1/longstringlevel1.mod"
mkdir -p "$TMP/23/mods/longstringlevel1/scripts/init"
printf 'local s = [=[ an end here ]=]\nprint(s)\n' > "$TMP/23/mods/longstringlevel1/scripts/init/x.lua"
run_validate 23
check 23 0 '^OK$'

# 24a/24b. a level-1 long comment does not hide a genuinely missing 'end': with only
# 'if a then' the validator still FAILs, and adding the end makes the same file OK.
fixture 24a unbalancednexttolongcomment
printf '' > "$TMP/24a/mods/unbalancednexttolongcomment/unbalancednexttolongcomment.mod"
mkdir -p "$TMP/24a/mods/unbalancednexttolongcomment/scripts/init"
printf -- '--[==[ an end inside ]==]\nif a then\n' > "$TMP/24a/mods/unbalancednexttolongcomment/scripts/init/x.lua"
fixture 24b unbalancednexttolongcommentfixed
printf '' > "$TMP/24b/mods/unbalancednexttolongcommentfixed/unbalancednexttolongcommentfixed.mod"
mkdir -p "$TMP/24b/mods/unbalancednexttolongcommentfixed/scripts/init"
printf -- '--[==[ an end inside ]==]\nif a then\nend\n' > "$TMP/24b/mods/unbalancednexttolongcommentfixed/scripts/init/x.lua"
check_two 24a 1 '^FAIL unbalancednexttolongcomment: mods/unbalancednexttolongcomment/scripts/init/x\.lua block keywords unbalanced \(opens=1 ends=0\)$' 24b 0 '^OK$'

# 25. a records file whose top level is an array instead of an object of arrays -> FAIL
fixture 25 toparray
mkdir -p "$TMP/25/mods/toparray/records"
printf '[{"name":"x","string_id":"y"}]' > "$TMP/25/mods/toparray/records/x.json"
run_validate 25
check 25 1 '^FAIL toparray:.*top level must be an object of record arrays$'

# 26. an array element that is a string, not a record object -> FAIL
fixture 26 strarray
mkdir -p "$TMP/26/mods/strarray/records"
printf '{"notes":["a","b"]}' > "$TMP/26/mods/strarray/records/x.json"
run_validate 26
check 26 1 '^FAIL strarray:.*notes\[0\] is not a record object$'

# 27a/27b. a weapon record with an empty "name" FAILs; the same record with a name is OK
fixture 27a emptyname
mkdir -p "$TMP/27a/mods/emptyname/records"
printf '{"weapons":[{"name":"","string_id":"bfw_bone_club","scrap":"Bonedog Scraps","scrap_count":2,"bench":"Beakthing Armour Crafting Bench","skill":"weapon smithing","class":"club","cut_mult":0.15,"blunt_mult":0.85,"reach":20,"weight_kg":16,"value":120}]}' > "$TMP/27a/mods/emptyname/records/x.json"
fixture 27b fullname
mkdir -p "$TMP/27b/mods/fullname/records"
printf '{"weapons":[{"name":"Bone Club","string_id":"bfw_bone_club","scrap":"Bonedog Scraps","scrap_count":2,"bench":"Beakthing Armour Crafting Bench","skill":"weapon smithing","class":"club","cut_mult":0.15,"blunt_mult":0.85,"reach":20,"weight_kg":16,"value":120}]}' > "$TMP/27b/mods/fullname/records/x.json"
check_two 27a 1 '^FAIL emptyname:.*weapons\[0\]: missing or empty '\''name'\''$' 27b 0 '^OK$'

# 28. a whitespace-only string_id counts as empty -> FAIL
fixture 28 wsstringid
mkdir -p "$TMP/28/mods/wsstringid/records"
printf '{"weapons":[{"name":"Bone Club","string_id":"   ","scrap":"Bonedog Scraps","scrap_count":2,"bench":"Beakthing Armour Crafting Bench","skill":"weapon smithing","class":"club","cut_mult":0.15,"blunt_mult":0.85,"reach":20,"weight_kg":16,"value":120}]}' > "$TMP/28/mods/wsstringid/records/x.json"
run_validate 28
check 28 1 '^FAIL wsstringid:.*weapons\[0\]: missing or empty '\''string_id'\''$'

# 29a/29b. scrap_count must be an integer >= 1: 0 FAILs, and JSON true is not an integer
# even though Python's isinstance(True, int) is True, so the validator rejects bools
fixture 29a zerocount
mkdir -p "$TMP/29a/mods/zerocount/records"
printf '{"weapons":[{"name":"Bone Club","string_id":"bfw_bone_club","scrap":"Bonedog Scraps","scrap_count":0,"bench":"Beakthing Armour Crafting Bench","skill":"weapon smithing","class":"club","cut_mult":0.15,"blunt_mult":0.85,"reach":20,"weight_kg":16,"value":120}]}' > "$TMP/29a/mods/zerocount/records/x.json"
fixture 29b boolcount
mkdir -p "$TMP/29b/mods/boolcount/records"
printf '{"weapons":[{"name":"Bone Club","string_id":"bfw_bone_club","scrap":"Bonedog Scraps","scrap_count":true,"bench":"Beakthing Armour Crafting Bench","skill":"weapon smithing","class":"club","cut_mult":0.15,"blunt_mult":0.85,"reach":20,"weight_kg":16,"value":120}]}' > "$TMP/29b/mods/boolcount/records/x.json"
check_two 29a 1 '^FAIL zerocount:.*weapons\[0\]: '\''scrap_count'\'' must be an integer >= 1$' 29b 1 '^FAIL boolcount:.*weapons\[0\]: '\''scrap_count'\'' must be an integer >= 1$'

# 30. a weapon record missing the craft-cost field scrap -> FAIL
fixture 30 noscrap
mkdir -p "$TMP/30/mods/noscrap/records"
printf '{"weapons":[{"name":"Bone Club","string_id":"bfw_bone_club","scrap_count":2,"bench":"Beakthing Armour Crafting Bench","skill":"weapon smithing","class":"club","cut_mult":0.15,"blunt_mult":0.85,"reach":20,"weight_kg":16,"value":120}]}' > "$TMP/30/mods/noscrap/records/x.json"
run_validate 30
check 30 1 '^FAIL noscrap:.*weapons\[0\]: missing or empty '\''scrap'\''$'

# 31. a damage stat given as a string is not a number -> FAIL
fixture 31 strcutmult
mkdir -p "$TMP/31/mods/strcutmult/records"
printf '{"weapons":[{"name":"Bone Club","string_id":"bfw_bone_club","scrap":"Bonedog Scraps","scrap_count":2,"bench":"Beakthing Armour Crafting Bench","skill":"weapon smithing","class":"club","cut_mult":"0.1","blunt_mult":0.85,"reach":20,"weight_kg":16,"value":120}]}' > "$TMP/31/mods/strcutmult/records/x.json"
run_validate 31
check 31 1 '^FAIL strcutmult:.*weapons\[0\]: missing or non-numeric '\''cut_mult'\''$'

# 32a/32b. a non-weapons record array only needs name and string_id and is OK, while a
# records file whose only array is empty has nothing to validate -> FAIL
fixture 32a benchesonly
mkdir -p "$TMP/32a/mods/benchesonly/records"
printf '{"benches":[{"name":"Beakthing Bench","string_id":"bfw_bench"}]}' > "$TMP/32a/mods/benchesonly/records/x.json"
fixture 32b emptyweapons
mkdir -p "$TMP/32b/mods/emptyweapons/records"
printf '{"weapons":[]}' > "$TMP/32b/mods/emptyweapons/records/x.json"
check_two 32a 0 '^OK$' 32b 1 '^FAIL emptyweapons:.*no non-empty array of record objects$'

# ---- cases 33-36: scripts/test.sh, the harness CI runs ----
# Guard: test.sh runs this file, so every test.sh below is invoked with
# KENSHIMOD_NO_SELFTEST=1, which makes this file skip these cases and stop the recursion.
if [ "${KENSHIMOD_NO_SELFTEST:-0}" != "1" ]; then
  run_test_sh() { OUT=$(cd "${2:-$TMP/$1}" && KENSHIMOD_NO_SELFTEST=1 bash "$TMP/$1/scripts/test.sh"); CODE=$?; }

  # 33. a clean repo copy run from OUTSIDE the repo root still runs all four checks
  repo_copy 33; run_test_sh 33 /tmp; check 33 0 '^4 checks, 4 green$'

  # 34a/34b. one bad settings line: validate.sh is RED, the other three still run, exit 1
  repo_copy 34
  mkdir -p "$TMP/34/mods/broken"
  printf '' > "$TMP/34/mods/broken/broken.mod"
  printf 'KEY=value # inline comment\n' > "$TMP/34/mods/broken/broken_settings.txt"
  run_test_sh 34
  check 34a 1 '^4 checks, 3 green$'
  check 34b 1 '^FAILED: ./scripts/validate\.sh$'

  # 35. a check script that is missing is reported RED, not silently skipped
  repo_copy 35; rm "$TMP/35/scripts/test-records.py"; run_test_sh 35
  check 35 1 '^RED ./scripts/test-records\.py'

  # 36. nothing in scripts/ escapes the harness: test.sh runs every check script it holds
  missing=""
  for f in "$SCRIPT_DIR"/*.sh "$SCRIPT_DIR"/*.py; do
    s=$(basename "$f"); [ "$s" = "test.sh" ] && continue
    grep -q "run_check ./scripts/$s" "$SCRIPT_DIR/test.sh" || missing="$missing $s"
  done
  if [ -z "$missing" ]; then echo "PASS 36"; pass=$((pass + 1))
  else echo "FAIL 36: test.sh never runs:$missing"; fail=$((fail + 1)); fi
fi

# 37. an unterminated string literal is a syntax error, not a keyword imbalance
fixture 37 unterminatedstring
mkdir -p "$TMP/37/mods/unterminatedstring/scripts/init"
printf 'local s = "an end here\n' > "$TMP/37/mods/unterminatedstring/scripts/init/x.lua"
run_validate 37
check 37 1 '^FAIL unterminatedstring: mods/unterminatedstring/scripts/init/x\.lua unfinished string literal at line 1$'

# 38a/38b. an unclosed --[[ long comment FAILs; the same text with the closing ]] is OK (false-positive guard)
fixture 38a unclosedlongcomment
mkdir -p "$TMP/38a/mods/unclosedlongcomment/scripts/init"
printf -- '--[[ never closed, and an end here\n' > "$TMP/38a/mods/unclosedlongcomment/scripts/init/x.lua"
fixture 38b closedlongcomment
mkdir -p "$TMP/38b/mods/closedlongcomment/scripts/init"
printf -- '--[[ never closed, and an end here ]]\n' > "$TMP/38b/mods/closedlongcomment/scripts/init/x.lua"
check_two 38a 1 '^FAIL unclosedlongcomment: mods/unclosedlongcomment/scripts/init/x\.lua unfinished long comment at line 1$' 38b 0 '^OK$'

# 39. an unterminated [=[ long string
fixture 39 unterminatedlongstring
mkdir -p "$TMP/39/mods/unterminatedlongstring/scripts/init"
printf 'local s = [=[ open\nprint(1)\n' > "$TMP/39/mods/unterminatedlongstring/scripts/init/x.lua"
run_validate 39
check 39 1 '^FAIL unterminatedlongstring: mods/unterminatedlongstring/scripts/init/x\.lua unfinished long string at line 1$'

# 40a/40b. a level-0 long string [[ ... ]] is stripped like a level-1 one; the same file
# with the closing ]] removed FAILs as an unfinished long string instead of a keyword imbalance
fixture 40a level0longstring
mkdir -p "$TMP/40a/mods/level0longstring/scripts/init"
printf 'local s = [[ an end here\nstill in the string ]]
print(s)
' > "$TMP/40a/mods/level0longstring/scripts/init/x.lua"
fixture 40b level0longstringunclosed
mkdir -p "$TMP/40b/mods/level0longstringunclosed/scripts/init"
printf 'local s = [[ an end here\nprint(1)
' > "$TMP/40b/mods/level0longstringunclosed/scripts/init/x.lua"
check_two 40a 0 '^OK$' 40b 1 '^FAIL level0longstringunclosed: mods/level0longstringunclosed/scripts/init/x\.lua unfinished long string at line 1$'

# 41a/41b. a raw newline inside a short string FAILs (Lua 5.1 rejects it, and the old regex
# tolerated it); the backslash-newline escape inside a short string is legal and must still pass
fixture 41a rawnewlineinstring
mkdir -p "$TMP/41a/mods/rawnewlineinstring/scripts/init"
printf 'local s = "a\nb"\n' > "$TMP/41a/mods/rawnewlineinstring/scripts/init/x.lua"
fixture 41b escapednewlineinstring
mkdir -p "$TMP/41b/mods/escapednewlineinstring/scripts/init"
printf 'local s = "a\\\nb"\n' > "$TMP/41b/mods/escapednewlineinstring/scripts/init/x.lua"
check_two 41a 1 '^FAIL rawnewlineinstring: mods/rawnewlineinstring/scripts/init/x\.lua unfinished string literal at line 1$' 41b 0 '^OK$'

# ---- cases 42-43: scripts/test-records.py resolves bench meshes against the game install
# and the Steam Workshop download of BBGoatsBeastforge (Workshop id 3282759164) ----
REAL_WORKSHOP=/home/morenoschuenemann/.local/share/Steam/steamapps/workshop/content/233860/3282759164
WORKSHOP_MESHES="$TMP/42/workshop/3282759164/Buildings/Meshes"

# 42. a bench mesh that lives in the Workshop download but does not exist there -> FAIL naming it
repo_copy 42
mkdir -p "$WORKSHOP_MESHES"
for m in Beakbench.mesh Bonedogtable.mesh LeviathanBench.mesh Skimmerbench.mesh Turtable.mesh; do
  cp "$REAL_WORKSHOP/Buildings/Meshes/$m" "$WORKSHOP_MESHES/$m" 2>/dev/null || printf 'placeholder mesh\n' > "$WORKSHOP_MESHES/$m"
done
sed -i 's/Garrutable\.mesh/DoesNotExistTable.mesh/' "$TMP/42/mods/beastforge-weaponry/records/benches.json"
RUNNER=run_records
run_records 42 KENSHI_WORKSHOP_DIR="$TMP/42/workshop"
check 42 1 '^FAIL$' 'DoesNotExistTable\.mesh'

# 43a/43b. the real records pass with default roots (no false positive from the Workshop paths),
# and with neither root present the mesh check is skipped silently, which is what CI sees.
repo_copy 43a
repo_copy 43b
check_two 43a 0 '^OK: 8 weapons, 12 benches, 13 settings$' 43b 0 '^OK: 8 weapons, 12 benches, 13 settings$' KENSHI_GAME_DIR=/nonexistent KENSHI_WORKSHOP_DIR=/nonexistent

# ---- cases 44-45: validate.sh requires an AGENTS.md brief in every mod dir (AGENTS.md rule 3) ----
# 44. records only, no brief at all -> FAIL naming the missing brief
mkdir -p "$TMP/44/mods/nobrief/records"
printf '{"weapons":[{"name":"Test blade","string_id":"test_blade","scrap":"iron","bench":"Beakbench","skill":"Smithing","scrap_count":2,"cut_mult":1.2,"blunt_mult":0.5,"reach":1.5,"weight_kg":3,"value":100}]}' > "$TMP/44/mods/nobrief/records/weapons.json"
run_validate 44
check 44 1 '^FAIL nobrief: missing a non-empty AGENTS.md brief \(AGENTS.md rule 3\)$'

# 45a/45b. a one-line brief passes; a zero-byte AGENTS.md is not a brief
fixture 45a withbrief
printf 'A fixture mod with a brief.\n' > "$TMP/45a/mods/withbrief/AGENTS.md"
mkdir -p "$TMP/45a/mods/withbrief/records"
printf '{"weapons":[{"name":"Test blade","string_id":"test_blade","scrap":"iron","bench":"Beakbench","skill":"Smithing","scrap_count":2,"cut_mult":1.2,"blunt_mult":0.5,"reach":1.5,"weight_kg":3,"value":100}]}' > "$TMP/45a/mods/withbrief/records/weapons.json"
mkdir -p "$TMP/45b/mods/emptybrief/records"
printf '{"weapons":[{"name":"Test blade","string_id":"test_blade","scrap":"iron","bench":"Beakbench","skill":"Smithing","scrap_count":2,"cut_mult":1.2,"blunt_mult":0.5,"reach":1.5,"weight_kg":3,"value":100}]}' > "$TMP/45b/mods/emptybrief/records/weapons.json"
: > "$TMP/45b/mods/emptybrief/AGENTS.md"
RUNNER=run_validate
check_two 45a 0 '^OK$' 45b 1 '^FAIL emptybrief: missing a non-empty AGENTS.md brief \(AGENTS.md rule 3\)$'

# ---- cases 46-53: scripts/test-records.py's record-consistency rules ----
# Each case mutates one field in its own copy of this repo's mods/, and overrides both Kenshi
# roots with /nonexistent (as 43b does) so the mesh check is skipped on a machine with no game.
RUNNER=run_records
NO_KENSHI=(KENSHI_GAME_DIR=/nonexistent KENSHI_WORKSHOP_DIR=/nonexistent)
SETTINGS=mods/beastforge-weaponry/beastforge-weaponry_settings.txt

# 46. a quoted settings value is fine: the reader strips the quotes, so DAMAGE_SCALE = "1.50"
# still parses as 1.50 and stays inside the 0.5-2.0 range (the grammar question left open in
# docs/plans/settings-grammar-consistency.md)
repo_copy 46
sed -i 's/^DAMAGE_SCALE=1.00/DAMAGE_SCALE = "1.50"/' "$TMP/46/$SETTINGS"
run_records 46 "${NO_KENSHI[@]}"
check 46 0 '^OK: 8 weapons, 12 benches, 13 settings$'

# 47. the settings file no longer defines LOG_FILE, but the init script reads it -> key drift
repo_copy 47
sed -i '/^LOG_FILE=/d' "$TMP/47/$SETTINGS"
run_records 47 "${NO_KENSHI[@]}"
check 47 1 'reads LOG_FILE, which the settings file does not define'

# 48. a tunable nobody reads -> FAIL
repo_copy 48
printf 'FOO_FLAG=1\n' >> "$TMP/48/$SETTINGS"
run_records 48 "${NO_KENSHI[@]}"
check 48 1 'settings key FOO_FLAG is never read by'

# 49. a numeric tunable outside its clamp range -> FAIL
repo_copy 49
sed -i 's/^MIN_SMITHING_SKILL=10/MIN_SMITHING_SKILL=120/' "$TMP/49/$SETTINGS"
run_records 49 "${NO_KENSHI[@]}"
check 49 1 'MIN_SMITHING_SKILL=120 outside 0-80'

# 50a/50b. two weapons sharing a string_id FAILs; the shipped records are unique
repo_copy 50a
sed -i 's/"string_id": "bfw_bone_club"/"string_id": "bfw_bone_spear"/' "$TMP/50a/mods/beastforge-weaponry/records/weapons.json"
repo_copy 50b
check_two 50a 1 'missing or duplicate string_id' 50b 0 '^OK: 8 weapons, 12 benches, 13 settings$' "${NO_KENSHI[@]}"

# 51. a weapon's bench does not exist in records/benches.json -> FAIL
repo_copy 51
sed -i 's/Bonedog Armour Crafting Bench/Bogus Bench/' "$TMP/51/mods/beastforge-weaponry/records/weapons.json"
run_records 51 "${NO_KENSHI[@]}"
check 51 1 'some weapon points at a bench that is not in records/benches\.json'

# 52. a bench build cost entry with a zero count -> FAIL (only the first cost line is touched)
repo_copy 52
sed -i '0,/"item": "Steel Bars", "count": 5/s/"count": 5/"count": 0/' "$TMP/52/mods/beastforge-weaponry/records/benches.json"
run_records 52 "${NO_KENSHI[@]}"
check 52 1 'build cost has an empty or zero entry'

# 53a/53b. a weapon crafted on another animal's bench FAILs; the shipped pairing is correct.
# Red before 0.13: Bone Club on the Beakthing bench printed OK, exit 0.
repo_copy 53a
sed -i '/"name": "Bone Club"/,/}/s/"bench": "Bonedog Armour Crafting Bench"/"bench": "Beakthing Armour Crafting Bench"/' "$TMP/53a/mods/beastforge-weaponry/records/weapons.json"
repo_copy 53b
check_two 53a 1 'Bone Club: animal bone dog benches at Beakthing Armour Crafting Bench, expected Bonedog Armour Crafting Bench' 53b 0 '^OK: 8 weapons, 12 benches, 13 settings$' "${NO_KENSHI[@]}"

# 54. a weapon made from another animal's scrap FAILs, naming the weapon, the animal and both
# scrap items (53 only pins the bench half of the animal pairing).
repo_copy 54
sed -i '/"name": "Bone Club"/,/}/s/"scrap": "Bonedog Scraps"/"scrap": "Beakthing Scraps"/' "$TMP/54/mods/beastforge-weaponry/records/weapons.json"
run_records 54 "${NO_KENSHI[@]}"
check 54 1 'Bone Club: animal bone dog uses Beakthing Scraps, expected Bonedog Scraps'

# 55. renaming an animal's standalone fallback bench leaves 12 benches, so only the fallback
# lookup can catch it: the message names the bench and the animal that lost it.
repo_copy 55
sed -i 's/"name": "Turtle Weapon Crafting Bench"/"name": "Turtle Workshop Bench"/' "$TMP/55/mods/beastforge-weaponry/records/benches.json"
run_records 55 "${NO_KENSHI[@]}"
check 55 1 'no standalone fallback bench Turtle Weapon Crafting Bench for swamp turtle'

echo "-----"
echo "$pass passed, $fail failed"
[ "$fail" -eq 0 ]
