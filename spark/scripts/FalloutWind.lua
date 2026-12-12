-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Strike & fallout
-- Inputs (inspector properties): none
-- API (functions other scripts call): dirAt, factorAt, strikeDay, dirFor, factor, todayFactor, isWestNow,
--   eventCount, eventList, hasForecast, source, knowledge, outingLine, nightWindKmh, nightWindLine,
--   forecastText
-- Events / hooks: none
-- Talks to: ClueManager, GameConfig, Hud, Inventory, Localization, SessionState, ShelterSim, TimeManager
-- Config keys read: nightWindMax, nightWindMin
-- Session keys (SessionState): run.seed, wind.seedUsed
-- ──────────────────────────────────────────────────
local strikeMinCache = nil
local function strikeMin() if strikeMinCache then return strikeMinCache end; local s0 = go.Find("GameSession_Live"); local t0 = s0 and s0:GetComponent("TimeManager"); if t0 then strikeMinCache = t0.strikeMin(); return strikeMinCache end; return 10075 end
-- FalloutWind: after the strike the fallout drifts with the wind. Most days the wind comes from the
-- north, east or south (cleaner air). A few times per run (random, never constant) a WEST wind event
-- blows the Kitsap plume over Tacoma for most of a day: outside dose x1.7. How early the group knows:
--  * weather kit (hardware store, installed at the shelter): forecast 12-24 h ahead
--  * Claire's forecasts (her favor): a three-day outlook
--  * a radio (crank radio or power): NOAA bulletin when the shift starts
--  * otherwise only what can be seen at the door: wind flag, dust, smoke and low clouds (now, imprecise)
local DIRS = { "N", "NE", "E", "SE", "S", "SW", "W", "NW" }
local BASE = { N = 0.9, NE = 0.8, E = 0.5, SE = 0.5, S = 0.8, SW = 1.0 }
local WEST = 1.7
local state, cm, tm, loc, inv, hud
local events = nil        -- { {s, e}, ... } in game minutes
local announced = {}
local function L(k) return if loc then loc.t(k) else k end
function start()
  state = go:GetComponent("SessionState"); cm = go:GetComponent("ClueManager"); tm = go:GetComponent("TimeManager")
  loc = go:GetComponent("Localization"); inv = go:GetComponent("Inventory")
  local h = go.transform:Find("Session UI/HUD"); hud = h and h.gameObject:GetComponent("Hud")
end
local function seed()
  local s = tonumber(state and state.get("run.seed") or 0) or 0
  if s == 0 then s = math.random(1, 100000); if state then state.set("run.seed", s) end end
  return s
end
local function rnd(s, i) return ((s * 7919 + i * 104729) % 10007) / 10007 end
local function buildEvents()
  if events and state and state.get("wind.seedUsed") == seed() then return end
  local s = seed()
  events = {}
  local n = 2 + (s % 3)                     -- 2 to 4 west wind events over the 60 days
  local slot = 56 / n
  for i = 1, n do
    local day = 2 + (i - 1) * slot + rnd(s, i) * (slot - 2)
    local st = strikeMin() + math.floor(day * 1440 + rnd(s, i + 10) * 600)
    local dur = math.floor((18 + rnd(s, i + 20) * 22) * 60)   -- 18 to 40 hours
    table.insert(events, { st, st + dur })
  end
  if state then state.set("wind.seedUsed", s) end
end
local function eventAt(m) buildEvents(); for i, e in ipairs(events) do if m >= e[1] and m < e[2] then return i end end; return nil end
local function nextEvent(m) buildEvents(); for i, e in ipairs(events) do if e[1] > m then return i, e[1] end end; return nil, nil end
local function baseDir(day) local s = seed(); return ({ "N", "NE", "E", "SE", "S", "SW" })[1 + math.floor(rnd(s, day + 40) * 6)] end
function dirAt(m)
  if eventAt(m) then return if rnd(seed(), math.floor(m / 60)) < 0.5 then "W" else "NW" end
  return baseDir(math.floor((m - strikeMin()) / 1440))
end
function factorAt(m) if m < strikeMin() then return 1 end; if eventAt(m) then return WEST end; return BASE[dirAt(m)] or 1 end
function strikeDay() return math.max(0, math.floor((tm.getElapsedMinutes() - strikeMin()) / 1440)) end
function dirFor(d) return dirAt(strikeMin() + d * 1440 + 720) end
function factor(d) return factorAt(strikeMin() + d * 1440 + 720) end
function todayFactor() return factorAt(tm.getElapsedMinutes()) end
function isWestNow() return eventAt(tm.getElapsedMinutes()) ~= nil end
function eventCount() buildEvents(); return #events end
function eventList() buildEvents(); local o = {}; for _, e in ipairs(events) do table.insert(o, string.format("%.1f-%.1f", (e[1] - strikeMin()) / 1440, (e[2] - strikeMin()) / 1440)) end; return table.concat(o, ",") end
local function hasKit() return inv ~= nil and (inv.count("shelter", "weather_kit") > 0) end
local function hasRadio()
  if not inv then return false end
  if inv.count("shelter", "crank_radio") > 0 then return true end
  local c = go.Find("Shelter Controller"); local sim = c and c:GetComponent("ShelterSim")
  return sim ~= nil and sim.pool_("power") > 0
end
function hasForecast() return cm ~= nil and cm.getFlag("wind_forecast") end
function source()
  if hasKit() then return "kit" elseif hasForecast() then return "claire" elseif hasRadio() then return "radio" else return "observe" end
