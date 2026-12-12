-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Road trip to JBLM
-- Inputs (inspector properties): none
-- API (functions other scripts call): aliveCount, avgHealth, hurtGroup, isActive, leaveDay, hostileChance,
--   vehicle, dose, water, food, rateNow, slot, rollCarState, canRepair, begin, leaveMap, night, addDose,
--   consume, addSupplies, card, arrive, testTeleport, testOnGround, arrested
-- Events / hooks: onFoot
-- Talks to: ClueManager, Combat, EndingUI, FactionManager, FalloutWind, GameConfig, Hud, Inventory,
--   KarmaManager, ListPanel, Localization, SceneLoader, SessionState, TimeManager
-- Config keys read: empDead, empNorthwestShift, empRepair, empRestart, empRun, roadDeposition, roadEarlyHot,
--   roadShortMult
-- Session keys (SessionState): car.parkX, car.parkZ, car.van, emp.carState, group.alive, group.fates,
--   group.stats, health, journey.dose, journey.leaveDay, journey.saved, trip.abandoned, trip.active,
--   trip.dose, trip.food, trip.leaveDay, trip.members, trip.route, trip.short, trip.slot, trip.vehicle,
--   trip.water, vault.vehicle
-- ──────────────────────────────────────────────────
local function strikeMin() local s0 = go.Find("GameSession_Live"); local t0 = s0 and s0:GetComponent("TimeManager"); return if t0 then t0.strikeMin() else 10075 end
-- RoadTrip: the journey from the shelter to the JBLM triage center (South Tacoma -> I-5 or Lakewood
-- -> night bivouac -> detour -> army checkpoint), about 25 km and two days on foot, a few hours by
-- vehicle. Lives on the Game Session so it carries the trip across the map scenes:
--  * the clock: each map is half a day on foot (07:00 and 13:00), the night is spent at a bivouac
--  * the dose of each map: outside rate when it is crossed (fallout decay) x hours outside x how
--    exposed the route is x how early the group left (uncleared hot zones) x supplies x wind
--  * the supplies carried (water, food), the vehicle, the group's health and dose
--  * hostile events (looters, ambushes, faction attacks) get rarer as the army secures the roads:
--    certain up to day 15, none at day 60
-- Between maps a short card shows the day, the group, the dose so far and what is left.
local state, tm, inv, loc, hud, lp, cfg, fm, cm, karma, ending, loader, combat
local pendingScene = nil
local cardOpen = false
local cardT = 0
local function L(k) return if loc then loc.t(k) else k end
local function num(k, d) local v = cfg and cfg.num(k); return if v then v else d end

function start()
  state = go:GetComponent("SessionState"); tm = go:GetComponent("TimeManager"); inv = go:GetComponent("Inventory")
  loc = go:GetComponent("Localization"); cfg = go:GetComponent("GameConfig"); fm = go:GetComponent("FactionManager")
  cm = go:GetComponent("ClueManager"); karma = go:GetComponent("KarmaManager"); loader = go:GetComponent("SceneLoader"); combat = go:GetComponent("Combat")
  local h = go.transform:Find("Session UI/HUD")
  hud = h and h.gameObject:GetComponent("Hud")
  local pc = h and h:Find("PanelController")
  lp = pc and pc.gameObject:GetComponent("ListPanel"); ending = pc and pc.gameObject:GetComponent("EndingUI")
end

-- ------------------------------------------------------------------ group --------------------
local function members()
  local t = {}
  for e in string.gmatch(state.get("trip.members") or "", "[^;]+") do
    local nm, hp, d, ch = string.match(e, "([^:]+):([%d%.%-]+):([%d%.]+):(%d)")
    if nm then table.insert(t, { name = nm, hp = tonumber(hp) or 100, dose = tonumber(d) or 0, child = ch == "1" }) end
  end
  return t
end
local function saveMembers(t)
  local o = {}
  for _, m in ipairs(t) do table.insert(o, string.format("%s:%.1f:%.1f:%d", m.name, m.hp, m.dose, if m.child then 1 else 0)) end
  state.set("trip.members", table.concat(o, ";"))
end
function aliveCount() local n = 0; for _, m in ipairs(members()) do if m.hp > 0 then n += 1 end end; return n end
function avgHealth() local s, n = 0, 0; for _, m in ipairs(members()) do if m.hp > 0 then s += m.hp; n += 1 end end; return if n > 0 then s / n else 0 end
function hurtGroup(amount) local t = members(); for _, m in ipairs(t) do if m.hp > 0 and m.name ~= "Aaron" then m.hp = math.max(1, m.hp - amount) end end; saveMembers(t) end

-- ------------------------------------------------------------------ numbers ------------------
function isActive() return state.get("trip.active") == true end
function leaveDay() return tonumber(state.get("trip.leaveDay") or 0) or 0 end
function hostileChance() local d = leaveDay(); if d <= 15 then return 1 end; return math.clamp((60 - d) / 45, 0, 1) end
function vehicle() return state.get("trip.vehicle") or "" end
function onFoot() return vehicle() == "" end
function dose() return tonumber(state.get("trip.dose") or 0) or 0 end
function water() return tonumber(state.get("trip.water") or 0) or 0 end
function food() return tonumber(state.get("trip.food") or 0) or 0 end
local function hoursSince() return math.max(1, (tm.getElapsedMinutes() - strikeMin()) / 60) end
function rateNow()
  local r = 1000 * hoursSince() ^ -1.2
  local fw = go:GetComponent("FalloutWind")
  if fw then r = r * fw.todayFactor() end
  return r
