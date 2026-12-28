#!/usr/bin/env bash
# Structure check for every mods/<name>/ directory. Dependencies: bash, coreutils, python3.
set -u
# nullglob makes mods/*/ expand to nothing when no mod directory exists, instead of
# iterating the literal pattern and FAILing on a mod called '*'.
shopt -s nullglob
fail=0
for dir in mods/*/; do
  name=$(basename "$dir")
  if [ "$name" = "scripts" ]; then continue; fi

  if ! find "$dir" -name '*.mod' -o -path '*/scripts/init/*.lua' -o -path '*/records/*.json' | grep -q .; then
    echo "FAIL $name: needs a .mod file, scripts/init/*.lua or records/*.json"; fail=1
  fi

  # settings files anywhere under the mod dir, not just at its root. A line is blank, a
  # whole-line # comment, or KEY = value, and the value may not contain '#' - the in-game
  # reader takes everything after '=' as the value, so an inline comment is unparsable.
  while IFS= read -r f; do
    if grep -vE '^[[:space:]]*(#.*|[A-Za-z0-9_]+[[:space:]]*=[[:space:]]*[^#]*)$|^[[:space:]]*$' "$f" >/dev/null; then
      echo "FAIL $name: $f has lines that are not KEY=value or # comments"; fail=1
    fi
  done < <(find "$dir" -name '*settings*.txt')

  # Lua block balance: openers are function|if|for|while|do, where a for/while and the
  # do it belongs to count as ONE opener. elseif is not an opener; repeat...until needs
  # no end but repeat and until must pair up. Comments and string literals are stripped
  # first, so keywords inside them do not count. Stripping happens in ONE left-to-right
  # pass, in the order a Lua lexer reads, so a -- inside a string is not a line comment
  # and a `do` in a multi-line for header still belongs to that for (a stack pairs each
  # do with the innermost open for/while rather than a single flag).
  # shortcut: regex stripping still miscounts a file with an unbalanced quote (the open
  # quote swallows the rest of the file) and does not know --[==[ ... ]==] comments - the
  # upgrade path is a real Lua lexer (e.g. lupa or a tokenising parser) instead of regex.
  while IFS= read -r lua; do
    err=$(python3 - "$lua" <<'PY'
import re, sys

src = open(sys.argv[1], encoding="utf-8", errors="replace").read()
SKIP = re.compile(r"--\[\[.*?\]\]|--[^\n]*|\[\[.*?\]\]|\"(?:\\.|[^\"\\])*\"|'(?:\\.|[^'\\])*'", re.S)
code, pos = [], 0
for m in SKIP.finditer(src):
    code.append(src[pos:m.start()])
    pos = m.end()
code.append(src[pos:])
code = "".join(code)

stack = []   # open blocks; a for/while is marked once its do has been seen
opens = ends = 0
for tok in re.findall(r"\b(function|if|elseif|for|while|do|end)\b", code):
    if tok in ("function", "if"):
        stack.append("block")
        opens += 1
    elif tok in ("for", "while"):
        stack.append(["loop", False])
        opens += 1
    elif tok == "do":
        if stack and isinstance(stack[-1], list) and not stack[-1][1]:
            stack[-1][1] = True   # this do closes the for/while header, not a new block
        else:
            stack.append("block")
            opens += 1
    elif tok == "end":
        ends += 1
        if stack:
            stack.pop()
    # elseif: neither an opener nor a closer

repeat = len(re.findall(r"\brepeat\b", code))
until = len(re.findall(r"\buntil\b", code))

if opens != ends:
    print("block keywords unbalanced (opens=%d ends=%d)" % (opens, ends))
if repeat != until:
    print("repeat/until unbalanced (repeat=%d until=%d)" % (repeat, until))
PY
)
    if [ -n "$err" ]; then
      echo "FAIL $name: $lua $err"; fail=1
    fi
  done < <(find "$dir" -name '*.lua' -size +0)

  # records/*.json: must parse, hold at least one non-empty array of record objects, and
  # every record must have a non-empty name and string_id; a "weapons" array additionally
  # requires the craft-cost and damage-stat fields (docs/plans/...-validator.md schema).
  while IFS= read -r rec; do
    err=$(python3 - "$rec" <<'PY'
import json, sys

path = sys.argv[1]
try:
    with open(path) as fh:
        data = json.load(fh)
except Exception as exc:
    print("invalid JSON: %s" % exc); sys.exit(1)

if not isinstance(data, dict):
    print("top level must be an object of record arrays"); sys.exit(1)

arrays = [(key, arr) for key, arr in data.items() if isinstance(arr, list) and arr]
if not arrays:
    print("no non-empty array of record objects"); sys.exit(1)

for key, arr in arrays:
    for i, rec in enumerate(arr):
        if not isinstance(rec, dict):
            print("%s[%d] is not a record object" % (key, i)); sys.exit(1)
        for field in ("name", "string_id"):
            v = rec.get(field)
            if not isinstance(v, str) or not v.strip():
                print("%s[%d]: missing or empty '%s'" % (key, i, field)); sys.exit(1)
        if key == "weapons":
            for field in ("scrap", "bench", "skill"):
                v = rec.get(field)
                if not isinstance(v, str) or not v.strip():
                    print("%s[%d]: missing or empty '%s'" % (key, i, field)); sys.exit(1)
            count = rec.get("scrap_count")
            if isinstance(count, bool) or not isinstance(count, int) or count < 1:
                print("%s[%d]: 'scrap_count' must be an integer >= 1" % (key, i)); sys.exit(1)
            for field in ("cut_mult", "blunt_mult", "reach", "weight_kg", "value"):
                v = rec.get(field)
                if isinstance(v, bool) or not isinstance(v, (int, float)):
                    print("%s[%d]: missing or non-numeric '%s'" % (key, i, field)); sys.exit(1)
PY
)
    if [ -n "$err" ]; then
      echo "FAIL $name: $rec: $err"; fail=1
    fi
  done < <(find "$dir" -path '*/records/*.json')
done

if [ "$fail" -eq 0 ]; then echo "OK"; fi
exit $fail
