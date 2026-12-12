-- SewerSim: the sewers as a last-resort refuge on strike night. Children of this object:
--  "Pallet"            wooden pallets: E to pick up and carry, E to put down (stacks on another)
--  "Steel Door"        locked door to the junction chamber (crowbar = loud, pick gun = quiet)
--  "Junction"          box marking the junction chamber (dry, stays dry in the rain)
--  "Crank Lamp", "Gear Tarp", "Gear Rope", "Supply Crate"   gear in the junction chamber
--  "Low|<id>"          low sections (boxes) that flood when it rains; "Flood|<id>" their water
--  "Gas"               box of a gas pocket (headache, leave the area)
--  "Ladder|<district>|<cityX>|<cityZ>"   ways up to the city; "Lamp Light" the junction's light
-- Every day: morale, cold and damp, rats, water, hygiene and infections, shown on the dashboard.
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Sewers
-- Inputs (inspector properties): dashText (GameObject), flashlight (GameObject)
-- API (functions other scripts call): sleep, followerCount, followerPos, isSafeSpot, isFlooding, testRain,
--   groupLine, testCampHere
-- Events / hooks: none
-- Talks to: Combat, Equipment, FactionManager, FalloutWind, Hud, Inventory, ListPanel, Localization,
--   PersuasionManager, SceneLoader, SessionState, ShelterManager, StealthManager, TimeManager, WeatherManager
-- Config keys read: none
-- Session keys (SessionState): diana.health, health, outing.returnScene, sewer.camp, sewer.charge,
--   sewer.doorOpen, sewer.dose, sewer.food, sewer.inMin, sewer.inf, sewer.lamp, sewer.lastNotes,
--   sewer.members, sewer.mhp., sewer.mhp.Aaron, sewer.morale, sewer.skinDays, sewer.took., sewer.water,
--   sewer.wet, sewers.reachedShelter, sewers.used, spawn.pending, tool.crowbar, tool.pickgun
-- ──────────────────────────────────────────────────
properties = {
  dashText = { type = GameObject },     -- Text of the dashboard panel
  flashlight = { type = GameObject },   -- Light on Aaron (flashlight)
}
local function strikeMin() local s0 = go.Find("GameSession_Live"); local t0 = s0 and s0:GetComponent("TimeManager"); return if t0 then t0.strikeMin() else 10075 end
local state, tm, inv, loc, hud, lp, combat, stealth, sm, fm, eq
local player
local pallets, ladders, lows = {}, {}, {}
local door, junction, gas, lampLight
local carried = nil
local lastDay = -1
local raining = false
local rainUntil = 0
local gasT = 0
local dashT = 0
local dialog = ""
local exitLadder = nil
-- the group that followed Aaron down: { name, hp, inf (comma list), obj (follower) }
local group = {}
local followerTpl = nil
local function saveGroup()
  local out = {}
  for _, m in ipairs(group) do table.insert(out, m.name .. ":" .. math.floor(m.hp) .. ":" .. string.gsub(m.inf, ",", "/")) end
  state.set("sewer.members", table.concat(out, ";"))
end
local function loadGroup(pers)
  group = {}
  local saved = state.get("sewer.members")
  if saved == nil then
    -- first time down: everyone convinced comes along (Diana for Hannah, who stays at her post)
    local list = {}
    for id in string.gmatch(pers.convincedList(), "[^,]+") do
      if pers.childOf(id) ~= "" then table.insert(list, pers.childOf(id) .. ":" .. math.floor(tonumber(state.get("diana.health") or 100) or 100) .. ":")
      else
        table.insert(list, pers.personName(id) .. ":100:")
        local nmem = pers.members(id)
        if nmem > 1 then for i = 2, nmem do table.insert(list, pers.personName(id) .. " +" .. (i - 1) .. ":100:") end end
      end
    end
    saved = table.concat(list, ";")
    state.set("sewer.members", saved)
  end
  for entry in string.gmatch(saved, "[^;]+") do
    local nm, hp, inf = string.match(entry, "([^:]+):([%d%.%-]+):(.*)")
    if nm then table.insert(group, { name = nm, hp = tonumber(hp) or 100, inf = string.gsub(inf or "", "/", ",") }) end
  end
end
local lastMin = -1
local wadeCd = 0
local wasInWater = false
-- standing in the sewer water (a low section, at channel level)
local function inWater(p)
  for _, l in ipairs(lows) do
    local c, s = l.t.position, l.t.localScale
    if math.abs(p.x - c.x) <= s.x / 2 and math.abs(p.z - c.z) <= s.z / 2 and p.y < 0.2 then return true end
  end
  return false
