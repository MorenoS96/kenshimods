#!/usr/bin/env python3
"""Behaviour test for mods/beastforge-weaponry/scripts/init/beastforge-weaponry.lua.

Runs the init script in lupa (a real Lua runtime) against real settings files in a
throwaway "Kenshi install" directory, with KenshiLua stubbed so every log line is
captured. There is no Kenshi here (AGENTS.md rule 2), so this checks parsing,
clamping and the startup report only - not game integration.

Checks pinning the two review findings:
  * the report shows the values the settings file set, not the built-in defaults
  * the UtilityT.readFile fallback reads the mod folder path, not a bare filename
and the settings grammar: a value may be quoted (LOG_FILE="" disables the report),
an inline # after a value is not a comment, and a bad flag keeps the default.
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
    # every file the script wrote in the mod folder, whatever LOG_FILE was named
    written = [n for n in sorted(os.listdir(MOD)) if n != os.path.basename(SETTINGS) and n != "scripts"]
    report = ""
    for name in written:
        with open(os.path.join(MOD, name)) as fh:
            report += fh.read()
    shutil.rmtree(root)
    return lines, report, written


with open(SCRIPT) as fh:
    source = fh.read()

# 1. the shipped settings file: report matches it key for key, no extra keys
KEY = re.compile(r"([A-Za-z0-9_]+)\s*=")
settings_keys = set()
for line in open(SETTINGS):
    match = KEY.match(line.strip())
    if match:
        settings_keys.add(match.group(1))
lines, report, _ = run(source, settings_text=open(SETTINGS).read())
# the report is also logged to KenshiLua, so parity holds even with LOG_FILE=""
reported_keys = {m.group(1) for m in (KEY.search(l) for l in lines) if m}
check("key parity: every settings key is reported", settings_keys <= reported_keys,
      "report lines: " + repr(report.splitlines()))
check("key parity: no reported key is missing from the settings file", reported_keys <= settings_keys,
      "report lines: " + repr(report.splitlines()))

# 2. user-set values are reported, not the defaults (review finding 1)
lines, report, _ = run(source, settings_text="""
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
lines, _, _ = run(source, settings_text=None, utility_text="ENABLE_GARRU=0\nDAMAGE_SCALE=1.5\nLOG_FILE=")
check("UtilityT fallback reports ENABLE_GARRU=0",
      any("ENABLE_GARRU=0" in line for line in lines), repr(lines))
check("UtilityT fallback reports the mod folder path",
      any("settings: read " + MOD + "/beastforge-weaponry_settings.txt" in line for line in lines), repr(lines))

# 4. no settings file anywhere: defaults, with a warning
lines, _, _ = run(source, settings_text=None)
check("missing settings file warns and uses defaults",
      any("no settings file at " + MOD + "/beastforge-weaponry_settings.txt, using defaults" in line for line in lines)
      and any("ENABLE_BONE_DOG=1" in line for line in lines), repr(lines))

# 5. the grammar the gate enforces: quotes are stripped, inline # is not a comment
lines, _, written = run(source, settings_text='LOG_FILE=""\nDAMAGE_SCALE="1.5"\n')
check('LOG_FILE="" writes no report file', not written, repr(written))
check('LOG_FILE="" logs no report path',
      not any("startup report written to" in line for line in lines), repr(lines))
lines, report, written = run(source, settings_text='LOG_FILE="custom-report.txt"\nDAMAGE_SCALE="1.5"\nENABLE_GARRU=yes\n')
check('LOG_FILE="custom-report.txt" writes custom-report.txt, not "custom-report.txt"',
      written == ["custom-report.txt"], repr(written))
check("quoted DAMAGE_SCALE=\"1.5\" is parsed as 1.5", "DAMAGE_SCALE=1.5" in report.splitlines(),
      repr(report.splitlines()))
check("ENABLE_GARRU=yes warns and keeps the default",
      any("ENABLE_GARRU=yes is not 0 or 1, keeping 1" in line for line in lines), repr(lines))
lines, report, _ = run(source, settings_text="DAMAGE_SCALE=1.5 # doubled\n")
check("inline # after a value warns and keeps the default",
      any("DAMAGE_SCALE=1.5 # doubled is not a number, keeping 1.0" in line for line in lines)
      and "DAMAGE_SCALE=1.0" in report.splitlines(), repr(lines) + " " + repr(report.splitlines()))

print("-----")
print("%d passed, %d failed" % (passed, failed))
sys.exit(1 if failed else 0)
