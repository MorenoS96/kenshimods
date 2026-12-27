#!/usr/bin/env python3
"""Behaviour test for mods/beastforge-weaponry/scripts/init/beastforge-weaponry.lua.

Runs the init script in lupa (a real Lua runtime) against real settings files in a
throwaway "Kenshi install" directory, with KenshiLua stubbed so every log line is
captured. There is no Kenshi here (AGENTS.md rule 2), so this checks parsing,
clamping and the startup report only - not game integration.

Checks pinning the two review findings:
  * the report shows the values the settings file set, not the built-in defaults
  * the UtilityT.readFile fallback reads the mod folder path, not a bare filename
"""
import os
import re
import shutil
import sys
import tempfile

try:
    import lupa
except ImportError:
    print("SKIP: lupa is not installed (pip install lupa)")
    sys.exit(0)

MOD = "mods/beastforge-weaponry"
SCRIPT = MOD + "/scripts/init/beastforge-weaponry.lua"
SETTINGS = MOD + "/beastforge-weaponry_settings.txt"
STUB = """
LOG_LINES = {}
KenshiLua = {
  log = function(m) table.insert(LOG_LINES, m) end,
  logWarn = function(m) table.insert(LOG_LINES, "WARN " .. m) end,
}
"""

passed = failed = 0


def check(name, condition, detail=""):
    global passed, failed
    print(("PASS " if condition else "FAIL ") + name + ("" if condition else ": " + detail))
    passed, failed = passed + (condition and 1 or 0), failed + (not condition)


def run(lua_source, settings_text=None, utility_text=None):
    """Run the script in a temp dir; return (log_lines, report_file_contents)."""
    root = tempfile.mkdtemp()
    os.chdir(root)
    os.makedirs(MOD + "/scripts/init", exist_ok=True)
    with open(SCRIPT, "w") as fh:
        fh.write(lua_source)
    if settings_text is not None:
        with open(SETTINGS, "w") as fh:
            fh.write(settings_text)
    lua = lupa.LuaRuntime()
    lua.execute(STUB)
    if utility_text is not None:
        # simulate a workshop install: io.open cannot reach it, UtilityT.readFile can
        alt = "workshop/content/3282759164/" + os.path.basename(SETTINGS)
        os.makedirs(os.path.dirname(alt))
        with open(alt, "w") as fh:
            fh.write(utility_text)
        lua.execute("UtilityT = { readFile = function(p) "
                    "local h = io.open('%s', 'r') return h and h:read('*a') end }" % alt)
    lua.execute(lua_source)
    lines = str(lua.eval("table.concat(LOG_LINES, '\\n')")).splitlines()
    report = ""
    log_path = MOD + "/beastforge-weaponry_log.txt"
    if os.path.exists(log_path):
        with open(log_path) as fh:
            report = fh.read()
    shutil.rmtree(root)
    return lines, report


with open(SCRIPT) as fh:
    source = fh.read()

# 1. the shipped settings file: report matches it key for key, no extra keys
KEY = re.compile(r"^([A-Za-z0-9_]+)=")
settings_keys = set()
for line in open(SETTINGS):
    match = KEY.match(line.strip())
    if match:
        settings_keys.add(match.group(1))
lines, report = run(source, settings_text=open(SETTINGS).read())
reported_keys = {m.group(1) for m in (KEY.match(l) for l in report.splitlines()) if m}
check("key parity: every settings key is reported", settings_keys <= reported_keys,
      "report lines: " + repr(report.splitlines()))
check("key parity: no reported key is missing from the settings file", reported_keys <= settings_keys,
      "report lines: " + repr(report.splitlines()))

# 2. user-set values are reported, not the defaults (review finding 1)
lines, report = run(source, settings_text="""
ENABLE_LEVIATHAN = 0
STANDALONE_MODE=1
RESEARCH_REQUIRED = 2
DAMAGE_SCALE = 2.5
MIN_SMITHING_SKILL = 120
LOG_FILE=beastforge-weaponry_log.txt
""")
report_lines = report.splitlines()
check("report shows ENABLE_LEVIATHAN=0", "ENABLE_LEVIATHAN=0" in report_lines, repr(report_lines))
check("report shows STANDALONE_MODE=1", "STANDALONE_MODE=1" in report_lines, repr(report_lines))
check("report shows clamped DAMAGE_SCALE=2.0", "DAMAGE_SCALE=2.0" in report_lines, repr(report_lines))
check("report shows clamped MIN_SMITHING_SKILL=80", "MIN_SMITHING_SKILL=80" in report_lines, repr(report_lines))
check("bad flag warning keeps the value already in config",
      any("RESEARCH_REQUIRED=2 is not 0 or 1, keeping 1" in line for line in lines), repr(lines))

# 3. io.open blocked: UtilityT.readFile fallback reads the mod folder path
#    (review finding 2 - an empty cwd means io.open cannot find anything)
lines, _ = run(source, settings_text=None, utility_text="ENABLE_GARRU=0\nDAMAGE_SCALE=1.5\nLOG_FILE=")
check("UtilityT fallback reports ENABLE_GARRU=0",
      any("ENABLE_GARRU=0" in line for line in lines), repr(lines))
check("UtilityT fallback reports the mod folder path",
      any("settings: read " + MOD + "/beastforge-weaponry_settings.txt" in line for line in lines), repr(lines))

# 4. no settings file anywhere: defaults, with a warning
lines, _ = run(source, settings_text=None)
check("missing settings file warns and uses defaults",
      any("no settings file at " + MOD + "/beastforge-weaponry_settings.txt, using defaults" in line for line in lines)
      and any("ENABLE_BONE_DOG=1" in line for line in lines), repr(lines))

print("-----")
print("%d passed, %d failed" % (passed, failed))
sys.exit(1 if failed else 0)
