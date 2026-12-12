-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Shelter simulation
-- Inputs (inspector properties): none
-- API (functions other scripts call): goOutside, goSiege, saveState, doseRateOutside, doseRateInside, getDay,
--   maxDays, memberCount, aliveCount, memberLine, pool_, cookSource, coLevel, coldDays, recountFuel, giveVest, memberVest, daysOf, logLine, cycleTask, acceptRefugees, defend,
--   looterAttack, raidQuietUntil, handleBody, outing, craft, craftDone, hasFlag, craftBasic, getDeaths, trapList, trapState,
--   trapNeeds, isGroupTold, setGroupTold, armedCount, setTrap, radioTick, addLogLine, tripPack, tripWater,
--   tripFood, tripShort, treatAsthma, rescueLeft, getRation, cycleRation, waterDays, isGenOn, toggleGen,
--   genDays, kiAlertActive, kiOrdered, kiTablets, giveKI, setMorale, memberHealth, trust, addService,
--   tradeList, tradeApply, restart, getRefugees, getPF, getAir, getKapFilter, openVent, hydroStage, hydroGrowDays,
--   hydroHarvests, hydroLine, hydroTick, taskDone, taskDuration; test hooks: debugSetup, debugSetAir, debugSetTask,
--   debugSetRetina, debugPlant, debugHarvest, memberMorale, memberDose, debugArmTraps, debugTrapStates, debugDays,
--   debugEvents, debugClearEvents, debugKill, debugAddMember, debugFlag, debugPool, debugDisease, memberSkills;
--   bodies and Diana: bodyOptions, canBody, handleBody, bodyLooterMul, smokeVisible, getSmell, dianaPresent,
--   tellDiana, dianaHidden, bodyDaily
-- Events / hooks: nextEvent, pushEvent
-- Talks to: BunkerPrep, ClueManager, FactionManager, FalloutWind, GameConfig, Inventory, KarmaManager,
--   Localization, PersuasionManager, SessionState, ShelterManager, TimeManager, WeatherManager
-- Config keys read: tune("shelter").RATES (airLoss, airMul, airHeadache, airHurt, airHurtHp, airSlow, ventGain,
--   ventMinutes, ventHighRate, ventExposure, retinaTaskMul, hydro), TRAPS, SPOTS, UNIT
-- Session keys (SessionState): car.van, community.services, deb.foodDays, deb.meds, deb.waterDays,
--   diana.health, group.alive, group.fates, group.stats, ki.days, load.shelter, load.shelter.outing,
--   load.shelter.siege, outing.deconWater, outing.diana, outing.dose, outing.loot, outing.waterLeft,
--   radio.corridor, radio.window, sewer.dose, sewer.mhp., sewers.reachedShelter, shelter.alive,
--   shelter.avgDose, shelter.day, shelter.deaths, shelter.pf, shelter.total, siege.deaths, siege.defenders,
--   siege.fledKilled, siege.raid, siege.result, siege.size, siege.sprung, siege.traps, siege.waves, thyroid.,
--   vault.vehicle
-- ──────────────────────────────────────────────────
local function strikeMin() local s0 = go.Find("GameSession_Live"); local t0 = s0 and s0:GetComponent("TimeManager"); return if t0 then t0.strikeMin() else 10075 end
-- ShelterSim: the shelter phase, day by day (up to 60 days). Data-driven: rates are in RATES,
-- item contents in GameConfig. Each game day: water (~4 L each), food, cooking fuel, power,
-- hygiene, chronic meds by morale (>=90 none, 50-90 normal, <50 double), radiation through
-- the shelter's protection factor, random events (refugees, looters - more with bad karma).
-- Results go to SessionState for the journey and the debrief.
local RATES: any = {}   -- tuning in GameConfig tune("shelter").RATES
-- declared before loadTuning so it fills these (declared later, loadTuning wrote globals and trades/outing loot read empty tables)
local SPOTS: any = {}   -- tune("shelter").SPOTS
local UNIT: any = {}    -- tune("shelter").UNIT
local TASKS = { "rest", "cook", "purify", "guard", "care", "craft" }
local members = {}
local pool = {}
local day = 0
local lastDay = -1
local startMin = 0
local events = {}       -- queue of event ids for the screen
local log = {}
local pf, cold = 40, false
local karma, inv, cfg, tm, sm, pers, state, weather
local deaths, refugeesIn, attacks = 0, 0, 0
local SLOT = "quit_slot_shelter"
local OUT_SLOT = "outing_shelter"   -- the shelter waits here while Aaron is outside
local applyOuting   -- defined below
local fm            -- faction manager accessor, defined below
local applySiege    -- defined below
-- fates for the epilogue: "Name|cause|day" entries kept in the session
local function recordFate(m, cause) if state then local f = state.get("group.fates") or ""; state.set("group.fates", f .. (if f ~= "" then ";" else "") .. m.name .. "|" .. cause .. "|" .. tostring(day)) end end
local flags: { [string]: any } = {}   -- crafted improvements: kap, toilet, shield, kfm, heater; air, kapFilter (numbers)
local lastTickMin = nil   -- when the previous daily tick ran (thyroid / KI timing)
-- post-strike zone factions: each outing zone has a group whose trust depends on karma and services
local ZONES = { houses = "neighbors", store = "bikers", pharmacy = "medics", creek = "", cache = "" }
local disease = 0         -- days of disease risk left after a body is kept or sealed
-- traps set around the shelter on outings (no explosives). needs: items from the shelter stock
local TRAPS: any = {}   -- tuning in GameConfig tune("shelter").TRAPS
local TRAP_ORDER = { "spike_pit", "nail_board", "spring_pole", "can_alarm", "barricade" }
local traps = {}          -- id -> "armed" | "sprung"
local groupTold = false
local spring   -- defined with the trap functions below
local SKILLS = { "medic", "engineer", "cook", "scout", "none", "none" }
local shelterId = "basement"   -- chosen shelter id (air loss scale)

local function L(k) local s = go.Find("GameSession_Live"); local loc = s and s:GetComponent("Localization"); return if loc then loc.t(k) else k end
local function addLog(s) table.insert(log, 1, string.format("J%d  ", day) .. s); if #log > 8 then table.remove(log) end end

local function member(name, illness) table.insert(members, { name = name, health = 100, morale = 70, illness = illness or "", dose = 0, task = "rest", alive = true }) end

local function itemTotal(field)
  local t = 0
  for entry in string.gmatch(inv.list("shelter"), "[^,]+") do
    local id, n = string.match(entry, "([^:]+):(%d+)")
    if id then t = t + (cfg.item(id, field) or 0) * tonumber(n) end
  end
  return t
end
local function has(id) return inv.count("shelter", id) > 0 end

-- tuning tables live in GameConfig (tune("shelter"))
local function loadTuning()
  local s = go.Find("GameSession_Live")
  local c = s and s:GetComponent("GameConfig")
  local t = c and c.tune("shelter")
  if t then RATES, TRAPS, SPOTS, UNIT = t.RATES, t.TRAPS, t.SPOTS, t.UNIT end
end
-- cooking fuel from the stockroom: propane needs the camping stove; charcoal and firewood burn on their own
-- (fuel units per item: GameConfig ITEMS.<id>.fuel)
function recountFuel()
  local s0 = go.Find("GameSession_Live")
  local c0 = s0 and s0:GetComponent("GameConfig")
  local function units(id, d) return inv.count("shelter", id) * ((c0 and c0.item(id, "fuel")) or d) end
  pool.solid = units("charcoal", 6) + units("firewood", 5)   -- the part that burns as an open fire (smoke, carbon monoxide)
  pool.fuel = (if has("stove") then units("propane", 3) else 0) + pool.solid
  return pool.fuel
