-- beastforge-weaponry init script (RE_Kenshi, LuaJIT 5.1): reads
-- beastforge-weaponry_settings.txt at game start, clamps every tunable to the
-- range the README declares, and writes a startup report to LOG_FILE.
-- Idioms copied from the installed automatic-gates.lua: MOD_DATA_FOLDER,
-- io.open settings read, trim helper, clampNumber that logs its clamp, and a
-- startup summary line.
--
-- This script does NOT change item stats, recipe scrap counts or skill
-- requirements. KenshiLua exposes no setters for FCS item records or craft
-- recipes (only live-instance fields such as Weapon.bleedDamage and
-- Gear.value), so DAMAGE_SCALE, DURABILITY_SCALE, SCRAP_COST_SCALE,
-- MIN_SMITHING_SKILL and RESEARCH_REQUIRED are record-level knobs the human
-- types into the FCS when building the .mod. The script reports the effective
-- values so the human knows what to type in, and STANDALONE_MODE only decides
-- which bench set the README tells them to build.
-- shortcut: the scales are report-only, not applied. Upgrade path: apply
-- DAMAGE_SCALE / DURABILITY_SCALE / SCRAP_COST_SCALE to a live item instance
-- once KenshiLua exposes item-record setters.

local MOD_NAME = "beastforge-weaponry"
-- Relative paths resolve against the Kenshi install folder, as in automatic-gates.lua.
local MOD_DATA_FOLDER = "mods/" .. MOD_NAME
local SETTINGS_NAME = MOD_NAME .. "_settings.txt"
-- One candidate path: a KenshiLua script cannot know its own folder, so the
-- mod folder (MOD_DATA_FOLDER, resolved against the install root) is the only
-- place to look. io.open can be sandbox-blocked, hence the UtilityT.readFile
-- fallback for the same file.
local SETTINGS_PATH = MOD_DATA_FOLDER .. "/" .. SETTINGS_NAME

local FLAGS = {
  ENABLE_BONE_DOG = 1, ENABLE_BEAK_THING = 1, ENABLE_GARRU = 1,
  ENABLE_SKIMMER = 1, ENABLE_SWAMP_TURTLE = 1, ENABLE_LEVIATHAN = 1,
  RESEARCH_REQUIRED = 1, STANDALONE_MODE = 0,
}
-- key = { default, min, max }, straight from the settings comments and README
local NUMERIC = {
  DAMAGE_SCALE = { 1.00, 0.50, 2.00 },
  DURABILITY_SCALE = { 1.00, 0.50, 2.00 },
  SCRAP_COST_SCALE = { 1.00, 0.50, 3.00 },
  MIN_SMITHING_SKILL = { 10, 0, 80 },
}

local config = { LOG_FILE = "beastforge-weaponry_log.txt" }
for key, value in pairs(FLAGS) do config[key] = value end
for key, spec in pairs(NUMERIC) do config[key] = spec[1] end
local report = {}

local function log(message)
  if KenshiLua and KenshiLua.log then KenshiLua.log("[BeastforgeWeaponry] " .. message) end
end

local function logWarn(message)
  if KenshiLua and KenshiLua.logWarn then KenshiLua.logWarn("[BeastforgeWeaponry] " .. message) end
  table.insert(report, message)
end

local function reportLine(message)
  table.insert(report, message)
  log(message)
end

local function trim(s)
  return s:match("^%s*(.-)%s*$")
end

-- a value may be wrapped in one pair of double quotes, as the settings header says:
-- LOG_FILE="" means empty (no report), "report.txt" means report.txt, so strip the
-- pair before parsing
local function unquote(s)
  return s:match('^"(.*)"$') or s
end

local function clampNumber(name, value, min, max)
  if value < min then
    logWarn("settings: " .. name .. "=" .. value .. " is below the minimum (" .. min .. "), using " .. min)
    return min
  elseif value > max then
    logWarn("settings: " .. name .. "=" .. value .. " is above the maximum (" .. max .. "), using " .. max)
    return max
  end
  return value
end

local settingsPath, content
local handle = io.open(SETTINGS_PATH, "r")
if handle then
  content, settingsPath = handle:read("*a"), SETTINGS_PATH
  handle:close()
elseif UtilityT and UtilityT.readFile then
  local text = UtilityT.readFile(SETTINGS_PATH)
  if type(text) == "string" and text ~= "" then
    content, settingsPath = text, SETTINGS_PATH
  end
end

if not settingsPath then
  logWarn("settings: no settings file at " .. SETTINGS_PATH .. ", using defaults")
else
  log("settings: read " .. settingsPath)
  -- the grammar validate.sh accepts: KEY=value (spaces around = allowed),
  -- # whole-line comments, blank lines, a value wrapped in double quotes;
  -- there is no # after a value, so an inline comment is part of the value
  for rawLine in content:gmatch("[^\r\n]*") do
    local line = trim(rawLine)
    local eq = line ~= "" and line:sub(1, 1) ~= "#" and line:find("=")
    if eq then
      local key, raw = trim(line:sub(1, eq - 1)), unquote(trim(line:sub(eq + 1)))
      if FLAGS[key] ~= nil then
        local value = tonumber(raw)
        if value == 0 or value == 1 then config[key] = value
        else logWarn("settings: " .. key .. "=" .. raw .. " is not 0 or 1, keeping " .. config[key]) end
      elseif NUMERIC[key] then
        local value = tonumber(raw)
        if value then config[key] = clampNumber(key, value, NUMERIC[key][2], NUMERIC[key][3])
        else logWarn("settings: " .. key .. "=" .. raw .. " is not a number, keeping " .. config[key]) end
      elseif key == "LOG_FILE" then
        config.LOG_FILE = raw
      else
        logWarn("settings: " .. key .. " is not a known key, ignored")
      end
    end
  end
end

for key in pairs(FLAGS) do reportLine(key .. "=" .. config[key]) end
for key in pairs(NUMERIC) do reportLine(key .. "=" .. config[key]) end
reportLine("LOG_FILE=" .. config.LOG_FILE)
reportLine("beastforge-weaponry loaded from " .. (settingsPath or "built-in defaults"))

if config.LOG_FILE ~= "" then
  local logPath = (settingsPath and settingsPath:match("^(.*)/") or MOD_DATA_FOLDER) .. "/" .. config.LOG_FILE
  local handle = io.open(logPath, "w")
  if handle then
    for _, line in ipairs(report) do
      handle:write(line .. "\n")
      handle:flush()
    end
    handle:close()
    log("startup report written to " .. logPath)
  else
    logWarn("logging: could not open " .. logPath)
  end
end