end
local function earlyFactor() return 1 + num("roadEarlyHot", 3) * math.max(0, (14 - leaveDay()) / 10) end
local function scout() return if cm and cm.getFlag("bikers_allies") then 0.7 else 1 end
-- slot: 1 = day 1 morning, 2 = day 1 afternoon, 3 = day 2 morning, 4 = day 2 afternoon
function slot() return tonumber(state.get("trip.slot") or 1) or 1 end
local function goToHour(h)
  local now = tm.getHourFloat()
  local dh = (h - now) % 24
  if dh > 0.01 then tm.skipMinutes(dh * 60) end
end

-- ------------------------------------------------------------------ trip steps ---------------
-- the car's state after the pulse; worse toward the northwest (Kitsap), where it was parked
function rollCarState()
  local x = tonumber(state.get("car.parkX") or -42.7) or -42.7   -- Aaron's car, Main St parking lane
  local z = tonumber(state.get("car.parkZ") or 9.75) or 9.75
  local nw = math.clamp(((-x) / 150 + (z + 130) / 190) / 2, 0, 1)
  local run, restart, repair, dead = num("empRun", 0.6), num("empRestart", 0.25), num("empRepair", 0.1), num("empDead", 0.05)
  local moved = run * num("empNorthwestShift", 0.25) * nw
  run -= moved; restart += moved * 0.4; repair += moved * 0.35; dead += moved * 0.25
  local roll = math.random() * (run + restart + repair + dead)
  if roll < run then return "runs" elseif roll < run + restart then return "restart" elseif roll < run + restart + repair then return "repair" end
  return "dead"
end
-- a fuse, a relay or a battery swap: an engineer in the group, or a spare battery
function canRepair()
  if inv.count("shelter", "car_battery") + inv.count("home", "car_battery") + inv.count("aaron", "car_battery") > 0 then return true end
  for _, m in ipairs(members()) do if m.name == "Devon" and m.hp > 0 then return true end end
  return false
end
-- from the shelter: what the group can carry, the vehicle, then the first map
function begin(day, carriedWater, carriedFood)
  state.set("trip.active", true); state.set("trip.leaveDay", day); state.set("trip.dose", 0); state.set("trip.slot", 1)
  state.set("trip.water", carriedWater); state.set("trip.food", carriedFood); state.set("trip.short", "")
  state.set("trip.route", ""); state.set("trip.abandoned", false)
  -- the group as it leaves the shelter
  local t = {}
  for e in string.gmatch(state.get("group.stats") or "Aaron:100:0:0", "[^;]+") do
    local nm, hp, d, ch = string.match(e, "([^:]+):(%d+):(%d+):(%d)")
    if nm then table.insert(t, { name = nm, hp = tonumber(hp) or 100, dose = tonumber(d) or 0, child = ch == "1" }) end
  end
  saveMembers(t)
  -- vehicle: the carbureted van and the vault vehicle shrug off the EMP; a modern car may not
  local v = ""
  local empNote = ""
  if state.get("vault.vehicle") then v = "vault"
  elseif state.get("car.van") and inv.hasCar() then v = "van"
  elseif inv.hasCar() then
    -- a modern car after the pulse (EMP Commission tests: most kept running or restarted)
    local st = state.get("emp.carState")
    if st == nil then st = rollCarState(); state.set("emp.carState", st) end
    if st == "runs" then v = "car"
    elseif st == "restart" then v = "car"; empNote = L("trip.empRestart"); tm.skipMinutes(45)
    elseif st == "repair" then
      if canRepair() then v = "car"; empNote = L("trip.empRepaired"); tm.skipMinutes(120) else empNote = L("trip.empRepairNo") end
    else empNote = L("trip.empDead") end
  end
  state.set("trip.vehicle", v)
  goToHour(7)
  card("Road1_SouthTacoma", empNote)
end
-- leaving a map: dose and supplies for the time it took, then the card and the next map
function leaveMap(nextScene, hoursFoot, hoursCar, exposure, carOk, note)
  local foot = onFoot()
  local extraNote = note or ""
  if not foot and not carOk then
    -- the way ahead cannot be driven: the vehicle stays behind
    state.set("trip.vehicle", ""); state.set("trip.abandoned", true); foot = true
    extraNote = (if extraNote ~= "" then extraNote .. "  " else "") .. L("trip.leftCar")
  end
  local hours = if foot then hoursFoot else hoursCar
  addDose(hours, exposure)
  consume(hours / 6)
  local s = slot()
  if foot then
    -- half a day per map on foot
    if s == 1 then goToHour(13) elseif s == 3 then goToHour(13) end
    if s == 2 then
      -- the night: bivouac on foot
      state.set("trip.slot", 3)
      card("Road_Bivouac", extraNote); return
    end
  else
    tm.skipMinutes(hoursCar * 60)
  end
  if nextScene == "Road_Bivouac" and not foot then nextScene = "Road3_Detour" end
  state.set("trip.slot", math.min(4, s + 1))
  card(nextScene, extraNote)