end
local function L(k) return if loc then loc.t(k) else k end
local function split(s) local t = {}; for p in string.gmatch(s, "[^|]+") do table.insert(t, p) end; return t end
local function inBox(b, p)
  if not b then return false end
  local c, s = b.position, b.localScale
  return math.abs(p.x - c.x) <= s.x / 2 and math.abs(p.z - c.z) <= s.z / 2
end
local function n(k, d) return tonumber(state.get(k) or d) or d end

function start()
  local s = go.Find("GameSession_Live")
  if not s then return end
  state = s:GetComponent("SessionState"); tm = s:GetComponent("TimeManager"); inv = s:GetComponent("Inventory"); loc = s:GetComponent("Localization")
  combat = s:GetComponent("Combat"); stealth = s:GetComponent("StealthManager"); sm = s:GetComponent("ShelterManager"); fm = s:GetComponent("FactionManager")
  eq = s:GetComponent("Equipment")
  local h = s.transform:Find("Session UI/HUD")
  hud = h and h.gameObject:GetComponent("Hud")
  lp = h and h:Find("PanelController").gameObject:GetComponent("ListPanel")
  for i = 0, go.transform.childCount - 1 do
    local c = go.transform:GetChild(i)
    local nm = c.name
    if nm == "Pallet" then table.insert(pallets, c)
    elseif nm == "Steel Door" then door = c
    elseif nm == "Junction" then junction = c
    elseif nm == "Gas" then gas = c
    elseif nm == "Lamp Light" then lampLight = c.gameObject
    elseif string.sub(nm, 1, 7) == "Ladder|" then local p = split(nm); table.insert(ladders, { t = c, district = p[2], x = p[3], z = p[4] })
    elseif string.sub(nm, 1, 4) == "Low|" then local idL = string.sub(nm, 5); local f = go.transform:Find("Flood|" .. idL); table.insert(lows, { t = c, flood = f and f.gameObject }) end
  end
  if not state.get("sewer.inMin") then state.set("sewer.inMin", tm.getElapsedMinutes()); state.set("sewer.morale", 70); state.set("sewer.charge", 100) end
  state.set("sewers.used", true)
  local pers = s:GetComponent("PersuasionManager")
  if pers then loadGroup(pers) end
  local tpl = go.transform:Find("Follower")
  followerTpl = tpl and tpl.gameObject
  if followerTpl then
    followerTpl:SetActive(false)
    for i, m in ipairs(group) do
      if m.hp > 0 then
        local o = go.Instantiate(followerTpl)
        o:SetActive(true)
        local lb = o.transform:Find("Label"); local wt = lb and lb.gameObject:GetComponent("WorldText")
        if wt then wt.text = m.name; wt.color = Color(1, 1, 1, 1) end
        if lb then lb.localPosition = Vector3(0, 2.15, 0) end
        m.label = lb
        m.obj = o
      end
    end
  end
  if door and state.get("sewer.doorOpen") then door.gameObject:SetActive(false) end
  if lampLight then lampLight:SetActive(state.get("sewer.lamp") == true) end
  for _, l in ipairs(lows) do if l.flood then l.flood:SetActive(false) end end
  lastDay = math.floor((tm.getElapsedMinutes() - n("sewer.inMin", 0)) / 1440)
  if hud then hud.showSubtitle(L("sw.enter"), 6) end
end

local function inJunction(p) return inBox(junction, p) end
local function stackAt(p)
  local best = 0
  for _, a in ipairs(pallets) do
    if a ~= carried then
      local d = Vector3(a.position.x - p.x, 0, a.position.z - p.z).magnitude
      if d < 1.4 then
        local h = 0
        for _, b in ipairs(pallets) do if b ~= carried and Vector3(b.position.x - a.position.x, 0, b.position.z - a.position.z).magnitude < 0.6 then h += 1 end end
        best = math.max(best, h)
      end
    end
  end
  return best
end
local function inFlood(p)
  if not raining then return false end
  for _, l in ipairs(lows) do if inBox(l.t, p) and p.y < 0.2 then return true end end
  return false
end
local function pfAt(p)
  if inJunction(p) then return 100 end
  for _, l in ipairs(ladders) do if Vector3(l.t.position.x - p.x, 0, l.t.position.z - p.z).magnitude < 3 then return 10 end end
  return 40
end
local function outsideRate()
  if tm.getElapsedMinutes() < strikeMin() then return 0 end
  local h = math.max(1, (tm.getElapsedMinutes() - strikeMin()) / 60)
  local r = 1000 * h ^ -1.2
  local s = go.Find("GameSession_Live"); local fw = s and s:GetComponent("FalloutWind")
  if fw then r = r * fw.todayFactor() end
  return r
