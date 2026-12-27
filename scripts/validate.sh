#!/usr/bin/env bash
# Structure check for every mods/<name>/ directory. Dependencies: bash, coreutils, python3.
set -u
fail=0
for dir in mods/*/; do
  name=$(basename "$dir")
  if [ "$name" = "scripts" ]; then continue; fi

  if ! find "$dir" -name '*.mod' -o -path '*/scripts/init/*.lua' -o -path '*/records/*.json' | grep -q .; then
    echo "FAIL $name: needs a .mod file, scripts/init/*.lua or records/*.json"; fail=1
  fi

  # settings files anywhere under the mod dir, not just at its root
  while IFS= read -r f; do
    if grep -vE '^[[:space:]]*(#.*|[A-Za-z0-9_]+[[:space:]]*=[[:space:]]*.*)$|^[[:space:]]*$' "$f" >/dev/null; then
      echo "FAIL $name: $f has lines that are not KEY=value or # comments"; fail=1
    fi
  done < <(find "$dir" -name '*settings*.txt')

  # Lua block balance: openers are function|if|for|while|do, where a for/while and the
  # do it belongs to count as ONE opener. elseif is not an opener; repeat...until needs
  # no end. shortcut: strings and comments can still miscount ("end" inside a string) -
  # upgrade path is a real Lua tokenizer.
  while IFS= read -r lua; do
    opens=0 ends=0 pending_loop_do=0
    for tok in $(grep -oE '\b(function|if|elseif|for|while|do|end|repeat)\b' "$lua"); do
      case "$tok" in
        function|if) opens=$((opens + 1)) ;;
        for|while) opens=$((opens + 1)); pending_loop_do=1 ;;
        do) if [ "$pending_loop_do" -eq 1 ]; then pending_loop_do=0; else opens=$((opens + 1)); fi ;;
        end) ends=$((ends + 1)) ;;
      esac
    done
    if [ "$opens" -ne "$ends" ]; then
      echo "FAIL $name: $lua block keywords unbalanced (opens=$opens ends=$ends)"; fail=1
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