end
-- the night at the bivouac: where they sleep (shielding), what the night cost
function night(sleepFactor, hpCost, note)
  addDose(10, sleepFactor)
  consume(1)
  hurtGroup(hpCost)
  goToHour(7)
  state.set("trip.slot", 3)
  card("Road3_Detour", note or "")
end
function addDose(hours, exposure)
  local short = state.get("trip.short") ~= "" and state.get("trip.short") ~= nil
  local d = rateNow() * num("roadDeposition", 4.3) * hours * exposure * earlyFactor() * scout() * (if short then num("roadShortMult", 2.25) else 1)
  state.set("trip.dose", dose() + d)
  local t = members(); for _, m in ipairs(t) do if m.hp > 0 then m.dose += d end end; saveMembers(t)
  return d
end
-- water 2 L and food 0.5 per person for each half day; running short hurts and slows the group
function consume(halfDays)
  local n = math.max(1, aliveCount())
  local w, f = water() - n * 2 * halfDays, food() - n * 0.5 * halfDays
  local miss = {}
  if w < 0 then table.insert(miss, "water"); w = 0 end
  if f < 0 then table.insert(miss, "food"); f = 0 end
  state.set("trip.water", w); state.set("trip.food", f)
  state.set("trip.short", table.concat(miss, ","))
  if #miss > 0 then hurtGroup(8 * halfDays * #miss) end
end
function addSupplies(w, f) state.set("trip.water", water() + (w or 0)); state.set("trip.food", food() + (f or 0)) end

-- ------------------------------------------------------------------ the card -----------------
local SLOT_KEY = { "trip.slot1", "trip.slot2", "trip.slot3", "trip.slot4" }
function card(nextScene, note)
  pendingScene = nextScene
  if not lp then if loader then loader.load(nextScene) end; return end
  local s = slot()
  local hr = tm.getHourFloat()
  local header = L(if nextScene == "Road_Bivouac" then "trip.night" else SLOT_KEY[s])
  local meta = string.format(L("trip.meta"), tm.getDayOfMonth(), L("mon." .. tm.getMonth()), math.floor(hr), math.floor((hr % 1) * 60), L("trip.map." .. nextScene))
  local body = string.format(L("trip.card"), aliveCount(), math.floor(avgHealth()), math.floor(dose()), math.floor(water()), food(),
    L(if onFoot() then "trip.onFoot" else "trip.byVehicle"))
  if note and note ~= "" then body = note .. "\n\n" .. body end
  lp.openText("tripcard", "note", header, meta, body)
  cardOpen = true; cardT = 0
end
function update()
  if not cardOpen or not lp then return end
  cardT += Time.unscaledDeltaTime
  local e = lp.consumeEvent()
  if (e == "btn:1" or e == "close" or cardT > 12) and lp.getOwner() == "tripcard" then
    cardOpen = false
    lp.close()
    local sc = pendingScene; pendingScene = nil
    if sc and loader then loader.load(sc) end
  end
end

-- ------------------------------------------------------------------ arrival ------------------
function arrive()
  local total = dose()
  local t = members()
  local survivors, f = {}, state.get("group.fates") or ""
  for _, m in ipairs(t) do
    local hp = m.hp
    if m.name == "Aaron" then hp = math.min(hp, tonumber(state.get("health") or 100) or 100) end
    local limit = 3500 * (0.35 + 0.65 * math.max(0, hp) / 100) * (if m.child then 0.75 else 1)
    if hp <= 0 or m.dose > limit then f = f .. (if f ~= "" then ";" else "") .. m.name .. "|road|0" else table.insert(survivors, m.name) end
  end
  state.set("group.fates", f); state.set("group.alive", table.concat(survivors, ","))
  state.set("journey.dose", total); state.set("journey.saved", #survivors); state.set("journey.leaveDay", leaveDay())
  state.set("trip.active", false)
  local kind = if #survivors > 0 then "arrived" else "dead_road"
  if #survivors > 0 and fm and fm.isLooterPath() then kind = if ((karma and karma.getValue() or 0) + 100) / 2 < 50 then "looter_prison" else "looter_alone" end
  if ending then ending.show(kind) end
end
-- playtest aid: move Aaron with the character controller switched off (a plain move is undone)
function testTeleport(x, z)
  local p = go.Find("Player")
  if not p then return false end
  local cc = p:GetComponent("CharacterController")
  if cc then cc.enabled = false end
  p.transform.position = Vector3(x, 0.2, z)
  if cc then cc.enabled = true end
  return true
end
-- playtest read: is Aaron standing on the map (not fallen through)?
function testOnGround() local p = go.Find("Player"); return p ~= nil and p.transform.position.y > -1 end
function arrested() state.set("trip.active", false); if ending then ending.show("custody_army") end end
