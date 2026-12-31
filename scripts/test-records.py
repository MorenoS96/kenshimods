#!/usr/bin/env python3
"""Check the Beastforge Weaponry record specs are complete and self-consistent.

No Kenshi or FCS here, so the JSON records are the deliverable: this makes sure
they parse, every weapon has the fields an FCS item record needs, the scrap
counts still match the seed, each weapon's scrap item and bench belong to its animal (see
ANIMAL_RECORDS), every weapon's bench exists in records/benches.json and every animal has its
standalone fallback bench there,
the settings file only contains declared tunables in their clamped ranges, the
init Lua reads exactly the keys the settings file defines, and every weapon's
placeholder mesh and every standalone bench mesh is a real file in the installed
game, and the six armour bench meshes are found in the BBGoatsBeastforge Steam Workshop
download the mod depends on.

Run: ./scripts/test-records.py
"""
import json
import os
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
# Exact Beastforge names: <Token> Scraps, <Token> Armour Crafting Bench (the bench the
# weapons are crafted on when Beastforge is installed) and the mod's own standalone fallback
# bench. Note swamp turtle is "Turtle" in Beastforge's bench names.
ANIMAL_RECORDS = {
    "bone dog": ("Bonedog Scraps", "Bonedog Armour Crafting Bench", "Bonedog Weapon Crafting Bench"),
    "beak thing": ("Beakthing Scraps", "Beakthing Armour Crafting Bench", "Beakthing Weapon Crafting Bench"),
    "garru": ("Garru Scraps", "Garru Armour Crafting Bench", "Garru Weapon Crafting Bench"),
    "skimmer": ("Skimmer Scraps", "Skimmer Armour Crafting Bench", "Skimmer Weapon Crafting Bench"),
    "swamp turtle": ("Swamp Turtle Scraps", "Turtle Armour Crafting Bench", "Turtle Weapon Crafting Bench"),
    "leviathan": ("Leviathan Scraps", "Leviathan Armour Crafting Bench", "Leviathan Weapon Crafting Bench"),
}
WEAPON_FIELDS = ("name", "string_id", "animal", "scrap", "scrap_count", "tier",
                 "bench", "skill", "class", "cut_mult", "blunt_mult", "reach",
                 "weight_kg", "value", "mesh")
SETTINGS_RANGE = {
    "DAMAGE_SCALE": (0.5, 2.0),
    "DURABILITY_SCALE": (0.5, 2.0),
    "SCRAP_COST_SCALE": (0.5, 3.0),
    "MIN_SMITHING_SKILL": (0, 80),
}
GAME = os.environ.get("KENSHI_GAME_DIR", "/home/morenoschuenemann/.local/share/Steam/steamapps/common/Kenshi")
# BBGoatsBeastforge's meshes are not under the game's mods/ folder; they live in the Steam
# Workshop download, id 3282759164 (documented in AGENTS.md and mods/beastforge-weaponry/README.md)
WORKSHOP = os.environ.get("KENSHI_WORKSHOP_DIR",
                          "/home/morenoschuenemann/.local/share/Steam/steamapps/workshop/content/233860")
WORKSHOP_MODS = {"BBGoatsBeastforge": "3282759164"}
LUA = f"{MOD}/scripts/init/beastforge-weaponry.lua"

errors = []


def mesh_paths(mesh):
    """Where a record's mesh actually is: the game root, or, for a mods/<name>/ path of a
    Workshop mod, <WORKSHOP>/<id>/<rest>. A root that is not there yields no candidate."""
    path = os.path.normpath(mesh.replace("\\", "/"))
    parts = path.split("/")
    if os.path.isdir(GAME):
        yield os.path.join(GAME, path)
    if os.path.isdir(WORKSHOP) and len(parts) > 2 and parts[0] == "mods" and parts[1] in WORKSHOP_MODS:
        yield os.path.join(WORKSHOP, WORKSHOP_MODS[parts[1]], *parts[2:])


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
    check(w.get("animal") in ANIMAL_RECORDS, f"{name}: unknown animal {w.get('animal')}")
    scrap, bench, _ = ANIMAL_RECORDS.get(w.get("animal"), ("", "", ""))
    check(w.get("scrap") == scrap, f"{name}: animal {w.get('animal')} uses {w.get('scrap')}, expected {scrap}")
    check(w.get("bench") == bench, f"{name}: animal {w.get('animal')} benches at {w.get('bench')}, expected {bench}")
    check(w.get("mesh", "").lower().endswith(".mesh"), f"{name}: mesh is not a .mesh path")

check({w["animal"] for w in weapons} == set(ANIMAL_RECORDS), "weapon animals do not cover all six animals")
endgame = [w["name"] for w in weapons if w.get("tier") == "endgame"]
check(len(endgame) == 1 and endgame[0] == "Leviathan Greatsword",
      f"expected exactly one endgame weapon, the Leviathan Greatsword, got {endgame}")

# shortcut: the mesh check is skipped silently when neither the game install nor the
# Workshop download tree is present, so the test still passes on machines without Kenshi.
# Upgrade path: vendor the meshes in the mod folder and check them against
# mods/beastforge-weaponry/items/... instead.
if os.path.isdir(GAME) or os.path.isdir(WORKSHOP):
    for w in weapons:
        paths = list(mesh_paths(w["mesh"]))
        check(not paths or any(os.path.isfile(p) for p in paths),
              f"{w['name']}: placeholder mesh {w['mesh']} is not in the game install")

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
for animal, (_, _, fallback) in ANIMAL_RECORDS.items():
    check(fallback in bench_names, f"no standalone fallback bench {fallback} for {animal}")

if os.path.isdir(GAME) or os.path.isdir(WORKSHOP):
    for b in benches:
        paths = list(mesh_paths(b["mesh"]))
        check(not paths or any(os.path.isfile(p) for p in paths),
              f"bench {b['name']}: mesh {b['mesh']} is not in the game install or the Beastforge Workshop download")

settings = {}
with open(f"{MOD}/beastforge-weaponry_settings.txt") as f:
    for line in f:
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        check(re.match(r"^[A-Za-z0-9_]+\s*=\s*[^#]*$", line), f"bad settings line: {line!r}")
        key, _, value = line.partition("=")
        key = key.strip()
        # the reader strips a surrounding pair of quotes, so must this check
        settings[key] = re.sub(r'^\s*"([^"]*)"\s*$', r"\1", value)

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

# key drift: the init script must read exactly the keys the settings file defines,
# otherwise a user edits a tunable that nothing ever reads
lua = open(LUA).read()
lua_body = re.sub(r"--[^\n]*", "", lua)  # Lua line comments are not key references
lua_locals = set(re.findall(r"local\s+([A-Z][A-Z0-9_]+)", lua_body))  # the script's own variables
lua_keys = {k for k in re.findall(r"[A-Z][A-Z0-9_]+", lua_body) if k not in lua_locals}
for key in sorted(set(settings) - lua_keys):
    errors.append(f"settings key {key} is never read by {LUA}")
for key in sorted(lua_keys - set(settings)):
    errors.append(f"{LUA} reads {key}, which the settings file does not define")

if errors:
    print("FAIL")
    for e in errors:
        print("  " + e)
    sys.exit(1)
print(f"OK: {len(weapons)} weapons, {len(benches)} benches, {len(settings)} settings")
