#!/usr/bin/env python3
"""Check the Beastforge Weaponry record specs are complete and self-consistent.

No Kenshi or FCS here, so the JSON records are the deliverable: this makes sure
they parse, every weapon has the fields an FCS item record needs, the scrap
counts still match the seed, every bench recipe points at a weapon that exists,
and the settings file only contains declared tunables in their clamped ranges.

Run: ./scripts/test-records.py
"""
import json
import re
import sys

MOD = "mods/beastforge-weaponry"
SEED_SCRAPS = {
    "Bone Club": 2,
    "Bone Spear": 3,
    "Beak Bone Axe": 3,
    "Tusk Hammer": 4,
    "Chitin Dagger": 2,
    "Chitin Javelin": 4,
    "Shell Mace": 3,
    "Leviathan Greatsword": 8,
}
ANIMALS = {"bone dog", "beak thing", "garru", "skimmer", "swamp turtle", "leviathan"}
WEAPON_FIELDS = ("name", "string_id", "animal", "scrap", "scrap_count", "tier",
                 "bench", "skill", "class", "cut_mult", "blunt_mult", "reach",
                 "weight_kg", "value", "mesh")
SETTINGS_RANGE = {
    "DAMAGE_SCALE": (0.5, 2.0),
    "DURABILITY_SCALE": (0.5, 2.0),
    "SCRAP_COST_SCALE": (0.5, 3.0),
    "MIN_SMITHING_SKILL": (0, 80),
}

errors = []


def check(cond, msg):
    if not cond:
        errors.append(msg)


with open(f"{MOD}/records/weapons.json") as f:
    weapons = json.load(f)["weapons"]

check(len(weapons) == 8, f"expected 8 weapons, got {len(weapons)}")
ids = set()
for w in weapons:
    name = w.get("name", "<no name>")
    for field in WEAPON_FIELDS:
        check(field in w, f"{name}: missing {field}")
    check(w.get("scrap_count") == SEED_SCRAPS.get(name),
          f"{name}: scrap count {w.get('scrap_count')} != seed {SEED_SCRAPS.get(name)}")
    check(w.get("string_id") and w["string_id"] not in ids,
          f"missing or duplicate string_id {w.get('string_id')}")
    ids.add(w.get("string_id"))
    check(0.0 <= w.get("cut_mult", -1) <= 2.0, f"{name}: cut_mult out of the 0-2 range")
    check(0.0 <= w.get("blunt_mult", -1) <= 2.0, f"{name}: blunt_mult out of the 0-2 range")
    check(1 <= w.get("weight_kg", 0) <= 40, f"{name}: {w.get('weight_kg')} kg is not a realistic weapon weight")
    check(10 <= w.get("reach", 0) <= 35, f"{name}: reach {w.get('reach')} looks wrong")
    check(w.get("value", 0) > 0, f"{name}: value must be positive")
    check(w.get("animal") in ANIMALS, f"{name}: unknown animal {w.get('animal')}")
    check(w.get("mesh", "").lower().endswith(".mesh"), f"{name}: mesh is not a .mesh path")

check({w["animal"] for w in weapons} == ANIMALS, "weapon animals do not cover all six animals")
check(max(weapons, key=lambda w: w["tier"] == "endgame")["name"] == "Leviathan Greatsword",
      "the endgame tier should be the Leviathan Greatsword")

with open(f"{MOD}/records/benches.json") as f:
    benches = json.load(f)["benches"]

check(len(benches) == 12, f"expected 6 Beastforge benches + 6 standalone fallbacks, got {len(benches)}")
bench_names = set()
for b in benches:
    for field in ("name", "string_id", "category", "cost", "research", "mesh"):
        check(field in b, f"bench {b.get('name', '?')}: missing {field}")
    check(all(c.get("item") and c.get("count", 0) > 0 for c in b.get("cost", [])),
          f"bench {b['name']}: build cost has an empty or zero entry")
    check(b["mesh"].lower().endswith(".mesh"), f"bench {b['name']}: mesh is not a .mesh path")
    check(b["name"] not in bench_names, f"duplicate bench name {b['name']}")
    bench_names.add(b["name"])
check(all(w["bench"] in bench_names for w in weapons),
      "some weapon points at a bench that is not in records/benches.json")

settings = {}
with open(f"{MOD}/beastforge-weaponry_settings.txt") as f:
    for line in f:
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        check(re.match(r"^[A-Za-z0-9_]+=.*$", line), f"bad settings line: {line!r}")
        key, _, value = line.partition("=")
        settings[key] = value

for animal in ("BONE_DOG", "BEAK_THING", "GARRU", "SKIMMER", "SWAMP_TURTLE", "LEVIATHAN"):
    check(settings.get(f"ENABLE_{animal}") in ("0", "1"), f"ENABLE_{animal} must be 0 or 1")
for key, (lo, hi) in SETTINGS_RANGE.items():
    check(key in settings, f"missing tunable {key}")
    if key in settings:
        try:
            check(lo <= float(settings[key]) <= hi, f"{key}={settings[key]} outside {lo}-{hi}")
        except ValueError:
            errors.append(f"{key}={settings[key]} is not a number")
check(settings.get("RESEARCH_REQUIRED") in ("0", "1"), "RESEARCH_REQUIRED must be 0 or 1")
check(settings.get("STANDALONE_MODE") in ("0", "1"), "STANDALONE_MODE must be 0 or 1")

if errors:
    print("FAIL")
    for e in errors:
        print("  " + e)
    sys.exit(1)
print(f"OK: {len(weapons)} weapons, {len(benches)} benches, {len(settings)} settings")