end
local function hasDryGear() return inv.count("aaron", "blanket") + inv.count("aaron", "tarp") > 0 end
local function waterLeft() return inv.count("aaron", "water_jug") * 20 + inv.count("aaron", "water_pack") * 12 + n("sewer.water", 0) end
local function drink(liters)
  local loose = n("sewer.water", 0)
  if loose < liters then
    if inv.remove("aaron", "water_pack", 1) then loose += 12 elseif inv.remove("aaron", "water_jug", 1) then loose += 20 end
  end
  local got = math.min(loose, liters)
  state.set("sewer.water", loose - got)
  return got
end

local function addInfection(kind) local cur = state.get("sewer.inf") or ""; if not string.find(cur, kind, 1, true) then state.set("sewer.inf", (if cur ~= "" then cur .. "," else "") .. kind) end end
-- daily tuning lives in GameConfig (tune("sewer"))
local sewerTuneCache = nil
local function sewerTune()
  if not sewerTuneCache then
    local s = go.Find("GameSession_Live")
    local c = s and s:GetComponent("GameConfig")
    sewerTuneCache = c and c.tune("sewer") or {}
  end
  return sewerTuneCache
end
local function dailyTick(day, camp)
  local hp = n("health", 100)
  local morale = n("sewer.morale", 70)
  local notes = {}
  local T = sewerTune()
  morale -= T.moraleLossPerDay
  if state.get("sewer.lamp") and camp == "junction" then morale += T.lampJunctionMorale end
  if n("sewer.charge", 0) <= 0 and not (state.get("sewer.lamp") and camp == "junction") then morale -= T.darkMorale; table.insert(notes, L("sw.n.dark")) end
  -- waders and an oilskin keep Aaron dry in the tunnels (and wear down doing it)
  local wornWaders = eq and eq.isWorn("waders")
  local wornOil = eq and eq.isWorn("oilskin")
  if wornWaders then eq.wear("waders", T.wadersWearPerDay) end
  if wornOil then eq.wear("oilskin", T.oilskinWearPerDay) end
  if eq and eq.isWorn("work_gloves") then eq.wear("work_gloves", T.glovesWearPerDay) end
  local dry = camp == "junction" or camp == "pallets" or hasDryGear() or wornWaders or wornOil
  if not dry then hp -= T.wetHealth; morale -= T.wetMorale; state.set("sewer.wet", true); table.insert(notes, L("sw.n.wet")) else state.set("sewer.wet", false) end
  local got = drink(T.waterPerPersonL)
  if got < T.waterPerPersonL then
    if inv.count("aaron", "chlorine_tabs") + inv.count("aaron", "water_filter") > 0 then table.insert(notes, L("sw.n.purified"))
    else if math.random() < T.dirtyWaterGastroChance then addInfection("gastro") end; table.insert(notes, L("sw.n.dirtyWater")) end
  end
  local traps = inv.count("aaron", "rat_trap") > 0
  for _, f in ipairs({ "rice_bag", "beans_case" }) do
    if inv.count("aaron", f) > 0 and inv.count("aaron", "empty_container") <= 0 and math.random() < T.ratsEatFoodChance then inv.remove("aaron", f, 1); table.insert(notes, L("sw.n.ratsFood")) end
  end
  if math.random() < (if traps then T.biteChanceWithTraps else T.biteChance) then
    hp -= T.biteHealth; table.insert(notes, L("sw.n.bite"))
    -- gloves: most bites do not break the skin
    local gloved = eq and eq.isWorn("work_gloves") and math.random() < T.glovesBlockBite
    if not gloved then
      if inv.count("aaron", "hygiene_kit") + inv.count("aaron", "alcohol") + inv.count("aaron", "bleach") <= 0 or math.random() < T.woundChanceWithKit then addInfection("wound") end
      if math.random() < T.biteLeptoChance then addInfection("lepto") end
    end
  end
  if inv.count("aaron", "canned_case") > 0 then
    local portions = n("sewer.food", 0)
    if portions <= 0 then inv.remove("aaron", "canned_case", 1); portions = T.portionsPerCase end
    state.set("sewer.food", portions - 1)
  elseif n("sewer.food", 0) > 0 then state.set("sewer.food", n("sewer.food", 0) - 1)
  else hp -= T.hungryHealth; morale -= T.hungryMorale; table.insert(notes, L("sw.n.hungry")) end
  local inf = state.get("sewer.inf") or ""
  if inf ~= "" then
    if inv.remove("aaron", "antibiotics", 1) then state.set("sewer.inf", ""); state.set("sewer.skinDays", 0); table.insert(notes, L("sw.n.cured"))
    else
      if string.find(inf, "wound", 1, true) and (inv.remove("aaron", "alcohol", 1) or inv.remove("aaron", "first_aid", 1)) then inf = string.gsub(inf, "wound,?", ""); state.set("sewer.inf", inf); table.insert(notes, L("sw.n.woundClean")) end
      if string.find(inf, "wound", 1, true) then hp -= T.woundHealth end
      if string.find(inf, "gastro", 1, true) then hp -= T.gastroHealth; drink(1) end
      if string.find(inf, "lepto", 1, true) then hp -= T.leptoHealth end
      -- an untreated skin infection gets worse every day
      if string.find(inf, "skin", 1, true) then
        local sd = n("sewer.skinDays", 0) + 1
        state.set("sewer.skinDays", sd)
        hp -= T.skinBaseHealth + sd * T.skinHealthPerDay
        if sd >= T.skinToWoundDays and not string.find(inf, "wound", 1, true) then addInfection("wound") end
      end
    end
  end
  if day >= T.tooLongDay then hp -= T.tooLongHealth; morale -= T.tooLongMorale; table.insert(notes, L("sw.n.tooLong")) end
  if day >= T.mustLeaveDay then hp -= T.mustLeaveHealth; table.insert(notes, L("sw.n.mustLeave")) end
  if math.random() < T.rainChancePerDay then
    raining = true; rainUntil = tm.getElapsedMinutes() + T.rainMinutes
    for _, l in ipairs(lows) do if l.flood then l.flood:SetActive(true) end end
    table.insert(notes, L("sw.n.rain"))
  end
  -- the group shares the same tunnels: water, food, cold, rats and sickness, one by one
  for _, m in ipairs(group) do
    if m.hp > 0 then
      local mh = m.hp
      if not dry then mh -= T.wetHealth end
      if drink(T.waterPerPersonL) < T.waterPerPersonL and inv.count("aaron", "chlorine_tabs") + inv.count("aaron", "water_filter") <= 0 and math.random() < T.dirtyWaterGastroChance and not string.find(m.inf, "gastro", 1, true) then m.inf = m.inf .. (if m.inf ~= "" then "," else "") .. "gastro" end
      local fed = false
      if n("sewer.food", 0) > 0 then state.set("sewer.food", n("sewer.food", 0) - 1); fed = true
      elseif inv.remove("aaron", "canned_case", 1) then state.set("sewer.food", T.portionsPerCase - 1); fed = true end
      if not fed then mh -= T.hungryHealth end
      if math.random() < (if traps then T.biteChanceWithTraps else T.biteChance) then
        mh -= T.biteHealth
        if math.random() < T.memberBiteWoundChance and not string.find(m.inf, "wound", 1, true) then m.inf = m.inf .. (if m.inf ~= "" then "," else "") .. "wound" end
        if math.random() < T.biteLeptoChance and not string.find(m.inf, "lepto", 1, true) then m.inf = m.inf .. (if m.inf ~= "" then "," else "") .. "lepto" end
      end
      if m.inf ~= "" then
        if inv.remove("aaron", "antibiotics", 1) then m.inf = ""
        else
          if string.find(m.inf, "wound", 1, true) then mh -= T.woundHealth end
          if string.find(m.inf, "gastro", 1, true) then mh -= T.gastroHealth end
          if string.find(m.inf, "lepto", 1, true) then mh -= T.leptoHealth end
          if string.find(m.inf, "skin", 1, true) then mh -= T.memberSkinHealth end
        end
      end
      if day >= T.tooLongDay then mh -= T.tooLongHealth end
      if day >= T.mustLeaveDay then mh -= T.mustLeaveHealth end
      if morale < T.lowMorale then mh -= T.lowMoraleHealth end
      m.hp = math.clamp(mh, 0, 100)
      if m.hp <= 0 then
        table.insert(notes, string.format(L("sw.n.memberDied"), m.name)); morale -= T.memberDeathMorale
        if m.obj and go.IsAlive(m.obj) then m.obj:Destroy() end; m.obj = nil
      end
    end
  end
  saveGroup()
  state.set("sewer.morale", math.clamp(morale, 0, 100))
  if morale < T.lowMorale then hp -= T.lowMoraleHealth end
  state.set("health", math.clamp(hp, 0, 100))
  state.set("sewer.lastNotes", table.concat(notes, "  "))
  if hud and #notes > 0 then hud.showToast(string.format(L("sw.dayN"), day) .. "  " .. table.concat(notes, "  ")) end
