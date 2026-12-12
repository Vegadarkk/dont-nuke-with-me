-- RoadSegment: one half-day map of the road to the triage center. Children of this object:
--  "Exit|<scene>|<labelKey>|<hoursFoot>|<hoursCar>|<carOk 0/1>|<exposure>"  ways out (E to take);
--     scene ARRIVE = the triage center (end of the trip)
--  "Search|<id>"  a house, a shop or a car to search once (E)
--  "Event Spot"   possible places for this map's 1-2 random events
--  "Army Post", "Gate"  (checkpoint map only)
-- segKey "bivouac" turns the map into the night camp, "checkpoint" into the army checkpoint.
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Road trip to JBLM
-- Inputs (inspector properties): segKey (string), exposure (Float), zoneFaction (string)
-- API (functions other scripts call): eventKinds, forceEvent, rerollEvents, isCleared
-- Events / hooks: none
-- Talks to: ClueManager, Combat, FactionManager, Hud, Inventory, KarmaManager, ListPanel, Localization,
--   RoadTrip, SessionState, TimeManager
-- Config keys read: none
-- Session keys (SessionState): trip.abandoned, trip.escort, trip.searched., trip.vehicle
-- ──────────────────────────────────────────────────
properties = {
  segKey = { type = string, default = "road1" },
  exposure = { type = Float, default = 1.0 },   -- open sky > streets > houses and trees
  zoneFaction = { type = string, default = "neighbors" },
}
local trip, hud, lp, loc, state, inv, combat, karma, fm, cm, tm
local exits, searches, spots, events = {}, {}, {}, {}
local player
local dialog = ""            -- "ev", "camp", "army"
local evActive = nil
local campStepN = 0
local campWhere, campFire, campGuard, campShare = 1, false, false, false
local armyDecon, armyId, armyWeapons = false, false, false
local gate
local function L(k) return if loc then loc.t(k) else k end
local function split(s) local t = {}; for p in string.gmatch(s, "[^|]+") do table.insert(t, p) end; return t end

