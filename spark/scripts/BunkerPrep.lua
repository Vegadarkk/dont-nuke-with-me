-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Mikko's bunker (Valve Vault 9)
-- Inputs (inspector properties): none
-- API (functions other scripts call): list, isDone, unlocked, needs, missing, tooLate, doTask, forceDone,
--   doneList, reset
-- Events / hooks: none
-- Talks to: ClueManager, Inventory, TimeManager
-- Config keys read: none
-- Session keys (SessionState): none
-- ──────────────────────────────────────────────────
local function strikeMin() local s0 = go.Find("GameSession_Live"); local t0 = s0 and s0:GetComponent("TimeManager"); return if t0 then t0.strikeMin() else 10075 end
-- BunkerPrep: Valve Vault 9 preparation tasks, unlocked by Mikko's PC note. Each task takes
-- items from what Aaron carries (or the trunk) plus an action on site. Anything left undone
-- stays broken after the strike.
local TASKS = {
  farm      = { "seedlings:1", "seeds:1", "potting_soil:2" },   -- hydroponic mini-farm: fresh food later
  cistern   = { "chlorine_tabs:1" },                            -- open the inlet valve + chlorine: safe water
  infirmary = {},                                               -- two weeks of meds already there: sort them
  garage    = { "engine_oil:1", "gasoline:1", "car_battery:1" }, -- the vehicle for the final journey
  armory    = { "gun_oil:1" },                                  -- the weapons only need oiling
  power     = { "diesel:2" },                                   -- solar panels + diesel generator
}
local ORDER = { "farm", "cistern", "infirmary", "garage", "armory", "power" }
local done = {}
local inv, clues

function awake() inv = go:GetComponent("Inventory"); clues = go:GetComponent("ClueManager") end
function list() return table.concat(ORDER, ",") end
function isDone(id) return done[id] == true end
function unlocked() return clues ~= nil and clues.has("bunker_prep") end
function needs(id) return table.concat(TASKS[id] or {}, ",") end
local function have(item) return inv.count("aaron", item) + inv.count("trunk", item) end
local function parse(e) local item, n = string.match(e, "([^:]+):(%d+)"); return item or "", tonumber(n or "0") or 0 end
-- comma list of what is still missing for a task ("" = ready)
function missing(id)
  local out = {}
  for _, e in ipairs(TASKS[id] or {}) do
    local item, n = parse(e)
    if have(item) < n then table.insert(out, item) end
  end
  return table.concat(out, ",")
end
-- "ok", "done", "locked" or "missing"
-- after the strike nothing can be fixed any more: unfinished stations stay broken
function tooLate() local tm = go:GetComponent("TimeManager"); return tm ~= nil and tm.getElapsedMinutes() >= strikeMin() end
function doTask(id)
  if not unlocked() then return "locked" end
  if tooLate() and not done[id] then return "late" end
  if done[id] then return "done" end
  if missing(id) ~= "" then return "missing" end
  for _, e in ipairs(TASKS[id] or {}) do
    local item, n = parse(e)
    for i = 1, n do if not inv.remove("aaron", item, 1) then inv.remove("trunk", item, 1) end end
  end
  done[id] = true
  return "ok"
end
function forceDone(id) done[id] = true end
function doneList() local o = {}; for _, id in ipairs(ORDER) do if done[id] then table.insert(o, id) end end; return table.concat(o, ",") end
function reset() done = {} end