end
local function dirName(d) return L("wdir." .. d) end
-- what the group knows right now, with the source it comes from
function knowledge()
  local m = tm.getElapsedMinutes()
  local src = source()
  if src == "kit" then
    if isWestNow() then return L("wind.src.kit") .. L("wind.westNow") end
    local _, at = nextEvent(m)
    if at and at - m <= 24 * 60 then
      local h = math.max(1, math.floor((at - m) / 60 + (rnd(seed(), math.floor(at / 60)) - 0.5) * 6 + 0.5))
      return L("wind.src.kit") .. string.format(L("wind.westIn"), h)
    end
    return L("wind.src.kit") .. string.format(L("wind.calm24"), dirName(dirAt(m)))
  elseif src == "claire" then
    local d = strikeDay()
    local parts = {}
    for i = 0, 2 do
      local f = factor(d + i)
      local lvl = if f >= 1.5 then "heavy" elseif f <= 0.6 then "light" else "mid"
      table.insert(parts, L("wind.day" .. i) .. " " .. dirName(dirFor(d + i)) .. " " .. L("wind." .. lvl))
    end
    return L("wind.src.claire") .. table.concat(parts, "  ·  ")
  elseif src == "radio" then
    return L("wind.src.radio") .. (if isWestNow() then L("wind.westNow") else L("wind.noBulletin"))
  end
  return L("wind.none")
end
-- the wind of the moment, for the flag outside the shelter and the grass / dust test
local BEAR = { N = 0, NE = 45, E = 90, SE = 135, S = 180, SW = 225, W = 270, NW = 315 }
local function dirIndex(d) local i = 1; for k, v in ipairs(DIRS) do if v == d then i = k end end; return i end
function dirNow() return dirAt(tm.getElapsedMinutes()) end
-- world yaw (degrees, 0 = north / +z, 90 = east / +x) the wind blows TOWARD
function downwindYaw() return ((BEAR[dirNow()] or 0) + 180) % 360 end
function towardNow() return DIRS[((dirIndex(dirNow()) + 3) % 8) + 1] end
-- what a look through the door gives: "A,B", two neighbouring directions in clockwise order, the true one among them
function observedSector()
  local m = tm.getElapsedMinutes()
  local i = dirIndex(dirAt(m))
  if rnd(seed(), math.floor(m / 90)) < 0.5 then return DIRS[i] .. "," .. DIRS[(i % 8) + 1] end
  return DIRS[((i + 6) % 8) + 1] .. "," .. DIRS[i]
end
-- true while the door cue's two directions contain the real one (it must always be)
function sectorIsHonest() local a, b = string.match(observedSector(), "([^,]+),([^,]+)"); local d = dirNow(); return a == d or b == d end
-- grass or dust dropped outside: the exact direction of the moment (WindCheck), with a warning under the Kitsap plume
function grassLine()
  local d = dirNow()
  local s = string.format(L("wind.grass"), dirName(towardNow()), dirName(d))
  if d == "W" or d == "NW" then s = s .. L("wind.grassWest") end
  return s
end
-- at the door before going out: without better sources, the flag, the dust and the smoke (imprecise)
function outingLine()
  local src = source()
  if src ~= "observe" then return knowledge() end
  local m = tm.getElapsedMinutes()
  -- imprecise, never wrong: the cue narrows the wind down to two neighbouring directions, the true one among them
  local a, b = string.match(observedSector(), "([^,]+),([^,]+)")
  local cue = ({ "flag", "dust", "smoke", "cloud" })[1 + math.floor(rnd(seed(), math.floor(m / 240)) * 4)]
  return L("wind.src." .. cue) .. string.format(L("wind.obsSector"), dirName(a), dirName(b))
end
-- keeps the dashboard line short
-- the strike night's wind toward Tacoma (km/h), rolled once per run: it sets how fast the fallout comes
function nightWindKmh()
  local st = go:GetComponent("SessionState")
  local v = st and tonumber(st.get("strike.windKmh"))
  if not v then
    local cfg = go:GetComponent("GameConfig")
    local lo, hi = (cfg and cfg.num("nightWindMin")) or 20, (cfg and cfg.num("nightWindMax")) or 60
    v = lo + math.random() * (hi - lo)
    if st then st.set("strike.windKmh", v) end
  end
  return v
end
function nightWindLine()
  local v = nightWindKmh()
  local key = if v >= 45 then "fw.night.strong" elseif v >= 30 then "fw.night.moderate" else "fw.night.light"
  local loc = go:GetComponent("Localization")
  return if loc then string.format(loc.t(key), math.floor(v / 5 + 0.5) * 5) else ""
end
function forecastText()
  local t = knowledge()
  -- before the strike, Claire's forecast also gives the night's wind
  if tm.getElapsedMinutes() < strikeMin() and hasForecast() then t = t .. "\n" .. nightWindLine() end
  return t
end
-- NOAA bulletin when a west wind event starts (with a radio)
function update()
  if not tm or not state then return end
  local m = tm.getElapsedMinutes()
  if m < strikeMin() then return end
  local i = eventAt(m)
  if i and not announced[i] then
    announced[i] = true
    if hasRadio() then
      local c = go.Find("Shelter Controller"); local sim = c and c:GetComponent("ShelterSim")
      if sim then sim.addLogLine(L("wind.bulletin")) end
      if sim and sim.pushEvent then sim.pushEvent("radio:wind") elseif hud and hud.showEAS then hud.showEAS("CDW", "wind") elseif hud then hud.showToast(L("wind.bulletin")) end
    end
  end
end