end

local function campHere(p)
  if inJunction(p) then return "junction" end
  local st = stackAt(p)
  if st >= 2 then return "pallets" elseif st == 1 then return "pallet" end
  return "floor"
end
function sleep()
  if not player then return end
  local p = player.transform.position
  local camp = campHere(p)
  state.set("sewer.camp", camp)
  local hr = tm.getHourFloat()
  -- until the next 07:00 at least six hours away (a night, or a whole day and a night)
  local dh = (7 - hr) % 24
  if dh < 6 then dh += 24 end
  tm.skipMinutes(dh * 60)
  if hud then hud.showSubtitle(L("sw.slept." .. camp), 4) end
end
local function openDoor()
  if state.get("tool.pickgun") then tm.skipMinutes(10); if hud then hud.showSubtitle(L("sw.doorPicked"), 3) end
  elseif state.get("tool.crowbar") then tm.skipMinutes(15); if stealth then stealth.emitNoise(door.position, 20, true) end; if hud then hud.showSubtitle(L("sw.doorForced"), 3) end
  else if hud then hud.showSubtitle(L("sw.doorLocked"), 3) end; return end
  state.set("sewer.doorOpen", true)
  door.gameObject:SetActive(false)
end
local function takeGear(name)
  if name == "Crank Lamp" then state.set("sewer.lamp", true); if lampLight then lampLight:SetActive(true) end; if hud then hud.showSubtitle(L("sw.lampOn"), 3) end
  elseif name == "Gear Tarp" then inv.add("aaron", "tarp", 1); if hud then hud.showSubtitle(L("sw.gotTarp"), 3) end
  elseif name == "Gear Rope" then inv.add("aaron", "rope", 1); if hud then hud.showSubtitle(L("sw.gotRope"), 3) end
  elseif name == "Supply Crate" then inv.add("aaron", "water_pack", 1); inv.add("aaron", "canned_case", 1); inv.add("aaron", "antibiotics", 1); inv.add("aaron", "batteries", 1); if hud then hud.showSubtitle(L("sw.gotCrate"), 4) end end
  state.set("sewer.took." .. name, true)
  local o = go.transform:Find(name); if o and name ~= "Crank Lamp" then o.gameObject:SetActive(false) end
