#!/usr/bin/env bash
# Structure check for every mods/<name>/ directory. No dependencies.
set -u
fail=0
for dir in mods/*/; do
  name=$(basename "$dir")
  if [ "$name" = "scripts" ]; then continue; fi

  if ! find "$dir" -name '*.mod' -o -path '*/scripts/init/*.lua' -o -path '*/records/*.json' | grep -q .; then
    echo "FAIL $name: needs a .mod file, scripts/init/*.lua or records/*.json"; fail=1
  fi

  for f in "$dir"*settings*.txt; do
    [ -f "$f" ] || continue
    if grep -vE '^[[:space:]]*(#.*|[A-Za-z0-9_]+=.*)$|^[[:space:]]*$' "$f" >/dev/null; then
      echo "FAIL $name: $f has lines that are not KEY=value or # comments"; fail=1
    fi
  done

  while IFS= read -r lua; do
    opens=$(grep -oE '\b(function|then|do)\b' "$lua" | wc -l)
    ends=$(grep -oE '\bend\b' "$lua" | wc -l)
    if [ "$opens" -ne "$ends" ]; then
      echo "FAIL $name: $lua block keywords unbalanced (opens=$opens ends=$ends)"; fail=1
    fi
  done < <(find "$dir" -name '*.lua' -size +0)
done

if [ "$fail" -eq 0 ]; then echo "OK"; fi
exit $fail