local NEUTRAL = { "survivors", "trader", "find", "patrol" }
local function rollEvents(neutralOnly)
  local count = 1 + (if math.random() < 0.5 then 1 else 0)
  if self.segKey == "lakewood" then count += 1 end     -- a looter/faction zone
  local used = {}
  for i = 1, count do
    if #spots == 0 then break end
    local si = math.random(1, #spots)
    if not used[si] then
      used[si] = true
      local kind
      if not neutralOnly and math.random() < trip.hostileChance() then
        kind = if math.random() < 0.6 then "ambush" else "faction"
      else
        kind = NEUTRAL[math.random(1, #NEUTRAL)]
        if trip.leaveDay() >= 30 and math.random() < 0.4 then kind = "patrol" end
      end
      table.insert(events, { spot = spots[si], kind = kind, done = false })
    end
  end
end

function start()
  local s = go.Find("GameSession_Live")
  if not s then return end
  trip = s:GetComponent("RoadTrip"); state = s:GetComponent("SessionState"); inv = s:GetComponent("Inventory"); loc = s:GetComponent("Localization")
  combat = s:GetComponent("Combat"); karma = s:GetComponent("KarmaManager"); fm = s:GetComponent("FactionManager"); cm = s:GetComponent("ClueManager"); tm = s:GetComponent("TimeManager")
  local h = s.transform:Find("Session UI/HUD")
  hud = h and h.gameObject:GetComponent("Hud")
  lp = h and h:Find("PanelController").gameObject:GetComponent("ListPanel")
  for i = 0, go.transform.childCount - 1 do
    local c = go.transform:GetChild(i)
    local n = c.name
    if string.sub(n, 1, 5) == "Exit|" then local p = split(n); table.insert(exits, { t = c, scene = p[2], label = p[3], hf = tonumber(p[4]) or 5, hc = tonumber(p[5]) or 1, carOk = p[6] == "1", exp = tonumber(p[7]) or 1 })
    elseif string.sub(n, 1, 7) == "Search|" then table.insert(searches, { t = c, id = string.sub(n, 8) })
    elseif n == "Event Spot" then table.insert(spots, c)
    elseif n == "Gate" then gate = c.gameObject end
  end
  if not trip then return end
  -- a jammed motorway cannot be driven in the first weeks
  if self.segKey == "i5" and not trip.onFoot() and trip.leaveDay() <= 20 then
    state.set("trip.vehicle", ""); state.set("trip.abandoned", true)
    if hud then hud.showSubtitle(L("trip.i5jam"), 5) end
  end
  if self.segKey == "bivouac" then campStepN = 1
  else rollEvents(self.segKey == "checkpoint") end
end

local function spawnHostile(ev)
  local p = ev.spot.position
  local n = if ev.kind == "ambush" then 2 + (if math.random() < 0.5 then 1 else 0) else 2
  local fac = if ev.kind == "faction" then self.zoneFaction else "looters"
  for i = 1, n do
    local kindW = if i == 1 and math.random() < 0.6 then "pistol" else "melee"
    combat.spawnFaction(kindW, p.x + i * 1.2, p.y, p.z + (i % 2) * 1.5, 55, L(if fac == "looters" then "cb.looter" else "fac.v." .. fac), fac, true)
  end
  if hud then hud.showSubtitle(L("trip.ev." .. ev.kind), 4) end
end
local function openEvent(ev)
  evActive = ev; dialog = "ev"
  lp.open("roadev", L("trip.evt." .. ev.kind))
  lp.setSubtitle(""); lp.hideRowsFrom(1)
  lp.setInfo(L("trip.evd." .. ev.kind) .. (if ev.kind == "trader" then "\n" .. L("trip.traderPrice") else ""))
  if ev.kind == "survivors" then lp.setButton(1, L("trip.share")); lp.setButton(4, L("trip.refuse"))
  elseif ev.kind == "trader" then lp.setButton(1, L("trip.trade")); lp.setButton(4, L("trip.refuse"))
  else lp.setButton(1, "OK") end
end
local function resolveEvent(choice)
  local ev = evActive
  if not ev then return end
  local msg = ""
  if ev.kind == "survivors" then
    if choice == 1 and trip.water() >= 4 then trip.addSupplies(-4, -0.5); if karma then karma.AddKarma(3, "shared on the road", false) end; if fm then fm.add("community", 5, true) end; msg = L("trip.r.shared")
    elseif choice == 1 then msg = L("trip.r.nothing") else msg = L("trip.r.refused") end
  elseif ev.kind == "trader" then
    if choice == 1 and inv.count("aaron", "cigarettes") > 0 then inv.remove("aaron", "cigarettes", 1); trip.addSupplies(6, 1); msg = L("trip.r.traded")
    elseif choice == 1 and trip.food() >= 1 then trip.addSupplies(5, -1); msg = L("trip.r.traded")
    elseif choice == 1 then msg = L("trip.r.nothing") end
  elseif ev.kind == "find" then trip.addSupplies(8, 1.5); msg = L("trip.r.found")
  elseif ev.kind == "patrol" then trip.addSupplies(10, 1); state.set("trip.escort", true); msg = L("trip.r.patrol")
  end
  lp.close(); dialog = ""; evActive = nil
  if msg ~= "" and hud then hud.showSubtitle(msg, 4) end
end

local CAMP = { "where", "fire", "guard", "share" }
local function campStep()
  local s = CAMP[campStepN]
  dialog = "camp"
  lp.open("camp", L("camp.t." .. s))
  lp.setSubtitle(L("camp.s." .. s)); lp.setInfo("")
  if s == "where" then lp.setRow(1, L("camp.house"), L("camp.house.d")); lp.setRow(2, L("camp.under"), L("camp.under.d")); lp.setRow(3, L("camp.open"), L("camp.open.d")); lp.hideRowsFrom(4)
  else lp.setRow(1, L("camp.yes." .. s), ""); lp.setRow(2, L("camp.no." .. s), ""); lp.hideRowsFrom(3) end
  lp.setSelected(1); lp.setButton(1, L("camp.choose"))
end
local function campFinish()
  lp.close(); dialog = ""
  local f = ({ 0.25, 0.45, 1.0 })[campWhere] or 1
  local hpCost = (if campGuard then 6 else 0) + (if campFire then 0 else 4)
  local notes = {}
  if campShare and trip.food() >= 1 then trip.addSupplies(0, -1); if karma then karma.AddKarma(2, "shared food at camp", false) end; table.insert(notes, L("camp.r.share")) end
  -- the night event: hostile odds by departure day, higher with a fire, lower with guards
  local chance = trip.hostileChance() * 0.5 * (if campFire then 1.6 else 1) * (if campGuard then 0.5 else 1)
  if math.random() < chance then
    local lost = if campGuard then 0.1 else 0.3
    trip.addSupplies(-trip.water() * lost, -trip.food() * lost)
    hpCost += if campGuard then 5 else 15
    table.insert(notes, L(if campGuard then "camp.r.raidRepelled" else "camp.r.raided"))
  else
    table.insert(notes, L("camp.r.quiet"))
  end
  if campFire then table.insert(notes, L("camp.r.fire")) end
  trip.night(f, hpCost, table.concat(notes, "  "))
end

local function armyRefresh()
  lp.setSubtitle(L("army.sub"))
  lp.setRow(1, L("army.decon"), if armyDecon then L("army.done") else "")
  lp.setRow(2, L("army.id"), if armyId then L("army.done") else "")
  lp.setRow(3, L("army.weapons"), if armyWeapons then L("army.done") else "")
  lp.hideRowsFrom(4)
  lp.setInfo(if armyDecon and armyId and armyWeapons then L("army.clear") else L("army.info"))
  lp.setButton(1, L("army.do")); lp.setButton(4, L("talk.leave"))
end
local function armyDo(row)
  if row == 1 and not armyDecon then armyDecon = true; tm.skipMinutes(60); if hud then hud.showSubtitle(L("army.r.decon"), 4) end
  elseif row == 2 and not armyId then
    armyId = true
    if cm and cm.getFlag("cop_killer") then lp.close(); dialog = ""; trip.arrested(); return end
    if fm and fm.isLooterPath() then tm.skipMinutes(180); if karma then karma.AddKarma(-5, "questioned at the checkpoint", false) end; if hud then hud.showSubtitle(L("army.r.held"), 5) end
    elseif hud then hud.showSubtitle(L("army.r.id"), 4) end
  elseif row == 3 and not armyWeapons then
    armyWeapons = true
    for _, w in ipairs({ "pistol", "shotgun", "ammo", "knife", "crowbar" }) do local c = inv.count("aaron", w); if c > 0 then inv.remove("aaron", w, c) end end
    if hud then hud.showSubtitle(L("army.r.weapons"), 4) end
  end
  if armyDecon and armyId and armyWeapons and gate then gate:SetActive(false) end
  armyRefresh()
end
-- playtest reads: which events this map rolled, and forcing one at the nearest spot
function eventKinds() local o = {}; for _, e in ipairs(events) do table.insert(o, e.kind) end; return table.concat(o, ",") end
function forceEvent(kind) if #spots > 0 then table.insert(events, { spot = spots[1], kind = kind, done = false }) end; return #spots end
function rerollEvents() events = {}; rollEvents(self.segKey == "checkpoint"); return eventKinds() end
function isCleared() return armyDecon and armyId and armyWeapons end

function update()
  if not trip or not lp then return end
  if not go.IsAlive(player) then player = go.Find("Player"); if not player then return end end
  local p = player.transform.position
  if hud then hud.showObjective(string.format(L("trip.obj"), L("trip.seg." .. self.segKey), math.floor(trip.dose()), math.floor(trip.water()), trip.food(), L(if trip.onFoot() then "trip.onFoot" else "trip.byVehicle"))) end
  if dialog == "ev" then
    local e = lp.consumeEvent()
    if e == "btn:1" then resolveEvent(1) elseif e == "btn:4" or e == "close" then resolveEvent(2) end
    return
  elseif dialog == "camp" then
    local e = lp.consumeEvent()
    if string.sub(e, 1, 4) == "row:" then lp.setSelected(tonumber(string.sub(e, 5)) or 1)
    elseif e == "btn:1" then
      local sel = lp.getSelected()
      local s = CAMP[campStepN]
      if s == "where" then campWhere = sel elseif s == "fire" then campFire = sel == 1 elseif s == "guard" then campGuard = sel == 1 else campShare = sel == 1 end
      campStepN += 1
      if campStepN > #CAMP then campFinish() else campStep() end
    end
    return
  elseif dialog == "army" then
    local e = lp.consumeEvent()
    if string.sub(e, 1, 4) == "row:" then lp.setSelected(tonumber(string.sub(e, 5)) or 1)
    elseif e == "btn:1" then armyDo(lp.getSelected())
    elseif e == "btn:4" or e == "close" then lp.close(); dialog = "" end
    return
  end
  if lp.isOpen() then return end
  if self.segKey == "bivouac" and campStepN == 1 then campStep(); return end
  for _, ev in ipairs(events) do
    if not ev.done and (ev.spot.position - p).magnitude < 14 then
      ev.done = true
      if ev.kind == "ambush" or ev.kind == "faction" then spawnHostile(ev) else openEvent(ev); return end
    end
  end
  local best, bd, label = nil, 3.2, ""
  for _, x in ipairs(exits) do local d = (x.t.position - p).magnitude; if d < bd then best, bd, label = x, d, L(x.label) end end
  for _, s in ipairs(searches) do
    local d = (s.t.position - p).magnitude
    if d < math.min(bd, 2.6) and not state.get("trip.searched." .. self.segKey .. s.id) then best, bd, label = s, d, string.format(L("trip.search"), L("trip.place." .. s.id)) end
  end
  local post = go.transform:Find("Army Post")
  if post and (post.position - p).magnitude < 4.5 then best, label = { army = true }, L("army.talk") end
  if best then
    if hud then hud.showPrompt(label) end
    if Input.GetKeyDown("e") then
      if hud then hud.hidePrompt() end
      if best.army then dialog = "army"; lp.open("army", L("army.title")); armyRefresh()
      elseif best.scene then
        if best.scene == "ARRIVE" then
          if gate and gate.activeSelf then if hud then hud.showSubtitle(L("army.notYet"), 3) end else trip.arrive() end
        else trip.leaveMap(best.scene, best.hf, best.hc, self.exposure * best.exp, best.carOk, "") end
      elseif best.id then
        state.set("trip.searched." .. self.segKey .. best.id, true)
        tm.skipMinutes(20)
        if string.sub(best.id, 1, 9) == "policecar" then
          -- a police car: a vest, a weapon and some ammunition in the trunk
          local weapons = { "pistol", "shotgun", "knife" }
          local wpn = weapons[math.random(1, #weapons)]
          inv.add("aaron", "vest", 1); inv.add("aaron", wpn, 1); inv.add("aaron", "ammo", math.random(1, 2))
          if hud then hud.showSubtitle(string.format(L("trunk.loot"), L("item." .. wpn)), 4) end
          return
        end
        local w, f = math.random(0, 6), math.random(0, 2) * 0.5
        trip.addSupplies(w, f)
        if math.random() < 0.25 then inv.add("aaron", "first_aid", 1) end
        if hud then hud.showSubtitle(string.format(L("trip.found"), w, f), 3) end
      end
    end
  elseif hud then hud.hidePrompt() end
end