end
local SHELTER_IDS = { "ray_bunker", "basement", "garden_bunker", "cave", "valve_vault" }
local function ladderMenu(l)
  exitLadder = l
  dialog = "ladder"
  lp.open("sewer", L("sw.ladderTitle"))
  lp.setSubtitle(string.format(L("sw.ladderSub"), L("sw.district." .. l.district), math.floor(outsideRate() * 10) / 10))
  local struck = tm.getElapsedMinutes() >= strikeMin()
  if not struck then
    lp.setRow(1, L("sw.goUp"), ""); lp.hideRowsFrom(2)
  else
    local i = 1
    for _, sid in ipairs(SHELTER_IDS) do
      if sm and sm.available(sid) then lp.setRow(i, string.format(L("sw.toShelter"), L("sh.n." .. sid)), ""); i += 1 end
    end
    lp.setRow(i, L("sw.outing"), ""); i += 1
    lp.hideRowsFrom(i)
  end
  lp.setInfo(L(if struck then "sw.ladderInfoAfter" else "sw.ladderInfoBefore"))
  lp.setSelected(1); lp.setButton(1, L("sw.choose")); lp.setButton(4, L("sw.stay"))
end
local function ladderChoose()
  local l = exitLadder
  if not l then return end
  local struck = tm.getElapsedMinutes() >= strikeMin()
  local sel = lp.getSelected()
  local loader = go.Find("GameSession_Live"):GetComponent("SceneLoader")
  if not struck then
    lp.close(); dialog = ""
    state.set("spawn.pending", "Scene|" .. l.x .. "|" .. l.z)
    loader.load("Scene")
    return
  end
  local i = 1
  for _, sid in ipairs(SHELTER_IDS) do
    if sm and sm.available(sid) then
      if i == sel then
        lp.close(); dialog = ""
        -- the walk to the shelter: an hour outside at the current rate
        state.set("sewer.dose", n("sewer.dose", 0) + outsideRate())
        tm.skipMinutes(60)
        -- the group carries its health (and its dead) into the shelter
        for _, m in ipairs(group) do state.set("sewer.mhp." .. m.name, m.hp) end
        state.set("sewer.mhp.Aaron", n("health", 100))
        sm.sealLate(sid)
        state.set("sewers.reachedShelter", sid)
        loader.load("Shelter")
        return
      end
      i += 1
    end
  end
  if sel == i then
    lp.close(); dialog = ""
    state.set("outing.returnScene", "Sewers")
    state.set("spawn.pending", "Sewers|" .. l.t.position.x .. "|" .. l.t.position.z)
    loader.load("Outing")
  end
end
function followerCount() local c = 0; for _, m in ipairs(group) do if m.obj and go.IsAlive(m.obj) then c += 1 end end; return c end
function followerPos(i) local c = 0; for _, m in ipairs(group) do if m.obj and go.IsAlive(m.obj) then c += 1; if c == i then return m.obj.transform.position end end end; return Vector3(0, 0, 0) end
function isSafeSpot() return player ~= nil and inJunction(player.transform.position) end
function isFlooding() return player ~= nil and inFlood(player.transform.position) end
function testRain() raining = true; rainUntil = tm.getElapsedMinutes() + 360; for _, l in ipairs(lows) do if l.flood then l.flood:SetActive(true) end end; return #lows end
function groupLine() local t = {}; for _, m in ipairs(group) do table.insert(t, m.name .. ":" .. math.floor(m.hp) .. ":" .. m.inf) end; return table.concat(t, ";") end
function testCampHere() if not player then return "" end; return campHere(player.transform.position) end

