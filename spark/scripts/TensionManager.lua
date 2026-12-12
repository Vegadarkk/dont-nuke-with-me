-- TensionManager: the scripted week before the strike (Sept 14-21). Panic 0-100 rises day
-- by day; flags tell scene directors what to show (night convoys, helicopters, checkpoints,
-- shortages, the residential gas cut on Sept 20 ~03:00, looting).
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Week tension & news
-- Inputs (inspector properties): none
-- API (functions other scripts call): getDay, isGasCut, hoursIntoCutDay, isLooting, isMilitaryNight, isHelicopterDay,
--   isCheckpoints, getShortageLevel, getPanic
-- Events / hooks: none
-- Talks to: TimeManager
-- Config keys read: gasCutPanic, lootingPanic
-- Session keys (SessionState): none
-- ──────────────────────────────────────────────────
local tm, cfg
local BASE = { 5, 9, 22, 35, 50, 62, 78, 92 }

function awake() tm = go:GetComponent("TimeManager"); cfg = go:GetComponent("GameConfig") end

-- day 1 = September 14
function getDay() return if tm then tm.getDaysElapsed() + 1 else 1 end
local function hour() return if tm then tm.getHourFloat() else 3 end

function isGasCut()
  local d = getDay()
  return d > 7 or (d == 7 and hour() >= 3)
end
-- hours since 00:00 of the gas-cut day (Sept 20); the cut itself is at 3
function hoursIntoCutDay() return (getDay() - 7) * 24 + hour() end
function isLooting() return getDay() >= 7 and (getDay() > 7 or hour() >= 14) end
function isMilitaryNight()
  local h = hour()
  return getDay() >= 3 and (h >= 22 or h < 5)
end
function isHelicopterDay() return getDay() >= 3 end
function isCheckpoints() return getDay() >= 4 end
-- 0 none, 1 thin shelves, 2 half empty, 3 mostly empty
function getShortageLevel()
  local d = getDay()
  if d >= 7 then return 3 elseif d == 6 then return 2 elseif d == 5 then return 1 end
  return 0
end

function getPanic()
  local d = math.clamp(getDay(), 1, 8)
  local a, b = BASE[d], BASE[math.min(8, d + 1)]
  local p = a + (b - a) * (hour() / 24) * 0.5
  -- the gas cut makes the gauge jump; the day-7 looting comes on top of it (numbers in GameConfig)
  if isGasCut() then p = p + ((cfg and cfg.num("gasCutPanic")) or 10) end
  if isLooting() then p = p + ((cfg and cfg.num("lootingPanic")) or 6) end
  return math.clamp(p, 0, 100)
end
