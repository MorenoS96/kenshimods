#!/usr/bin/env bash
# Does validate.sh enforce the settings-file rule from AGENTS.md?
# A settings file may contain KEY=value lines, # comments and blank lines;
# anything else must be rejected. Fixture-based, so it touches nothing in mods/.
set -u
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cp scripts/validate.sh "$tmp/validate.sh"
mkdir -p "$tmp/mods/good-mod/records" "$tmp/mods/bad-mod/records"
echo '{}' > "$tmp/mods/good-mod/records/items.json"
echo '{}' > "$tmp/mods/bad-mod/records/items.json"

cat > "$tmp/mods/good-mod/good_settings.txt" <<'EOF'
# a comment with words after the hash
KEY=1

  # indented comment
FOO=bar baz
EOF

out=$(cd "$tmp" && ./validate.sh)
if [ "$out" != "OK" ]; then
  echo "FAIL test-validate: comments/blank lines rejected -> $out"
  exit 1
fi

echo 'oops this is not a setting' >> "$tmp/mods/good-mod/good_settings.txt"
out=$(cd "$tmp" && ./validate.sh)
if [ "$out" = "OK" ]; then
  echo "FAIL test-validate: a non KEY=value line passed the check"
  exit 1
fi

echo "OK: settings rule enforced (comments accepted, junk rejected)"