end
function start()
  loadTuning()
  local s = go.Find("GameSession_Live")
  if not s then return end
  karma = s:GetComponent("KarmaManager"); inv = s:GetComponent("Inventory"); cfg = s:GetComponent("GameConfig"); tm = s:GetComponent("TimeManager")
  sm = s:GetComponent("ShelterManager"); pers = s:GetComponent("PersuasionManager"); state = s:GetComponent("SessionState"); weather = s:GetComponent("WeatherManager")
  local chosen = sm.getChosen()
  if chosen == "" then chosen = "basement" end
  shelterId = chosen
  pf = sm.pf(chosen); cold = sm.isCold(chosen)
  member("Aaron", "")
  -- days spent in the sewers before reaching this shelter
  if state and state.get("sewers.reachedShelter") then for _, mm in ipairs(members) do if mm.name == "Aaron" then mm.dose += tonumber(state.get("sewer.dose") or 0) or 0 end end end
  for id in string.gmatch(pers.convincedList(), "[^,]+") do
    local n = pers.members(id)
    if pers.childOf(id) ~= "" then
      member(pers.childOf(id), pers.illness(id))   -- Diana (8) comes; Hannah stays at her post unless fully persuaded
      if pers.joinsShelter ~= nil and pers.joinsShelter(id) then member(pers.personName(id), "") end
      members[#members].health = tonumber(state and state.get("diana.health") or 100) or 100   -- attacks during the week carry over
    else
      member(pers.personName(id), pers.illness(id))
      members[#members].skill = pers.skill(id)
      if n > 1 then for i = 2, n do member(pers.personName(id) .. " +" .. (i - 1), "") end end
    end
  end
  if sm.hasRay(chosen) then member("Ray", "") end
  if state and state.get("sewers.reachedShelter") then
    for _, mm in ipairs(members) do local h = state.get("sewer.mhp." .. mm.name); if h ~= nil then mm.health = tonumber(h) or mm.health end end
  end
  while #members > sm.cap(chosen) do table.remove(members) end
  pool = {
    water = itemTotal("water"), foodReady = 0, foodRaw = 0, fuel = 0, gen = 0, power = itemTotal("power"),
    hygiene = itemTotal("hygiene"), meds = itemTotal("meds"), inhaler = inv.count("shelter", "inhaler"), filter = itemTotal("filter") + itemTotal("purify"),
    ki = itemTotal("ki"), dirty = itemTotal("dirty"),
  }
  for entry in string.gmatch(inv.list("shelter"), "[^,]+") do
    local id, n = string.match(entry, "([^:]+):(%d+)")
    n = tonumber(n)
    if id and cfg.item(id, "food") then if cfg.item(id, "needsCooking") then pool.foodRaw += cfg.item(id, "food") * n else pool.foodReady += cfg.item(id, "food") * n end end
  end
  recountFuel()
  if has("generator") then pool.gen = inv.count("shelter", "gasoline") * 2 + inv.count("shelter", "ethanol") end
  pool.smoke = itemTotal("smoke"); pool.alcohol = itemTotal("disinfect")
  pool.ki = inv.count("shelter", "ki_pills") * 14 + inv.count("home", "ki_pills") * 14   -- tablets (14 per box)
  pool.rescue = inv.count("shelter", "rescue_inhaler") * 20 + inv.count("home", "rescue_inhaler") * 20
  for _, m in ipairs(members) do if m.name ~= "Aaron" and (m.name == "Devon" or math.random() < 0.25) then m.smoker = true end end
  -- Valve Vault 9: what was prepared works, the rest stays broken
  if chosen == "valve_vault" then
    local prep = s:GetComponent("BunkerPrep")
    if prep then
      if prep.isDone("cistern") then pool.water += 600 end
      if prep.isDone("infirmary") then pool.inhaler += 14; pool.meds += 20 end
      if prep.isDone("armory") then inv.add("shelter", "pistol", 1); inv.add("shelter", "shotgun", 1); inv.add("shelter", "ammo", 2) end
      if prep.isDone("power") then pool.gen += 90 end
      if prep.isDone("farm") then flags.farm = true end
      if prep.isDone("garage") and state then state.set("vault.vehicle", 1) end
      for _, t in ipairs({ "farm", "cistern", "infirmary", "garage", "armory", "power" }) do
        if not prep.isDone(t) then table.insert(log, 1, L("vault.broken." .. t)) end
      end
    end
  end
  startMin = tm.getElapsedMinutes()
  if state then
    local n = math.max(1, #members)
    state.set("deb.waterDays", math.floor(pool.water / (n * RATES.water)))
    state.set("deb.foodDays", math.floor((pool.foodReady + pool.foodRaw) / (n * RATES.food)))
    state.set("deb.meds", pool.meds + pool.inhaler)
  end
  addLog(L("sim.start"))
  -- in Valve Vault 9, stations left unprepared before the strike stay broken
  if sm and sm.getChosen() == "valve_vault" then
    local broken = {}
    local bpz = go.Find("GameSession_Live"):GetComponent("BunkerPrep")
    for _, t in ipairs({ "farm", "cistern", "infirmary", "garage", "armory", "power" }) do if bpz and not bpz.isDone(t) then table.insert(broken, L("vault.t." .. t)) end end
    if #broken > 0 then addLog(string.format(L("vault.broken"), table.concat(broken, ", "))) end
  end
  if state and state.get("load.shelter.outing") and Save.Exists(OUT_SLOT) then state.set("load.shelter.outing", false); applyOuting() end
  if state and state.get("load.shelter.siege") and Save.Exists(OUT_SLOT) then state.set("load.shelter.siege", false); applySiege() end
  -- continuing a save-and-quit made in the shelter
  if state and state.get("load.shelter") and Save.Exists(SLOT) then
    state.set("load.shelter", false)
    local d = Save.Read(SLOT)
    Save.Delete(SLOT)
    if d and d.members then
      members = d.members; pool = d.pool; startMin = d.startMin; deaths = d.deaths or 0; refugeesIn = d.refugeesIn or 0
      log = d.log or {}; lastDay = -1; flags = d.flags or flags; traps = d.traps or traps
    end
  end
end
-- Aaron goes out himself (playable outing scene): the shelter is kept and restored on return
function goOutside()
  for _, m in ipairs(members) do if m.name == "Diana" then state.set("diana.health", m.health) end end
  Save.Write(OUT_SLOT, { members = members, pool = pool, startMin = startMin, deaths = deaths, refugeesIn = refugeesIn, log = log, flags = flags, traps = traps })
  if state then state.set("load.shelter.outing", true); state.set("outing.waterLeft", pool.water) end
end
applyOuting = function(silent)
  local d = Save.Read(OUT_SLOT)
  Save.Delete(OUT_SLOT)
  if not (d and d.members) then return end
  members = d.members; pool = d.pool; startMin = d.startMin; deaths = d.deaths or 0; refugeesIn = d.refugeesIn or 0
  log = d.log or {}; flags = d.flags or {}; traps = d.traps or {}; lastDay = -1
  day = math.max(0, math.floor((tm.getElapsedMinutes() - startMin) / 1440))
  local dose = tonumber(state.get("outing.dose") or 0) or 0
  local withDiana = state.get("outing.diana") == true
  for _, m in ipairs(members) do
    if m.name == "Aaron" or (withDiana and m.name == "Diana") then m.dose = (m.dose or 0) + dose end
    if withDiana and m.name == "Diana" then m.health = math.min(m.health, tonumber(state.get("diana.health") or m.health) or m.health) end
  end
  pool.water = math.max(0, pool.water - (tonumber(state.get("outing.deconWater") or 0) or 0))
  local got = 0
  for e in string.gmatch(state.get("outing.loot") or "", "[^,]+") do
    local item, n = string.match(e, "([^:]+):(%d+)")
    n = tonumber(n) or 0
    local used = false
    for field, key in pairs({ water = "water", food = "foodReady", meds = "meds", hygiene = "hygiene", smoke = "smoke", disinfect = "alcohol" }) do
      local v = cfg.item(item, field)
      if v then pool[key] = (pool[key] or 0) + v * n; used = true end
    end
    if not used then inv.add("shelter", item, n) end
    got += n
  end
  if not silent then addLog(string.format(L("out.back"), math.floor(dose), got)) end
  state.set("outing.loot", ""); state.set("outing.dose", 0); state.set("outing.deconWater", 0)
end
-- the real-time siege: pick defenders and guns, remember traps, keep the shelter while it runs
function goSiege()
  local guns = inv.count("shelter", "pistol") + inv.count("shelter", "shotgun") + inv.count("aaron", "pistol") + inv.count("aaron", "shotgun")
  if inv.count("shelter", "ammo") + inv.count("aaron", "ammo") == 0 then guns = 0 end
  local defs = {}
  for _, m in ipairs(members) do if m.alive and m.name ~= "Aaron" and m.illness ~= "child" and m.name ~= "Diana" and m.health > 30 then table.insert(defs, m) end end
  table.sort(defs, function(a, b) return (a.task == "guard" and 1 or 0) > (b.task == "guard" and 1 or 0) end)
  local out = {}
  for i, m in ipairs(defs) do if i <= 4 then table.insert(out, string.format("%s:%d:%d:%d", m.name, math.floor(m.health), if i <= guns then 1 else 0, math.floor(memberVest(m.name)))) end end
  local armedT = {}
  for id, s in pairs(traps) do if s == "armed" then table.insert(armedT, id) end end
  local f = fm()
  state.set("siege.defenders", table.concat(out, ","))
  state.set("siege.traps", table.concat(armedT, ","))
  state.set("siege.raid", flags.raid == true); flags.raid = false
  state.set("siege.waves", 1 + (if day >= 15 then 1 else 0) + (if state.get("siege.raid") then 1 else 0))
  state.set("siege.size", 2 + math.floor((if f then f.attackMult() else 1) + 0.5))
  goOutside()
  state.set("load.shelter.outing", false)
end
applySiege = function()
  applyOuting(true)
  local r = state.get("siege.result") or "repelled"
  local f = fm()
  for name in string.gmatch(state.get("siege.deaths") or "", "[^,]+") do
    for _, m in ipairs(members) do if m.name == name and m.alive then m.alive = false; m.health = 0; deaths += 1; recordFate(m, "siege"); addLog(string.format(L("sg.died"), name)) end end
  end
  for id in string.gmatch(state.get("siege.sprung") or "", "[^,]+") do traps[id] = "sprung" end
  local fled = tonumber(state.get("siege.fledKilled") or 0) or 0
  if fled > 0 and karma then karma.AddKarma(-2 * fled, "shot fleeing looters", true) end
  if r == "repelled" then
    for _, m in ipairs(members) do if m.alive then m.morale = math.min(100, m.morale + 10) end end
    flags.deterredUntil = day + (RATES.raidQuietRepelled or 7)   -- every repelled attack: the same quiet days
    if f then f.add("looters", -10, true) end
  elseif r == "tribute" then
    pool.foodReady *= 0.75; flags.tribute = true
    for _, m in ipairs(members) do if m.alive then m.morale = math.max(0, m.morale - 5) end end
    if f then f.add("looters", 5, true) end
  else
    pool.water *= 0.6; pool.foodReady *= 0.6; pool.foodRaw *= 0.6
  flags.deterredUntil = day + (RATES.raidQuietRobbed or 4)   -- a breach: quiet days like a robbery
    for _, m in ipairs(members) do if m.alive then m.morale = math.max(0, m.morale - 15) end end
  end
  addLog(L("sg.log." .. r))
  state.set("siege.result", ""); state.set("siege.deaths", ""); state.set("siege.sprung", "")
end
function saveState()
  Save.Write(SLOT, { members = members, pool = pool, startMin = startMin, deaths = deaths, refugeesIn = refugeesIn, log = log, flags = flags, traps = traps })
end

-- hours since the detonation (strike = minute 10075)
local function hoursAfter() return math.max(1, (tm.getElapsedMinutes() - strikeMin()) / 60) end
function doseRateOutside(h)
  h = h or hoursAfter()
  local r = RATES.r1 * h ^ -1.2
  -- the wind decides whether the plume drifts over the city that day
  local fw = go.Find("GameSession_Live"):GetComponent("FalloutWind")
  if fw then r = r * fw.factorAt(strikeMin() + h * 60) end
  if h < 24 and weather and weather.getRain() > 0.3 then r = r * RATES.rainBoost end
  return r
end
function doseRateInside() return doseRateOutside() / pf end
local function doseBetween(h0, h1)   -- integral of r1 t^-1.2 from h0 to h1
  h0 = math.max(1, h0); h1 = math.max(h0, h1)
  return RATES.r1 * (h0 ^ -0.2 - h1 ^ -0.2) / 0.2
end

local function alive() local n = 0; for _, m in ipairs(members) do if m.alive then n += 1 end end; return n end
local function moraleAll(dm) for _, m in ipairs(members) do if m.alive then m.morale = math.clamp(m.morale + dm, 0, 100) end end end
-- a working KAP pump: built, and its cloth filter above 20 %
local function pumpOn() return flags.kap == true and (flags.kapFilter or 100) > 20 end
-- air lost per occupant without a pump, scaled by the shelter (GameConfig RATES.airMul)
local function airScale() local t = RATES.airMul or {}; return t[shelterId] or 1 end
-- task duration: x1.25 with retinal burn, x1.15 more when the air is stale (below 40, no pump)
local function taskMul(m)
  local mul = 1
  if m.retina then mul *= (RATES.retinaTaskMul or 1.25) end
  if not pumpOn() and (flags.air or 100) < (RATES.airHeadache or 40) then mul *= (RATES.airSlow or 1.15) end
  return mul
end
-- each day a task gains 1 / duration of work from its best worker and is done on the days the work reaches 1
-- (the rest carries over): a 1.25x task is done 4 days in 5, deterministic. Resting is never slowed.
local doneToday = {}
local function resolveTasks()
  flags.work = flags.work or {}; flags.taskDone = flags.taskDone or {}
  doneToday = {}
  for _, t in ipairs(TASKS) do
    local best = 0
    for _, m in ipairs(members) do if m.alive and m.task == t then best = math.max(best, if t == "rest" then 1 else 1 / taskMul(m)) end end
    local w = if best > 0 then (flags.work[t] or 0) + best else 0
    if w >= 0.999 then doneToday[t] = true; w -= 1; flags.taskDone[t] = (flags.taskDone[t] or 0) + 1 end
    flags.work[t] = w
  end
end
local function anyTask(t) return doneToday[t] == true end
local function hasSkill(s) for _, m in ipairs(members) do if m.alive and m.skill == s then return true end end; return false end

-- hydroponics: a seedling tray + potting soil grows one day per day with grow light (power) and water;
-- seedling -> leafy -> flowering -> ripe (GameConfig RATES.hydro); a harvest gives food and it regrows from cuttings
local function hydroCfg() return RATES.hydro or { leafy = 7, flowering = 14, ripe = 21, water = 2, yield = 12, regrow = 7 } end
function hydroStage()
  local h = flags.hydro
  if not h then return "none" end
  local c, g = hydroCfg(), h.grow or 0
  return if g >= c.ripe then "ripe" elseif g >= c.flowering then "flowering" elseif g >= c.leafy then "leafy" else "seedling"
end
function hydroGrowDays() return if flags.hydro then flags.hydro.grow else 0 end
function hydroHarvests() return if flags.hydro then flags.hydro.harvests else 0 end
local function plantHydro()
  if flags.hydro or inv.count("shelter", "seedlings") < 1 or inv.count("shelter", "potting_soil") < 1 then return false end
  inv.remove("shelter", "seedlings", 1); inv.remove("shelter", "potting_soil", 1)
  flags.hydro = { grow = 0, harvests = 0, planted = day }
  addLog(L("sim.hydro.planted")); return true
end
local function harvestHydro()
  if hydroStage() ~= "ripe" then return 0 end
  local c = hydroCfg()
  pool.foodReady += c.yield
  flags.hydro.harvests += 1; flags.hydro.grow = c.regrow
  addLog(string.format(L("sim.hydro.harvest"), c.yield)); return c.yield
end
function hydroTick(power)
  local h = flags.hydro
  if not h then return end
  local c = hydroCfg()
  if h.grow >= c.ripe then return end   -- ripe: waits for the harvest
  if power and pool.water >= c.water then
    pool.water -= c.water
    local before = hydroStage(); h.grow += 1
    if hydroStage() ~= before then addLog(L("sim.hydro.stage." .. hydroStage())) end
  else addLog(L("sim.hydro.stall")) end
end
function hydroLine()
  local st = hydroStage()
  if st == "none" then return L("sim.need.hydro") end
  return string.format(L("sim.hydro.st." .. st), hydroGrowDays(), hydroCfg().ripe)
end
-- opening the vent for an hour: +25 air; when the outside rate is high (>= 10 mSv/h) everyone takes an hour at 5 % of it
function openVent()
  flags.ventDay = day   -- an open vent also carries off the fumes of a charcoal or wood fire lit that day
  flags.air = math.min(100, (flags.air or 100) + (RATES.ventGain or 25))
  local rate = if tm.getElapsedMinutes() >= strikeMin() then doseRateOutside() else 0
  local dose = if rate >= (RATES.ventHighRate or 10) then rate * (RATES.ventExposure or 0.05) * (RATES.ventMinutes or 60) / 60 else 0
  for _, m in ipairs(members) do if m.alive then m.dose += dose end end
  tm.skipMinutes(RATES.ventMinutes or 60)
  addLog(if dose > 0 then string.format(L("sim.vent.dose"), dose) else L("sim.vent.open"))
  return dose
end
function taskDone(t) return if flags.taskDone then (flags.taskDone[t] or 0) else 0 end
function taskDuration(name) for _, m in ipairs(members) do if m.name == name then return taskMul(m) end end; return 0 end
function debugPlant() inv.add("shelter", "seedlings", 1); inv.add("shelter", "potting_soil", 1); return plantHydro() end
function debugHarvest() return harvestHydro() end

local function dailyTick()
  local n = alive()
  if n == 0 then return end
  local h1 = hoursAfter()
  local inside = doseBetween(h1 - 24, h1) / pf
  -- air (0-100), once a day. Working KAP pump (filter > 20 %): -5 per person +30 (unchanged).
  -- No working pump: -airLoss (2) per occupant x shelter scale (bunkers 0.5, basement 1, cave 0.7), no floor but 0
  flags.air = flags.air or 100
  flags.kapFilter = flags.kapFilter or 100
  local pump = pumpOn()
  if pump then flags.air = math.clamp(flags.air - n * 5 + 30, 0, 100)
  else flags.air = math.max(0, flags.air - n * (RATES.airLoss or 2) * airScale()) end
  if flags.kap then
    flags.kapFilter = math.max(0, flags.kapFilter - 4)
    if flags.kapFilter <= 20 and not flags.kapClogWarned then flags.kapClogWarned = true; addLog(L("sim.kap.clogged")) end
  end
  local airStale = if pump then flags.air < 50 else flags.air < (RATES.airHeadache or 40)
  local airBad = if pump then flags.air < 25 else flags.air < (RATES.airHurt or 20)
  if airStale then addLog(L("sim.air.stale")) end
  if airBad then addLog(L("sim.air.bad")) end
  resolveTasks()
  -- strike-night injuries (StrikeCompanions -> SessionState strike.comp.<name>) land on the first shelter day
  if state and not state.get("strike.applied") then   -- once per run (the saved shelter flags outlive a run)
    state.set("strike.applied", true)
    for _, m in ipairs(members) do
      local key = string.lower(string.match(m.name or "", "^(%a+)") or "")
      local res = state and state.get("strike.comp." .. key)
      if res == "thrown" then m.health = math.max(5, m.health - 40); m.injury = "thrown"; addLog(string.format(L("sim.inj.thrown"), m.name))
      elseif res == "glass" then m.health = math.max(5, m.health - 20); m.injury = "glass"; addLog(string.format(L("sim.inj.glass"), m.name))
      elseif res == "dazzled" or res == "blinded" then m.injury = "dazzled"; addLog(string.format(L("sim.inj.dazzled"), m.name)) end
      -- retinal burn: a lasting blind spot (Hannah can only ease it)
      if state.get("strike.retina." .. key) or (key == "aaron" and state.get("aaron.retina")) then m.retina = true; addLog(string.format(L("sim.inj.retina"), m.name)) end
    end
  end
  -- care: the injured heal slowly; Hannah (ER nurse) treats them much faster with first-aid kits
  local nurse = false
  for _, m in ipairs(members) do if m.alive and m.name == "Hannah" and not m.injury then nurse = true end end
  for _, m in ipairs(members) do
    if m.alive and m.injury then
      local heal = 1
      if nurse and inv.count("shelter", "first_aid") > 0 then heal = 6; if m.injury ~= "dazzled" then inv.remove("shelter", "first_aid", 1) end end
      m.health = math.min(100, m.health + heal)
      if m.health >= 90 or (m.injury == "dazzled" and math.random() < 0.5) then m.injury = nil; addLog(string.format(L("sim.inj.healed"), m.name)) end
    end
  end
  for _, m in ipairs(members) do
    if m.alive and m.retina then
      local dnow = tm.getDaysElapsed()
      if m.retinaDay ~= dnow then m.retinaDay = dnow; m.retinaLevel = math.max(0.4, (m.retinaLevel or 1) - (if nurse then 0.03 else 0)) end   -- once a day, eased, never cured
      if m.name == "Aaron" and state then state.set("aaron.retinaLevel", m.retinaLevel) end
    end
  end
  -- water: dirty water from outings can be made safe with a filter or bleach and the purify task
  if pool.dirty > 0 and pool.filter > 0 and anyTask("purify") then
    local w = math.min(pool.dirty, pool.filter, 60)
    pool.dirty -= w; pool.filter -= w; pool.water += w
  elseif pool.dirty > 0 and pool.fuel > 0 and anyTask("purify") then
    -- no filter or bleach left: boil it (about 40 L per day of cooking fuel)
    local w = math.min(pool.dirty, 40)
    pool.dirty -= w; pool.fuel -= 1; pool.water += w
  end
  local ration = flags.ration or RATES.water   -- litres per person per day, set at the water valve
  local needW = n * ration
  local tickMin = tm.getElapsedMinutes()
  local gotW = math.min(pool.water, needW); pool.water -= gotW
  -- food: ready food first, raw food (rice, beans) needs a cook and a heat source.
  -- heat source of the day: electric while the shelter has power, else stove / fire fuel; none = cold food only
  flags.heat = if (pool.gen > 0 and flags.genOff ~= true) or pool.power > 0 then "electric" elseif pool.fuel > 0 then "fuel" else "none"
  flags.cooked = false
  pool.solid = math.min(pool.solid or 0, math.max(0, pool.fuel)); flags.fuelBefore = pool.fuel; flags.fireDay = false
  local needF = n * RATES.food
  local gotF = math.min(pool.foodReady, needF); pool.foodReady -= gotF
  -- nobody on the cook task: someone resting cooks anyway, wasting more fuel (no one starves next to raw food)
  local cookTask = anyTask("cook")
  if gotF < needF and pool.foodRaw > 0 and flags.heat ~= "none" and (cookTask or anyTask("rest")) then
    if not cookTask and not flags.cookHint then flags.cookHint = true; addLog(L("sim.cookHint")) end
    local c = math.min(needF - gotF, pool.foodRaw); pool.foodRaw -= c; gotF += c; flags.cooked = true
    if flags.heat == "fuel" then pool.fuel -= (if not cookTask then 1.5 elseif hasSkill("cook") then 0.5 else 1) end
  end
  -- a hot meal: electric cooking draws a little generator fuel or battery, warming ready food burns a little fuel;
  -- no heat source = everything is eaten cold (morale cost below)
  flags.coldMeal = flags.heat == "none" and gotF > 0
  if gotF > 0 and flags.heat == "electric" then
    if pool.gen > 0 and flags.genOff ~= true then pool.gen = math.max(0, pool.gen - (RATES.cookElectric or 0.1))
    else pool.power = math.max(0, pool.power - (RATES.cookElectric or 0.1)) end
  elseif gotF > 0 and flags.heat == "fuel" and not flags.cooked then
    pool.fuel = math.max(0, pool.fuel - (RATES.warmFuel or 0.2))
  end
  if flags.coldMeal then
    flags.coldDays = (flags.coldDays or 0) + 1
    if flags.coldDays == 1 or flags.coldDays % 7 == 0 then addLog(L("sim.coldFood")) end
  end
  -- charcoal or firewood burned inside (the propane is used first): it eats the air and gives off carbon monoxide,
  -- unless the KAP pump runs or a vent was opened that day
  if flags.heat == "fuel" and flags.fuelBefore - pool.fuel > 0 and flags.fuelBefore - (pool.solid or 0) <= 0.001 then
    flags.fireDay = true
    pool.solid = math.max(0, (pool.solid or 0) - (flags.fuelBefore - pool.fuel))
  end
  if flags.fireDay and not (pumpOn() or (flags.ventDay ~= nil and flags.ventDay >= day - 1)) then
    flags.air = math.max(0, (flags.air or 100) - (RATES.fireAir or 10))
    flags.co = (flags.co or 0) + 1
    if not flags.coWarned then
      flags.coWarned = true
      addLog(L("reflex.charcoal"))
      local rc = Save.Read("reflex_cards") or {}; rc.co = true; Save.Write("reflex_cards", rc)   -- reflex card unlocked for good
    end
    addLog(L(if flags.co >= (RATES.coCollapseDays or 3) then "sim.co.collapse" else "sim.co.headache"))
  else
    flags.co = math.max(0, (flags.co or 0) - 1)
  end
  local needH = n * RATES.hygiene * (if flags.toilet then 0.6 else 1)
  local gotH = math.min(pool.hygiene, needH); pool.hygiene -= gotH
  local power = (pool.gen > 0 and flags.genOff ~= true) or pool.power > 0
  local genOn = flags.genOff ~= true
  if pool.gen > 0 and genOn then pool.gen -= RATES.genFuel * (if hasSkill("engineer") then 0.6 else 1) elseif pool.power > 0 then pool.power -= RATES.power end
  for _, m in ipairs(members) do
    if m.alive then
      m.dose += inside
      -- children's thyroid: radioactive iodine in the first days (half-life 8 days); KI taken that day blocks ~90%
      if (m.name == "Diana" or m.child) and day <= 15 then
        -- the iodine taken in over a day counts at the end of that day, blocked if a tablet covered it
        local covered = (flags.kiUntil or -1) >= (lastTickMin or tm.getElapsedMinutes())
        if m.thPending then m.thyroid = (m.thyroid or 0) + m.thPending * (if covered then (if flags.kiLate then 0.5 else 0.1) else 1) end
        m.thPending = if day <= 14 then inside * 25 * math.exp(-day / 11.5) else nil
        if state then state.set("thyroid." .. m.name, math.floor(m.thyroid or 0)) end
      end
      local dm = 0
      if gotW < needW then m.health -= 25 * (1 - gotW / needW); dm -= 8 end
      -- strict rationing at the valve: water lasts longer, bodies and spirits pay
      if ration < 3 then m.health -= 2; dm -= 3 elseif ration < RATES.water then dm -= 2 end
      if gotF < needF then m.health -= 8 * (1 - gotF / needF); dm -= 6 end
      if gotH < needH then dm -= 4; if math.random() < 0.05 then m.health -= 10 end end
      if not power then dm -= 3 end
      if cold then dm -= 2 end
      if flags.coldMeal then dm -= (RATES.coldFoodMorale or 2) end   -- cold food only: no heat source in the shelter
      -- carbon monoxide from an unvented fire: headaches first, then people collapse
      if (flags.co or 0) >= 1 then dm -= (RATES.coHeadacheMorale or 2) end
      if (flags.co or 0) >= (RATES.coCollapseDays or 3) then m.health -= (RATES.coCollapseHp or 20) end
      if gotW >= needW and gotF >= needF and gotH >= needH then dm += 2 end
      if m.task == "rest" then dm += 2 end
      if anyTask("care") and m.health < 100 then m.health = math.min(100, m.health + (if hasSkill("medic") then 8 else 5)) end
      -- rest, water and food: slow natural recovery when not sick or irradiated
      if gotW >= needW and gotF >= needF and disease == 0 and m.dose < RATES.sicknessDose and not (airBad and not pump) then m.health = math.min(100, m.health + 1.5) end
      -- air (computed once above): pump +1 morale; stale air -1 morale (headaches); bad air hurts
      if pump then dm += 1 end
      if airStale then dm -= 1 end
      if airBad then if pump then m.health = math.max(1, m.health - 3) else m.health -= (RATES.airHurtHp or 2) end end
      dm += math.clamp((if karma then karma.getValue() else 0) / 30, -2, 2)
      if disease > 0 and math.random() < 0.15 then m.health -= 10 end
      -- chronic illness: the dose needed depends on morale
      if m.illness ~= "" then
        local need = if m.morale >= 90 then 0 elseif m.morale >= 50 then 1 else 2
        local stock = if m.illness == "asthma" then "inhaler" else "meds"
        local got = math.min(pool[stock], need); pool[stock] -= got
        if got < need then m.health -= 15 * (need - got); dm -= 5 end
        -- asthma attacks: more likely on a day without the controller dose, with low morale or after dust came in
        if m.illness == "asthma" then
          local ch = 0.05 + (if got < need then 0.15 else 0) + (if m.morale < 50 then 0.05 else 0)
          if math.random() < ch then table.insert(events, "asthma:" .. m.name) end
        end
      end
      if m.dose > RATES.lethalDose then m.health -= 20 elseif m.dose > RATES.sicknessDose then m.health -= 5 end
      m.morale = math.clamp(m.morale + dm, 0, 100)
      if m.health <= 0 then
        m.alive = false; m.health = 0; deaths += 1
        recordFate(m, if gotW < needW then "thirst" elseif gotF < needF then "hunger" elseif m.dose > RATES.lethalDose then "radiation" elseif m.illness == "asthma" then "asthma" elseif disease > 0 then "disease" else "illness")
        addLog(m.name .. " " .. L("sim.died"))
        table.insert(events, "death:" .. m.name)
      end
    end
  end
  if disease > 0 then disease -= 1 end
  bodyDaily()
  -- alcohol disinfects wounds: it shortens the infection risk
  if disease > 0 and (pool.alcohol or 0) > 0 then pool.alcohol -= 1; disease = math.max(0, disease - 2) end
  -- smokers: half a pack a day, withdrawal hurts morale
  for _, m in ipairs(members) do
    if m.alive and m.smoker then
      if (pool.smoke or 0) >= 0.5 then pool.smoke -= 0.5 else m.morale = math.max(0, m.morale - 4) end
    end
  end
  -- the Iron Ravens: a trading partner if trusted (or allies), raiders if burned and they know where we are
  if day >= 8 and math.random() < 0.06 then
    local cm = go.Find("GameSession_Live"):GetComponent("ClueManager")
    local f = fm()
    if (cm.getFlag("bikers_allies") or trust("bikers") >= 0.5) and not (f and f.refusesTrade("bikers")) then table.insert(events, "trader:bikers")
    elseif cm.getFlag("bikers_burned") and cm.getFlag("bikers_know_shelter") then flags.raid = true; table.insert(events, "looters") end
  end
  for _, id in ipairs(TRAP_ORDER) do
    if traps[id] == "armed" and weather and weather.getRain() > 0.3 and math.random() < 0.2 then traps[id] = "sprung"; addLog(string.format(L("trap.rain"), L("trap." .. id))) end
  end
  if armedCount() > 0 and math.random() < 0.03 then
    local dmg, id = spring(nil)
    if dmg > 0 then if karma then karma.AddKarma(-8, "trap hurt a neighbor", true) end; addLog(string.format(L("trap.hitNeighbor"), L("trap." .. id))) end
  end
  -- the hydroponic farm starts giving fresh food after three weeks
  if flags.farm and day >= 21 then pool.foodReady += alive() * 0.4 end
  hydroTick(power)
  -- a liar among the refugees steals at night
  for _, m in ipairs(members) do
    if m.alive and m.liar and not m.stole and math.random() < 0.15 then
      m.stole = true; pool.foodReady *= 0.85; pool.water *= 0.9
      addLog(string.format(L("sim.thief"), m.name))
    end
  end
  radioTick()
  -- Mikko's coded broadcasts on the crank radio
  if (has("crank_radio") or pool.power > 0) then
    if day == 5 then flags.cache = true; addLog(L("sim.radio.cache")) end
    if day == 12 then flags.window = true; if state then state.set("radio.window", 1) end; addLog(L("sim.radio.window")) end
  end
  -- random events
  local d = day
  local fmc = fm()
  local pariah = fmc ~= nil and fmc.isLooterPath()
  -- refugees avoid a known looter collaborator
  if not pariah and d >= 3 and d <= 30 and math.random() < RATES.refugeeChance * (if smokeVisible() then 2 else 1) then table.insert(events, "refugees") end
  if pariah then if karma then karma.AddKarma(-1, "looter collaborator", false) end; fmc.add("community", -2, true) end
  -- survivors who want to trade: at the door, or on the radio if there is one
  if not pariah and d >= 5 and d <= 55 and math.random() < 0.07 then table.insert(events, if (has("crank_radio") or pool.power > 0) and math.random() < 0.5 then "trader:radio" else "trader:refugee") end
  local k = if karma then karma.getValue() else 0
  local chance = RATES.looterChance * (1 + math.max(0, -k) / 40) * (if fmc then fmc.attackMult() else 1)
  -- warning signs come a day before the attack (tracks, a scout watching the entrance)
  if flags.deterredUntil and d < flags.deterredUntil then chance = 0 end
  if flags.tribute then chance = chance * 1.3 end
  chance *= bodyLooterMul(d)
  if flags.siegeAt and d >= flags.siegeAt then flags.siegeAt = nil; table.insert(events, "looters")
  elseif not flags.siegeAt and d >= 4 and math.random() < chance then flags.siegeAt = d + 1; addLog(L(if math.random() < 0.5 then "sg.warn.tracks" else "sg.warn.scout")) end
end

function update()
  if not tm or not inv then return end
  day = math.floor((tm.getElapsedMinutes() - startMin) / 1440)
  if #members > 0 then radioTick() end
  if day ~= lastDay then
    if lastDay >= 0 then
      -- time can jump several days in one frame (acceleration, a slow frame): run every day in between
      local target = day
      for dd = math.max(lastDay + 1, target - 30), math.min(target, RATES.maxDays) do day = dd; dailyTick() end
      day = target
    end
    lastDay = day
    if state then
      state.set("shelter.day", day); state.set("shelter.alive", alive()); state.set("shelter.total", #members)
      lastTickMin = tm.getElapsedMinutes()
      local names = {}
      for _, mm in ipairs(members) do if mm.alive then table.insert(names, mm.name) end end
      state.set("group.alive", table.concat(names, ","))
      -- per person for the road: name:health:dose:child
      local stats = {}
      for _, mm in ipairs(members) do if mm.alive then table.insert(stats, string.format("%s:%d:%d:%d", mm.name, math.floor(mm.health), math.floor(mm.dose or 0), if (mm.name == "Diana" or mm.child) then 1 else 0)) end end
      state.set("group.stats", table.concat(stats, ";"))
      local dsum = 0; for _, m in ipairs(members) do dsum += m.dose end
      state.set("shelter.avgDose", if #members > 0 then dsum / #members else 0)
      state.set("shelter.deaths", deaths); state.set("shelter.pf", pf)
    end
  end
end

-- reads for the screen -----------------------------------------------------------
function getDay() return math.min(day, RATES.maxDays) end   -- the stay ends at day 60 (forced departure)
function maxDays() return RATES.maxDays end
function memberCount() return #members end
function aliveCount() return alive() end
-- a bulletproof vest for a companion: taken from the stockroom, else a spare one in Aaron's bag (never the one he wears).
-- Kept in the session ("vest.<name>" = armor points left). Returns "ok" | "none" | "has" | "dead" | "aaron".
function memberVest(name) return tonumber(state and state.get("vest." .. name) or 0) or 0 end
function giveVest(i)
  local m = members[i]
  if not m or not m.alive then return "dead" end
  if m.name == "Aaron" then return "aaron" end
  if memberVest(m.name) > 0 then return "has" end
  local spare = inv.count("aaron", "vest") - (if state.get("equip.torso") == "vest" then 1 else 0)
  if not inv.remove("shelter", "vest", 1) then
    if spare <= 0 or not inv.remove("aaron", "vest", 1) then return "none" end
  end
  state.set("vest." .. m.name, 100)
  return "ok"
end
function memberLine(i)
  local m = members[i]
  if not m then return "" end
  return m.name .. "|" .. math.floor(m.health) .. "|" .. math.floor(m.morale) .. "|" .. m.illness .. "|" .. m.task .. "|" .. math.floor(m.dose) .. "|" .. tostring(m.alive) .. "|" .. (m.skill or "")
end
function pool_(k) return pool[k] or 0 end
-- the heat source meals would use right now: "electric" | "fuel" | "none" (cold food only); days eaten cold so far
function cookSource() return if (pool.gen > 0 and flags.genOff ~= true) or pool.power > 0 then "electric" elseif pool.fuel > 0 then (if pool.fuel - (pool.solid or 0) <= 0.001 then "fire" else "fuel") else "none" end
-- carbon monoxide level: unvented fire days in a row (0 = clean air)
function coLevel() return flags.co or 0 end
function coldDays() return flags.coldDays or 0 end
function debugSetPool(k, v) pool[k] = v end
function daysOf(k)
  local n = math.max(1, alive())
  if k == "water" then return pool.water / (n * RATES.water) end
  if k == "food" then return (pool.foodReady + (if pool.fuel > 0 then math.min(pool.foodRaw, pool.fuel * n) else 0)) / (n * RATES.food) end
  if k == "hygiene" then return pool.hygiene / (n * RATES.hygiene) end
  return 0
end
function logLine(i) return log[i] or "" end
function nextEvent() if #events == 0 then return "" end; return table.remove(events, 1) end
function cycleTask(i)
  local m = members[i]
  if not m or not m.alive then return end
  local idx = 1
  for k, t in ipairs(TASKS) do if t == m.task then idx = k end end
  m.task = TASKS[idx % #TASKS + 1]
end

-- choices ------------------------------------------------------------------------
function acceptRefugees(yes)
  if armedCount() > 0 and math.random() < 0.25 then
    local dmg, id = spring(nil)
    if dmg > 0 then if karma then karma.AddKarma(-5, "trap hurt a refugee", true) end; addLog(string.format(L("trap.hitRefugee"), L("trap." .. id))) end
  end
  if yes then
    local n = math.random(1, 3)
    local rc = RATES.refugee or {}
    local function carry(t) if not t then return 0 end; return math.random(t[1], t[2]) end
    local bw, bf, bm = 0, 0, 0
    for i = 1, n do
      member(L("sim.refugee") .. " " .. (refugeesIn + i), "")
      members[#members].skill = SKILLS[math.random(1, #SKILLS)]
      members[#members].liar = math.random() < 0.3
      -- some arrive with a chronic condition (daily meds); each brings what they could carry (GameConfig RATES.refugee)
      if math.random() < (rc.illChance or 0.25) then members[#members].illness = if math.random() < 0.5 then "heart" else "diabetes" end
      bw += carry(rc.water); bf += carry(rc.food); bm += carry(rc.meds)
    end
    pool.water += bw; pool.foodReady += bf; pool.meds += bm
    addLog(string.format(L("sim.refBring"), bw, bf, bm))
    refugeesIn += n
    addService(1)
    if karma then karma.AddKarma(5, "took in refugees", true) end
    addLog(string.format(L("sim.refIn"), n))
  else
    if karma then karma.AddKarma(-5, "turned refugees away", true) end
    moraleAll(-((RATES.refugee or {}).refuseMorale or 3))   -- the group heard them knock
    addLog(L("sim.refOut"))
  end
end
-- looters at the door: the player picks how to answer
function defend(choice)
  attacks += 1
  local armed = (has("pistol") or has("shotgun")) and has("ammo")
  local k = if karma then karma.getValue() else 0
  local ok = false
  local raid = flags.raid
  flags.raid = false
  if raid then addLog(L("zone.raid")) end
  local bonus = 0
  for _, id in ipairs(TRAP_ORDER) do
    local t = TRAPS[id]
    if traps[id] == "armed" then
      if t.alarm then bonus += 0.25; addLog(L("trap.alarmRang"))
      elseif math.random() > 0.3 then bonus += t.power; traps[id] = "sprung"; addLog(string.format(L("trap.hitLooter"), L("trap." .. id)))
      else addLog(string.format(L("trap.spotted"), L("trap." .. id))) end
    end
  end
  if raid then bonus -= 0.25 end   -- an armed biker crew is far harder to stop
  local cmD = go.Find("GameSession_Live"):GetComponent("ClueManager")
  if cmD and cmD.getFlag("bikers_allies") and not raid then bonus += 0.2; addLog(L("sg.bikersHelp")) end
  if math.random() < bonus then addLog(L("trap.repelled")); flags.deterredUntil = day + (RATES.raidQuietRepelled or 7); return "ok" end   -- repelled by the traps
  if choice == "barricade" then ok = flags.shield or inv.count("shelter", "lumber") > 0 or math.random() < 0.4
  elseif choice == "negotiate" then ok = math.random() < 0.35 + k / 200; pool.foodReady *= 0.9
  elseif choice == "fight" then ok = armed and math.random() < (if anyTask("guard") then 0.85 else 0.6)
    if not ok or math.random() < 0.3 then for _, m in ipairs(members) do if m.alive and m.name == "Aaron" then m.health -= 25 end end end
    if ok and karma then karma.AddKarma(-3, "shot at looters", true) end
  else ok = math.random() < 0.5 end
  if ok then addLog(L("sim.loot." .. choice .. ".ok")); flags.deterredUntil = day + (RATES.raidQuietRepelled or 7); return "ok" end   -- repelled by the defence choice
  local loss = 0.3
  pool.water *= (1 - loss); pool.foodReady *= (1 - loss); pool.foodRaw *= (1 - loss)
  flags.deterredUntil = day + (RATES.raidQuietRobbed or 4)   -- after a robbery the looters stay away (4 days)
  addLog(L("sim.loot.robbed"))
  return "robbed"
end
-- the day until which no new attack is rolled (0 = none)
function raidQuietUntil() return flags.deterredUntil or 0 end
function looterAttack()
  attacks += 1
  local armed = (has("pistol") or has("shotgun")) and has("ammo")
  local guarded = anyTask("guard")
  if guarded and armed then addLog(L("sim.loot.repelled")); flags.deterredUntil = day + (RATES.raidQuietRepelled or 7); return "repelled" end   -- armed guard: same quiet days
  local loss = if guarded then 0.15 else 0.35
  pool.water *= (1 - loss); pool.foodReady *= (1 - loss); pool.foodRaw *= (1 - loss)
  for _, m in ipairs(members) do
    if m.alive and math.random() < 0.3 then
      -- a companion's vest takes part of the blow and wears out
      local dmg, v = 20, memberVest(m.name)
      local c0 = go.Find("GameSession_Live"); c0 = c0 and c0:GetComponent("GameConfig")
      if v > 0 then local a = math.min(v, dmg * ((c0 and c0.num("companionVestShare")) or 0.6)); state.set("vest." .. m.name, v - a); dmg -= a end
      m.health -= dmg
    end
  end
  flags.deterredUntil = day + (RATES.raidQuietRobbed or 4)   -- after a robbery the looters stay away (4 days)
  addLog(L("sim.loot.robbed"))
  return "robbed"
end
-- what to do with a body (GameConfig RATES.body): bury it outside (Aaron 1 h outside = dose), bag it in the airlock
-- (the smell grows every day, disease risk from day 7, dry after 21 days), leave it outside (morale, draws scavengers),
-- seal it in the storeroom, seal it in a vehicle (short trip out, needs a car), burn it (fuel + 1 h outside, smoke seen
-- for days draws looters and refugees) or keep it wrapped inside
local BODY_OPTIONS = { "bury", "airlock", "outside", "seal", "vehicle", "burn", "keep" }
local lastBody = ""
local function bodyCfg() return RATES.body or {} end
local function aaronOut(hours)
  local h = hoursAfter(); local d = doseBetween(h, h + hours)
  for _, m in ipairs(members) do if m.alive and m.name == "Aaron" then m.dose += d end end
  return d
end
function bodyOptions() return table.concat(BODY_OPTIONS, ",") end
function canBody(choice)
  if choice == "vehicle" then return inv.hasCar() or (state ~= nil and state.get("vault.vehicle") ~= nil) end
  if choice == "burn" then return pool.fuel >= (bodyCfg().burnFuel or 2) end
  return true
end
function handleBody(choice)
  if not canBody(choice) then return false end
  local c = bodyCfg()
  if choice == "bury" then addLog(string.format(L("sim.body.bury"), math.floor(aaronOut(1))))
  elseif choice == "airlock" then flags.bodyAirlock = 0; flags.smell = 1; moraleAll(-5); addLog(L("sim.body.airlock"))
  elseif choice == "outside" then aaronOut(0.1); flags.bodyOutsideUntil = day + (c.outsideDays or 10); moraleAll(-(c.outsideMorale or 10)); addLog(L("sim.body.outside"))
  elseif choice == "seal" then disease = math.max(disease, 10); moraleAll(-15); addLog(L("sim.body.seal"))
  elseif choice == "vehicle" then local d = aaronOut((c.vehicleMinutes or 20) / 60); moraleAll(-(c.vehicleMorale or 8)); addLog(string.format(L("sim.body.vehicle"), math.floor(d)))
  elseif choice == "burn" then
    pool.fuel -= (c.burnFuel or 2)
    local d = aaronOut(c.burnHours or 1)
    flags.smokeUntil = day + (c.burnSmokeDays or 3); moraleAll(-(c.burnMorale or 10))
    addLog(string.format(L("sim.body.burn"), math.floor(d)))
  else
    disease = math.max(disease, 20)
    for _, m in ipairs(members) do if m.alive then m.morale = math.max(0, m.morale - 25); if math.random() < 0.2 then m.health -= 10 end end end
    addLog(L("sim.body.keep"))
  end
  lastBody = choice
  return true
end
-- looters (and refugees) notice a body left outside or the smoke of a pyre
function bodyLooterMul(d)
  local c = bodyCfg(); d = d or day
  local mul = 1
  if flags.bodyOutsideUntil and d < flags.bodyOutsideUntil then mul *= (c.outsideLooterMul or 1.5) end
  if flags.smokeUntil and d < flags.smokeUntil then mul *= (c.burnLooterMul or 2) end
  return mul
end
function smokeVisible() return flags.smokeUntil ~= nil and day < flags.smokeUntil end
function getSmell() return flags.smell or 0 end
-- Diana (8) after a death: tell her (grief now) or hide it (each day she may find out, more often with the smell)
function dianaPresent(deadName) for _, m in ipairs(members) do if m.alive and m.name == "Diana" and deadName ~= "Diana" then return true end end; return false end
function tellDiana(tell)
  local c = bodyCfg()
  for _, m in ipairs(members) do
    if m.alive and m.name == "Diana" then
      if tell then m.morale = math.max(0, m.morale - (c.tellMorale or 15)); flags.dianaHidden = nil; addLog(L("sim.diana.told"))
      else flags.dianaHidden = true; addLog(L("sim.diana.hidden")) end
    end
  end
end
function dianaHidden() return flags.dianaHidden == true end
function bodyDaily()   -- global: dailyTick (above) calls it
  local c = bodyCfg()
  if flags.bodyAirlock then
    flags.bodyAirlock += 1
    local s = flags.bodyAirlock
    if s >= (c.airlockDays or 21) then flags.bodyAirlock = nil; flags.smell = 0; addLog(L("sim.body.airlockDone"))
    else
      flags.smell = 1 + math.floor(s / (c.airlockSmellEvery or 3))
      moraleAll(-flags.smell)
      if s >= (c.airlockDiseaseDay or 7) then disease = math.max(disease, 2) end
      addLog(string.format(L("sim.body.smell"), flags.smell))
    end
  end
  if flags.smokeUntil and day < flags.smokeUntil then addLog(L("sim.body.smoke")) end
  if flags.dianaHidden then
    local p = if (flags.smell or 0) > 0 then (c.hideFindSmell or 0.4) else (c.hideFind or 0.15)
    if math.random() < p then
      flags.dianaHidden = nil; flags.dianaFound = (flags.dianaFound or 0) + 1
      for _, m in ipairs(members) do if m.alive and m.name == "Diana" then m.morale = math.max(0, m.morale - (c.foundMorale or 30)) end end
      if karma then karma.AddKarma(-3, "hid a death from Diana", true) end
      addLog(L("sim.diana.found"))
    end
  end
end
-- an outing: who goes, where, how long; returns dose taken
-- SPOTS: tuning in GameConfig tune("shelter").SPOTS (declared at the top)
function outing(i, spot, hours)
  local m = members[i]
  if not m or not m.alive then return -1 end
  local h = hoursAfter()
  if not groupTold and m.name ~= "Aaron" and armedCount() > 0 and math.random() < 0.15 then
    local dmg, id = spring(m)
    if dmg > 0 then addLog(string.format(L("trap.hitMember"), m.name, L("trap." .. id))) end
  end
  local d = doseBetween(h, h + hours) * (if has("n95") then 0.9 else 1) * (if flags.kfm then 0.8 else 1) * (if m.skill == "scout" then 0.85 else 1)
  m.dose += d
  local loot = SPOTS[spot] or {}
  local luck = math.clamp(hours / 3, 0.3, 1.5) * (0.5 + math.random()) * (if m.skill == "scout" then 1.4 else 1)
  if spot == "cache" then if not flags.cache or flags.cacheDone then return -1 end; flags.cacheDone = true; luck = 1 end
  -- the group holding this zone: fair and helpful if they trust us, an ambush on the way if not
  local fac = ZONES[spot] or ""
  if fac ~= "" then
    local tr = trust(fac)
    local f = fm()
    if tr >= 0.6 then luck *= 1.25; addLog(string.format(L("zone.friendly"), L("zone." .. fac)))
    elseif tr < 0.4 and math.random() < (if f then f.ambushChance(fac) else 0.3) then m.health -= 25; addLog(string.format(L("zone.ambush"), L("zone." .. fac), m.name)) end
  end
  pool.water += (loot.water or 0) * luck; pool.foodReady += (loot.food or 0) * luck; pool.hygiene += (loot.hygiene or 0) * luck
  pool.meds += math.floor((loot.meds or 0) * luck); pool.inhaler += math.floor((loot.inhaler or 0) * luck); pool.dirty += (loot.dirty or 0) * luck
  tm.skipMinutes(hours * 60)
  addLog(string.format(L("sim.outing"), m.name, L("sim.spot." .. spot), math.floor(d)))
  return d
end
-- simple crafting: water filter from sand/charcoal, extra hygiene from cloth
-- FEMA / Kearny (Nuclear War Survival Skills) improvements, each made once
function craft(recipe)
  local ray = false
  for _, m in ipairs(members) do if m.alive and m.name == "Ray" then ray = true end end
  -- Ray, the old engineer, improvises the missing parts
  local function take(id) if inv.count("shelter", id) > 0 then inv.remove("shelter", id, 1); return true end; return ray end
  -- KAP (Kearny air pump): lumber frame + plastic tape + a tarp flap; Ray improvises missing parts
  if recipe == "kap" and not flags.kap and (ray or (inv.count("shelter", "lumber") > 0 and inv.count("shelter", "plastic_tape") > 0 and inv.count("shelter", "tarp") > 0)) then
    take("lumber"); take("plastic_tape"); take("tarp"); flags.kap = true; flags.kapFilter = 100; flags.kapClogWarned = false; addLog(L("sim.craft.kap")); return true end
  -- new cloth intake filter for the pump (a tarp strip or first-aid gauze)
  if recipe == "kap_filter" and flags.kap and (flags.kapFilter or 100) < 100 and (take("tarp") or take("first_aid")) then
    flags.kapFilter = 100; flags.kapClogWarned = false; addLog(L("sim.craft.kap_filter")); return true end
  if recipe == "vent" then openVent(); return true end
  if recipe == "hydro" then if not flags.hydro then return plantHydro() end; return harvestHydro() > 0 end
  if recipe == "toilet" and not flags.toilet and take("plastic_tape") then flags.toilet = true; addLog(L("sim.craft.toilet")); return true end
  if recipe == "shield" and not flags.shield and inv.count("shelter", "shovel") > 0 then
    flags.shield = true; pf = math.min(1000, pf * 2); tm.skipMinutes(16 * 60); addLog(L("sim.craft.shield")); return true end
  if recipe == "kfm" and not flags.kfm and (take("plastic_tape") or take("first_aid")) then flags.kfm = true; addLog(L("sim.craft.kfm")); return true end
  if recipe == "heater" and not flags.heater and (sm.getChosen() == "basement" or sm.getChosen() == "ray_bunker") then flags.heater = true; pool.water += 150; addLog(L("sim.craft.heater")); return true end
  return craftBasic(recipe)
end
function craftDone(recipe) return flags[recipe] == true end
function hasFlag(f) return flags[f] == true end
function craftBasic(recipe)
  if recipe == "filter" and inv.count("shelter", "charcoal") > 0 then inv.remove("shelter", "charcoal", 1); pool.fuel = math.max(0, pool.fuel - 6); pool.filter += 200; addLog(L("sim.craft.filter")); return true end
  if recipe == "radio_power" and pool.power <= 0 and has("crank_radio") then pool.power += 3; addLog(L("sim.craft.radio")); return true end
  if recipe == "rain" and doseRateOutside() < 5 then pool.dirty += 40; addLog(L("sim.craft.rain")); return true end
  return false
end
function getDeaths() return deaths end
-- traps ---------------------------------------------------------------------------
function trapList() return table.concat(TRAP_ORDER, ",") end
function trapState(id) return traps[id] or "none" end
function trapNeeds(id) return table.concat(TRAPS[id] and TRAPS[id].needs or {}, ",") end
function isGroupTold() return groupTold end
function setGroupTold(b) groupTold = b end
function armedCount() local n = 0; for _, st in pairs(traps) do if st == "armed" then n += 1 end end; return n end
local function needCount(t)
  local c = {}
  for _, it in ipairs(t.needs) do c[it] = (c[it] or 0) + 1 end
  return c
end
-- set or re-arm a trap: takes the items (the shovel is kept), costs outdoor time and dose for Aaron
function setTrap(id)
  local t = TRAPS[id]
  if not t or traps[id] == "armed" then return "busy" end
  local c = needCount(t)
  for it, n in pairs(c) do if inv.count("shelter", it) < n then return "missing" end end
  for it, n in pairs(c) do if not (t.keep and t.keep[it]) then inv.remove("shelter", it, n) end end
  local h = hoursAfter()
  local d = doseBetween(h, h + t.hours)
  for _, m in ipairs(members) do if m.alive and m.name == "Aaron" then m.dose += d end end
  tm.skipMinutes(math.floor(t.hours * 60))
  traps[id] = "armed"
  addLog(string.format(L("trap.set"), L("trap." .. id), math.floor(d)))
  return "ok"
end
-- a trap goes off on someone: returns the damage
spring = function(victim)
  for _, id in ipairs(TRAP_ORDER) do
    local t = TRAPS[id]
    if traps[id] == "armed" and t.dmg > 0 then
      traps[id] = "sprung"
      if victim then victim.health -= t.dmg; if t.infect and math.random() < 0.3 then disease = math.max(disease, 7) end end
      return t.dmg, id
    end
  end
  return 0, nil
end

-- official emergency broadcasts, checked continuously so day 0 is heard as soon as the door is sealed
function radioTick()
  -- official emergency broadcasts (Emergency Alert System) on any radio: crank radio or power
  local BROADCASTS = { [0] = "eas", [1] = "stay", [3] = "water", [7] = "ki_end", [10] = "corridor", [14] = "move", [30] = "triage" }
  local hasRadio = has("crank_radio") or pool.power > 0
  -- every broadcast up to today, in order (time can jump several days at once)
  for bd = 0, day do
  local b = BROADCASTS[bd]
  if b and not flags["bc_" .. b] then
    if hasRadio then
      flags["bc_" .. b] = true
      if b == "eas" then flags.kiOrder = true end
      if b == "ki_end" then flags.kiOrder = false end
      if b == "corridor" and state then state.set("radio.corridor", 1) end
      addLog(L("bc.log." .. b))
      table.insert(events, "radio:" .. b)   -- every broadcast opens the EAS screen
    elseif bd == 0 and not flags.bc_silence then
      flags.bc_silence = true
      addLog(L("bc.silence"))
    end
  end
  end
end
-- a new fallout event (west wind) clogs the pump's intake filter
function pushEvent(e)
  table.insert(events, e)
  if e == "radio:wind" and flags.kap then flags.kapFilter = math.max(0, (flags.kapFilter or 100) - 40); addLog(L("sim.kap.clog")) end
end
function getAir() return flags.air or 100 end
function getKapFilter() return flags.kapFilter or 100 end
function addLogLine(s) addLog(s) end
-- what the group carries on the road: up to 10 L of water and 3 days of food each
function tripPack()
  local n = math.max(1, alive())
  local f = math.min(pool.foodReady + math.min(pool.foodRaw, pool.fuel * n), n * 3)
  return math.min(pool.water, n * 10), f
end
-- one value each: several values do not cross between scripts
function tripWater() local w, _ = tripPack(); return w end
function tripFood() local _, f = tripPack(); return f end
-- supplies for the road (about two days with detours): what is missing, "" when the group is ready
function tripShort()
  local n = math.max(1, alive())
  local miss = {}
  if pool.water < n * 8 then table.insert(miss, "water") end
  if pool.foodReady + math.min(pool.foodRaw, pool.fuel * n) < n * 2 then table.insert(miss, "food") end
  local drive = inv.hasCar() or (state and state.get("vault.vehicle"))
  local fuelItems = inv.count("shelter", "gasoline") + inv.count("shelter", "diesel") + inv.count("shelter", "ethanol")
  if drive and not (state and (state.get("car.van") or state.get("vault.vehicle"))) and fuelItems <= 0 then table.insert(miss, "fuel") end
  return table.concat(miss, ",")
end
-- a live asthma attack: rescue puff, or calming that works half the time
function treatAsthma(name, how)
  for _, m in ipairs(members) do
    if m.name == name and m.alive then
      local ok = false
      if how == "rescue" and (pool.rescue or 0) > 0 then pool.rescue -= 1; ok = true
      elseif how == "calm" then ok = math.random() < 0.5 end
      if not ok then m.health -= 35; m.morale = math.max(0, m.morale - 10) end
      if m.health <= 0 then m.alive = false; m.health = 0; deaths += 1; recordFate(m, "asthma"); addLog(m.name .. " " .. L("sim.died")) end
      addLog(L(if ok then "asth.ok" else "asth.bad"))
      return ok
    end
  end
  return false
end
function rescueLeft() return pool.rescue or 0 end
-- the water valve: ration per person per day (4 L normal, 3 L tight, 2 L strict)
function getRation() return flags.ration or RATES.water end
function cycleRation() local r = getRation(); flags.ration = if r >= 4 then 3 elseif r >= 3 then 2 else 4; return flags.ration end
function waterDays() local n = math.max(1, alive()); return pool.water / (n * getRation()) end
-- the generator: on or off (off saves diesel, no power for light, radio or air pump)
function isGenOn() return flags.genOff ~= true end
function toggleGen() flags.genOff = not (flags.genOff == true); return isGenOn() end
function genDays() return pool.gen / math.max(0.01, RATES.genFuel) end
-- potassium iodide for the children: one tablet each for today. On day 0 it only works fully if
-- given within 6 hours of the strike (before the plume arrives); later it protects half as well.
function kiAlertActive() return day <= 7 end
function kiOrdered() return flags.kiOrder == true end
function kiTablets() return pool.ki or 0 end
function giveKI()
  local kids = {}
  for _, m in ipairs(members) do if m.alive and (m.name == "Diana" or m.child) then table.insert(kids, m) end end
  if #kids == 0 then return "nokids" end
  if (flags.kiUntil or -1) - tm.getElapsedMinutes() > 720 then return "already" end
  if (pool.ki or 0) < #kids then return "none" end
  pool.ki -= #kids
  flags.kiUntil = tm.getElapsedMinutes() + 1440   -- one tablet protects for about 24 hours
  flags.kiLate = (day == 0 and hoursAfter() > 6)
  if state then state.set("ki.days", (tonumber(state.get("ki.days") or 0) or 0) + 1) end
  return if flags.kiLate then "late" else "ok"
end
function setMorale(name, v) for _, m in ipairs(members) do if m.name == name then m.morale = v end end end
function memberHealth(name) for _, m in ipairs(members) do if m.name == name then return m.health end end; return -1 end
-- trust of the survivor community (0..1): karma plus the services Aaron gave (help, care, shared supplies)
fm = function() local s = go.Find("GameSession_Live"); return s and s:GetComponent("FactionManager") end
function trust(fac)
  local f = fm()
  local sv = tonumber(state and state.get("community.services") or 0) or 0
  if f then return math.clamp(f.trust(fac or "community") + (if (fac or "community") == "community" then sv * 0.06 else 0), 0, 1) end
  local k = if karma then karma.getValue() else 0
  return math.clamp(0.4 + k / 100 + sv * 0.06, 0, 1)
end
function addService(n) if state then state.set("community.services", (tonumber(state.get("community.services") or 0) or 0) + (n or 1)) end end
-- barter in the shelter: stocks as trade units (water 20 L, food / fuel / hygiene in person-days)
-- UNIT: tuning in GameConfig tune("shelter").UNIT (declared at the top)
local POOLKEY = { water = "water", food = "foodReady", meds = "meds", inhaler = "inhaler", fuel = "fuel", hygiene = "hygiene", power = "power", alcohol = "alcohol", ethanol = "gen", smoke = "smoke" }
function tradeList()
  local out = {}
  for _, k in ipairs({ "water", "food", "meds", "inhaler", "fuel", "hygiene", "power", "alcohol", "smoke" }) do
    local n = math.floor((pool[POOLKEY[k]] or 0) / UNIT[k])
    if n > 0 then table.insert(out, k .. ":" .. n) end
  end
  return table.concat(out, ",")
end
function tradeApply(k, n)
  if k == "ammo" then if n > 0 then inv.add("shelter", "ammo", n) else inv.remove("shelter", "ammo", -n) end; return end
  if POOLKEY[k] then pool[POOLKEY[k]] = math.max(0, (pool[POOLKEY[k]] or 0) + n * UNIT[k]) end end
-- rebuilds the group and stocks from the session (used by tests and after loading)
function restart() flags = {}; lastTickMin = nil; members = {}; log = {}; events = {}; lastDay = -1; deaths = 0; start() end
function getRefugees() return refugeesIn end
function getPF() return pf end

-- test hooks (fast-forward checks; nothing in play calls them) --------------------------------
-- a stocked shelter of n people in shelter id (basement, cave, ray_bunker...), pump optional
function debugSetup(id, n, withKap)
  shelterId = id; pf = sm.pf(id); cold = sm.isCold(id)
  members = {}
  local names = { "Aaron", "Hannah", "Devon", "Claire", "Ray", "Diana", "Mia", "Leo", "Sam", "Ana" }
  for i = 1, n do member(names[i] or ("P" .. i), "") end
  pool.water = 9000; pool.foodReady = 2000; pool.foodRaw = 0; pool.hygiene = 2000; pool.power = 200; pool.gen = 0; pool.meds = 200; pool.dirty = 0; pool.fuel = 0
  flags = { air = 100, kapFilter = 100, kap = withKap == true, deterredUntil = 999 }
  events = {}; disease = 0
  startMin = tm.getElapsedMinutes(); day = 0; lastDay = 0
  if state then state.set("strike.applied", true) end
end
function debugSetAir(v) flags.air = v end
function debugSetTask(name, t) for _, m in ipairs(members) do if m.name == name then m.task = t end end end
function debugSetRetina(name, on) for _, m in ipairs(members) do if m.name == name then m.retina = on == true end end end
function memberMorale(name) for _, m in ipairs(members) do if m.name == name then return m.morale end end; return -1 end
function memberDose(name) for _, m in ipairs(members) do if m.name == name then return m.dose end end; return -1 end
function debugArmTraps(csv) for t in string.gmatch(csv, "[^,]+") do traps[t] = "armed" end; return armedCount() end
function debugTrapStates() local o = {}; for _, t in ipairs(TRAP_ORDER) do table.insert(o, t .. "=" .. (traps[t] or "none")) end; return table.concat(o, ",") end
-- runs n whole shelter days at once (the real dailyTick), keeping the clock-based day in step
function debugDays(n)
  for i = 1, n do day += 1; dailyTick() end
  startMin = tm.getElapsedMinutes() - day * 1440; lastDay = day
  return day
end
function debugEvents() return table.concat(events, ";") end
function debugClearEvents() events = {} end
function debugKill(name) for _, m in ipairs(members) do if m.name == name and m.alive then m.alive = false; m.health = 0; deaths += 1; table.insert(events, "death:" .. m.name) end end end
function debugAddMember(name, illness) member(name, illness or "") end
function debugFlag(k) local v = flags[k]; if type(v) == "table" then return "table" end; return v end
function debugPool(k) return pool[k] or 0 end
function debugDisease() return disease end
function memberCountAlive() return alive() end
function memberSkills() local o = {}; for _, m in ipairs(members) do table.insert(o, m.name .. ":" .. (m.skill or "") .. ":" .. m.illness) end; return table.concat(o, ",") end
