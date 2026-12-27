#!/usr/bin/env python3
"""Check the Beastforge Weaponry record specs are complete and self-consistent.

No Kenshi or FCS here, so the JSON records are the deliverable: this makes sure
they parse, every weapon has the stats an FCS item record needs, the scrap costs
match the seed, and the benches reference weapons that actually exist.

Run: ./scripts/test-records.py
"""
import json
import re
import sys

MOD = "mods/beastforge-weaponry"
SEED_SCRAPS = {
    "Bone Club": ("bone scraps", 2),
    "Bone Spear": ("bone scraps", 3),
    "Beak Bone Axe": ("thick bone scraps", 3),
    "Tusk Hammer": ("tusk scraps", 4),
    "Chitin Dagger": ("chitin scraps", 2),
    "Chitin Javelin": ("chitin scraps", 4),
    "Shell Mace": ("shell scraps", 3),
    "Leviathan Greatsword": ("leviathan bone", 8),
}
REQUIRED_WEAPON_FIELDS = (
    "name", "string_id", "animal", "scrap", "scrap_count", "tier", "bench",
    "smithing_skill_required", "weapon_class", "damage", "durability_hp",
    "weight_kg", "reach", "value",
)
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
    for field in REQUIRED_WEAPON_FIELDS:
        check(field in w, f"{name}: missing {field}")
    if "scrap_count" in w:
        scrap, count = SEED_SCRAPS.get(name, (None, None))
        check(w["scrap"] == scrap and w["scrap_count"] == count,
              f"{name}: scrap cost {w.get('scrap')}x{w.get('scrap_count')} != seed {scrap}x{count}")
    check(w.get("string_id") and w["string_id"] not in ids, f"missing or duplicate string_id {w.get('string_id')}")
    ids.add(w.get("string_id"))
    dmg = w.get("damage", {})
    for key in ("cut_mult", "blunt_mult", "bleed_mult"):
        check(key in dmg and 0.0 <= dmg[key] <= 2.0, f"{name}: {key} missing or out of 0-2 range")
    check(1 <= w.get("weight_kg", 0) <= 20, f"{name}: weight {w.get('weight_kg')} kg not a realistic weapon weight")
    check(w.get("durability_hp", 0) > 0, f"{name}: durability must be positive")
    check(0 <= w.get("smithing_skill_required", -1) <= 80, f"{name}: smithing skill requirement out of 0-80")
    check(10 <= w.get("reach", 0) <= 35, f"{name}: reach {w.get('reach')} looks wrong")
    check(w.get("value", 0) > 0, f"{name}: value must be positive")
    # Kenshi combat-speed threshold: strength needed = max(weight, 40 * blunt mult)
    if "strength_required" in w:
        expected = max(w["weight_kg"], round(40 * dmg.get("blunt_mult", 0)))
        check(abs(w["strength_required"] - expected) <= 2,
              f"{name}: strength_required {w['strength_required']} != max(weight, 40*blunt) = {expected}")

tiers = {w["name"]: w.get("smithing_skill_required", -1) for w in weapons}
check(tiers["Leviathan Greatsword"] == max(tiers.values()),
      "leviathan greatsword should be the highest-skill (end-game) recipe")
animals = {w["animal"] for w in weapons}
check(animals == {"bone dog", "beak thing", "garru", "skimmer", "swamp turtle", "leviathan"},
      f"unexpected animals: {animals}")

with open(f"{MOD}/records/benches.json") as f:
    benches = json.load(f)["benches"]

check(len(benches) == 6, f"expected one bench per animal, got {len(benches)}")
bench_animals = set()
for b in benches:
    for field in ("name", "string_id", "animal", "scrap", "smithing_skill_required", "crafts"):
        check(field in b, f"bench {b.get('name', '?')}: missing {field}")
    bench_animals.add(b["animal"])
    for craft in b["crafts"]:
        check(craft in ids, f"bench {b['name']}: crafts unknown weapon {craft}")
    check(b.get("standalone_only", {}).get("materials_cost"), f"bench {b['name']}: no build cost")
    place = b.get("standalone_only", {}).get("placeable", [])
    check("interior" in place and "exterior" in place, f"bench {b['name']}: must be placeable indoors and outdoors")
check(bench_animals == animals, "bench animals do not match weapon animals")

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
check(settings.get("STANDALONE_MODE") in ("0", "1"), "STANDALONE_MODE must be 0 or 1")

if errors:
    print("FAIL")
    for e in errors:
        print("  " + e)
    sys.exit(1)
print(f"OK: {len(weapons)} weapons, {len(benches)} benches, {len(settings)} settings")