-- the group talks now and then: hunger, cold, fear (Barks, faction "group")
local groupBarkT = 20
local function groupBark()
  local s = go.Find("GameSession_Live"); local b = s and s:GetComponent("Barks")
  if not b then return end
  local alive = {}
  for _, m in ipairs(group) do if m.hp > 0 and m.obj and go.IsAlive(m.obj) then table.insert(alive, m) end end
  if #alive == 0 then return end
  local m = alive[math.random(1, #alive)]
  local topic = "calm"
  if n("sewer.food", 0) <= 0 then topic = "hunger" elseif state.get("sewer.wet") then topic = "cold" elseif raining or n("sewer.morale", 70) < 40 then topic = "fear" end
  b.say(m.obj, "group", topic, false)
end
function update()
  groupBarkT -= Time.deltaTime
  if groupBarkT <= 0 then groupBarkT = 35 + math.random() * 25; groupBark() end
  if not state or not lp then return end
  if not go.IsAlive(player) then player = go.Find("Player"); if not player then return end end
  local p = player.transform.position
  local dt = Time.deltaTime
  local mins = tm.getElapsedMinutes()
  local day = math.floor((mins - n("sewer.inMin", mins)) / 1440)
  if day > lastDay then
    for d = lastDay + 1, day do dailyTick(d, state.get("sewer.camp") or campHere(p)) end
    lastDay = day
  end
  -- heavy rain in the city above floods the storm drains too
  local wm = go.Find("GameSession_Live"):GetComponent("WeatherManager")
  local ws = wm and wm.getState() or ""
  local wetNow = ws == "rain" or ws == "storm"
  if wetNow and not raining then raining = true; rainUntil = mins + 120; for _, l in ipairs(lows) do if l.flood then l.flood:SetActive(true) end end end
  if wetNow then rainUntil = math.max(rainUntil, mins + 30) end
  if raining and mins > rainUntil then raining = false; for _, l in ipairs(lows) do if l.flood then l.flood:SetActive(false) end end end
  local rate = outsideRate() / pfAt(p)
  if inFlood(p) then
    rate = rate * 5 + outsideRate() / 8
    local waded = eq and eq.isWorn("waders")
    if waded then eq.wear("waders", 0.5 * dt) end
    state.set("health", math.max(0, n("health", 100) - (if waded then 0.75 else 2.5) * dt))
    if hud then hud.showSubtitle(L("sw.flooding"), 0.6) end
  end
  -- dose since the last frame, sleep and other time skips included: the decay integral
  -- (rate ~ t^-1.2, so the dose between t0 and t1 hours is 5 x R1 x (t0^-0.2 - t1^-0.2)) over the protection here
  if lastMin < 0 then lastMin = mins end
  if mins > lastMin and mins > strikeMin() then
    local h0 = math.max(1, (math.max(lastMin, strikeMin()) - strikeMin()) / 60)
    local h1 = math.max(1, (mins - strikeMin()) / 60)
    local s2 = go.Find("GameSession_Live"); local fw = s2 and s2:GetComponent("FalloutWind")
    local wind = if fw then fw.todayFactor() else 1
    local d = 5 * 1000 * (h0 ^ -0.2 - h1 ^ -0.2) * wind / pfAt(p)
    if inFlood(p) then d = d * 5 end
    state.set("sewer.dose", n("sewer.dose", 0) + d)
  end
  lastMin = mins
  -- sewer water: without waders or high rubber boots, a skin infection is certain (and leptospirosis
  -- possible); boots/waders plus gloves keep it off while they last. Ledges, pallets and the
  -- junction keep Aaron out of it.
  local wet = inWater(p)
  wadeCd = math.max(0, wadeCd - dt)
  if wet and eq then
    local legs = eq.isWorn("waders") or eq.isWorn("rubber_boots")
    local gloves = eq.isWorn("work_gloves")
    if eq.isWorn("waders") then eq.wear("waders", 0.3 * dt) elseif eq.isWorn("rubber_boots") then eq.wear("rubber_boots", 0.4 * dt) end
    if gloves then eq.wear("work_gloves", 0.1 * dt) end
    if not wasInWater and wadeCd <= 0 then
      wadeCd = 30
      if not legs then
        addInfection("skin")
        if math.random() < (if gloves then 0.1 else 0.2) then addInfection("lepto") end
        for _, m in ipairs(group) do
          if m.hp > 0 then
            if not string.find(m.inf, "skin", 1, true) then m.inf = m.inf .. (if m.inf ~= "" then "," else "") .. "skin" end
            if math.random() < 0.2 and not string.find(m.inf, "lepto", 1, true) then m.inf = m.inf .. ",lepto" end
          end
        end
        saveGroup()
        if hud then hud.showToast(L("sw.wadeInfected")) end
      elseif not gloves then
        if math.random() < 0.08 then addInfection("lepto") end
        if hud then hud.showSubtitle(L("sw.wadeNoGloves"), 3) end
      end
    end
  end
  wasInWater = wet
  if inBox(gas, p) then
    if gasT == 0 and hud then hud.showToast(L("sw.gas")) end
    gasT += dt
    if eq and eq.isWorn("gas_mask") then eq.wear("gas_mask", dt)
    elseif gasT > 5 then state.set("health", math.max(0, n("health", 100) - 1.5 * dt)) end
  else gasT = 0 end
  local lit = state.get("sewer.lamp") == true and inJunction(p)
  local hasLight = inv.count("aaron", "flashlight") > 0
  local charge = n("sewer.charge", 100)
  if hasLight and not lit then
    charge -= dt / 60 * 2
    if charge <= 0 and inv.remove("aaron", "batteries", 1) then charge = 100; if hud then hud.showSubtitle(L("sw.batteries"), 2) end end
    state.set("sewer.charge", math.max(0, charge))
  end
  if self.flashlight then self.flashlight:SetActive(hasLight and charge > 0 and not lit) end
  if carried then carried.position = p + player.transform.forward * 0.9 + Vector3(0, 1.0, 0) end
  -- the group follows in single file along navmesh paths (around pallets, through the door, up the
  -- step), keeps apart, sidesteps what is in the way and jumps back next to Aaron when stuck
  local k = 0
  local cam = go.Find("Camera")
  for _, m in ipairs(group) do
    if m.obj and go.IsAlive(m.obj) then
      k += 1
      local cur = m.obj.transform.position
      local tgt = p - player.transform.forward * (0.9 + 0.9 * k) + player.transform.right * (if k % 2 == 0 then 0.35 else -0.35)
      local far = Vector3(tgt.x - cur.x, 0, tgt.z - cur.z).magnitude
      if far > 14 then
        local sp = Navigation.SamplePosition(tgt, 3)
        m.obj.transform.position = if sp then sp.position else tgt
      elseif far > 0.4 then
        m.pathT = (m.pathT or 0) - dt
        if m.pathT <= 0 then
          m.pathT = 0.5; m.corners = {}
          if Navigation.isReady then
            local np = Navigation.CalculatePath(cur, tgt)
            if np and np.status ~= 2 and np.cornerCount > 1 then for i = 1, np.cornerCount - 1 do table.insert(m.corners, np:GetCorner(i)) end end
          end
        end
        while m.corners and #m.corners > 0 and Vector3(m.corners[1].x - cur.x, 0, m.corners[1].z - cur.z).magnitude < 0.35 do table.remove(m.corners, 1) end
        local aim = if m.corners and #m.corners > 0 then m.corners[1] else tgt
        local dv = Vector3(aim.x - cur.x, 0, aim.z - cur.z)
        local dir = dv.normalized
        local sep = Vector3(0, 0, 0)
        for _, o2 in ipairs(group) do
          if o2 ~= m and o2.obj and go.IsAlive(o2.obj) then local v = cur - o2.obj.transform.position; v = Vector3(v.x, 0, v.z); local mg = v.magnitude; if mg < 0.8 and mg > 0.01 then sep = sep + v.normalized * (0.8 - mg) end end
        end
        local h = Physics.Raycast(cur + Vector3(0, 0.9, 0), dir, 0.7)
        if h and h.collider and h.collider.gameObject ~= player then dir = (dir + Vector3(dir.z, 0, -dir.x) * 1.2).normalized end
        local mv = (dir + sep * 1.5)
        if mv.magnitude > 0.01 then
          mv = mv.normalized * math.min(dv.magnitude, (if far > 4 then 5 else 3.2) * dt)
          local y = cur.y + ((aim.y or p.y) - cur.y) * math.min(1, dt * 6)
          m.obj.transform.position = Vector3(cur.x + mv.x, y, cur.z + mv.z)
          m.obj.transform:SetEulerAngles(0, math.deg(math.atan2(mv.x, mv.z)), 0)
        end
        m.progT = (m.progT or 0) + dt
        if m.progT > 2 then
          m.progT = 0
          if m.lastP and Vector3(cur.x - m.lastP.x, 0, cur.z - m.lastP.z).magnitude < 0.25 and far > 2 then
            local sp = Navigation.SamplePosition(tgt, 3)
            if sp then m.obj.transform.position = sp.position end
          end
          m.lastP = cur
        end
      end
      if m.label and cam then m.label.rotation = cam.transform.rotation end
    end
  end
  if dialog == "ladder" then
    local e = lp.consumeEvent()
    if string.sub(e, 1, 4) == "row:" then lp.setSelected(tonumber(string.sub(e, 5)) or 1)
    elseif e == "btn:1" then ladderChoose()
    elseif e == "btn:4" or e == "close" then lp.close(); dialog = "" end
    return
  end
  if lp.isOpen() then return end
  local label, act = nil, nil
  if carried then label, act = L("sw.drop"), "drop"
  else
    for _, a in ipairs(pallets) do if Vector3(a.position.x - p.x, 0, a.position.z - p.z).magnitude < 1.3 then label, act = L("sw.pick"), a; break end end
    if not act and door and door.gameObject.activeSelf and (door.position - p).magnitude < 2.4 then label, act = L("sw.door"), "door" end
    if not act then
      for _, nm in ipairs({ "Crank Lamp", "Gear Tarp", "Gear Rope", "Supply Crate" }) do
        local o = go.transform:Find(nm)
        if o and not state.get("sewer.took." .. nm) and (o.position - p).magnitude < 1.8 then label, act = L("sw.take." .. nm), nm; break end
      end
    end
    if not act then for _, l in ipairs(ladders) do if Vector3(l.t.position.x - p.x, 0, l.t.position.z - p.z).magnitude < 1.6 then label, act = L("sw.ladder"), l; break end end end
  end
  if label and hud then hud.showPrompt(label) elseif hud then hud.hidePrompt() end
  if Input.GetKeyDown("e") and act then
    if act == "drop" and carried then
      local fwd = p + player.transform.forward * 0.9
      local top = 0.07
      -- next to another pallet (around Aaron or in front of him): stack on it
      local bestB, bestD = nil, 1.8
      for _, b in ipairs(pallets) do
        if b ~= carried then
          local d = math.min(Vector3(b.position.x - p.x, 0, b.position.z - p.z).magnitude, Vector3(b.position.x - fwd.x, 0, b.position.z - fwd.z).magnitude)
          if d < bestD then bestB, bestD = b, d end
        end
      end
      if bestB then
        for _, b in ipairs(pallets) do if b ~= carried and Vector3(b.position.x - bestB.position.x, 0, b.position.z - bestB.position.z).magnitude < 0.6 then top = math.max(top, b.position.y + 0.15) end end
        fwd = Vector3(bestB.position.x, 0, bestB.position.z)
      end
      local floorY = if inJunction(p) then 0.5 elseif p.y > 0.2 then 0.35 else 0
      carried.position = Vector3(fwd.x, math.max(top, floorY + 0.07), fwd.z)
      local col = carried.gameObject:GetComponent("BoxCollider"); if col then col.enabled = true end
      carried = nil
    elseif act == "door" then openDoor()
    elseif type(act) == "string" then takeGear(act)
    elseif act.district then ladderMenu(act)
    else carried = act; local col = act.gameObject:GetComponent("BoxCollider"); if col then col.enabled = false end end
  end
  if Input.GetKeyDown("n") then sleep() end
  dashT -= Time.unscaledDeltaTime
  if dashT <= 0 and self.dashText then
    dashT = 0.5
    local wt = self.dashText:GetComponent("Text")
    local campNow = campHere(p)
    local inf = state.get("sewer.inf") or ""
    local lines = {
      string.format(L("sw.d.head"), day, if mins >= strikeMin() then L("sw.d.after") else L("sw.d.before")),
      string.format(L("sw.d.health"), math.floor(n("health", 100)), math.floor(n("sewer.morale", 70)), math.floor(n("armor", 0))),
      string.format(L("sw.d.water"), math.floor(waterLeft()), inv.count("aaron", "canned_case") * 4 + n("sewer.food", 0)),
      L("sw.d.camp." .. campNow) .. (if state.get("sewer.wet") then "  ·  " .. L("sw.d.wet") else ""),
      if inf ~= "" then string.format(L("sw.d.inf"), inf) else L("sw.d.noInf"),
      (function() if #group == 0 then return L("sw.d.alone") end; local t = {}; for _, m in ipairs(group) do table.insert(t, m.name .. " " .. (if m.hp > 0 then tostring(math.floor(m.hp)) .. (if m.inf ~= "" then "*" else "") else "†")) end; return L("sw.d.group") .. table.concat(t, ", ") end)(),
      string.format(L("sw.d.dose"), math.floor(n("sewer.dose", 0)), math.floor(rate * 100) / 100, pfAt(p)),
      string.format(L("sw.d.light"), if hasLight then tostring(math.floor(charge)) .. " %" else L("sw.d.noLight"), inv.count("aaron", "batteries")),
      if raining then L("sw.d.rain") else "",
      if day >= 10 then L("sw.d.leave") else L("sw.d.keys"),
    }
    if wt then wt.text = table.concat(lines, "\n") end
  end
end
