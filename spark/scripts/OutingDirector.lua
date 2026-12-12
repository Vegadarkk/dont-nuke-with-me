-- OutingDirector: Aaron outside the shelter after the strike. Dose accrues in real time from
-- the outside rate (7-10 rule, R1 * t^-1.2, more in rain), cut by protective gear; dust
-- contamination builds up and is washed off at the airlock (30 min, 20 L of water) or carried
-- inside. Loot spots hold less each day since the strike (others got there first) and stay
-- emptied once taken. Looters show up more as days pass and when trust is low.
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Outings, looter jobs & sieges
-- Inputs (inspector properties): r1 (Float), stockDays (Float), deconWater (Float), deconMinutes (Float)
-- API (functions other scripts call): saveState, getEvent, forceEvent, getDose, getContam, spotItems,
--   returnNow
-- Events / hooks: none
-- Talks to: ClueManager, Combat, Equipment, FactionManager, FalloutWind, GameConfig, HotZones, Hud, Inventory,
--   KarmaManager, Localization, Looter, SceneLoader, SessionState, TimeManager, WeatherManager
-- Config keys read: none
-- Session keys (SessionState): outing.deconWater, outing.dose, outing.loot, outing.looted., outing.resume,
--   outing.returnScene, outing.waterLeft, sewer.dose
-- ──────────────────────────────────────────────────
properties = {
  r1 = { type = Float, default = 1000 },        -- mSv/h at H+1, same as the shelter simulation
  stockDays = { type = Float, default = 40 },   -- days until the city is picked clean
  deconWater = { type = Float, default = 20 },
  deconMinutes = { type = Float, default = 30 },
}
local function strikeMin() local s0 = go.Find("GameSession_Live"); local t0 = s0 and s0:GetComponent("TimeManager"); return if t0 then t0.strikeMin() else 10075 end
local LOOT = {
  house   = { "canned_case:1", "water_jug:1", "first_aid:1", "hygiene_kit:1", "cigarettes:2", "alcohol:1" },
  store   = { "canned_case:2", "water_pack:2", "rice_bag:1", "cigarettes:3", "batteries:1" },
  pharmacy = { "painkillers:3", "first_aid:1", "inhaler:1", "ki_pills:1" },
  garage  = { "gasoline:1", "plastic_tape:1", "ammo:1" },
}
local tm, inv, state, hud, loc, weather, combat, cfg, karma
local player
local spots = {}            -- { t = transform, kind, items = { {id, n} } , key }
local airlock
local dose, contam = 0, 0
local lastMin = 0
local outMin = 0
local hudT = 0
local near = nil
local day = 0
local done = false
-- random faction clash: type, place and timing differ every run
local EVENTS = { { id = "biker", victim = "bikers", label = "fac.v.bikers", kind = "pistol" }, { id = "neighbor", victim = "neighbors", label = "fac.v.neighbors", kind = "melee" }, { id = "medic", victim = "medics", label = "fac.v.medics", kind = "melee" }, { id = "offer" } }
local ev = nil            -- { def, at, spawned, victim, attackers, recruiter }
local fm

local resumePos = nil
local function L(k) return if loc then loc.t(k) else k end
local function hoursAfter() return math.max(1, (tm.getElapsedMinutes() - strikeMin()) / 60) end
local function rate()
  local r = self.r1 * hoursAfter() ^ -1.2
  local fw = go.Find("GameSession_Live"):GetComponent("FalloutWind")
  if fw then r = r * fw.todayFactor() end
  if weather and weather.getRain() > 0.3 then r = r * 1.3 end
  return r
end
local function protection()
  local f = 1
  if inv.count("aaron", "n95") > 0 then f = f * 0.85 end   -- inhaled dust
  return f
end
local function covered() return inv.count("aaron", "poncho") > 0 end

local function fill(spot, idx)
  local key = "outing.looted." .. spot.t.name
  if state.get(key) then return end
  local f = math.max(0, 1 - day / self.stockDays)
  for _, e in ipairs(LOOT[spot.kind] or {}) do
    local id, n = string.match(e, "([^:]+):(%d+)")
    n = tonumber(n) or 0
    -- deterministic per spot and day: the same visit gives the same result
    local roll = ((idx * 37 + #id * 11 + day * 7) % 100) / 100
    local got = math.floor(n * f + roll * f + 0.25)
    if got > 0 then table.insert(spot.items, { id, got }) end
  end
end

function start()
  local s = go.Find("GameSession_Live")
  if not s then return end
  tm = s:GetComponent("TimeManager"); inv = s:GetComponent("Inventory"); state = s:GetComponent("SessionState")
  loc = s:GetComponent("Localization"); weather = s:GetComponent("WeatherManager"); combat = s:GetComponent("Combat")
  cfg = s:GetComponent("GameConfig"); karma = s:GetComponent("KarmaManager")
  local h = s.transform:Find("Session UI/HUD")
  hud = h and h.gameObject:GetComponent("Hud")
  day = math.max(0, math.floor((tm.getElapsedMinutes() - strikeMin()) / 1440))
  lastMin = tm.getElapsedMinutes()
  local root = go.transform.parent:Find("Loot Spots")
  if root then
    for i = 0, root.childCount - 1 do
      local t = root:GetChild(i)
      local kind = string.match(t.name, "^Loot (%a+)") or "house"
      local sp = { t = t, kind = kind, items = {} }
      fill(sp, i + 1)
      table.insert(spots, sp)
    end
  end
  local a = go.transform.parent:Find("Airlock")
  airlock = a
  fm = s:GetComponent("FactionManager")
  if math.random() < 0.75 and #spots > 0 then
    local def = EVENTS[math.random(1, #EVENTS)]
    if fm and fm.isLooterPath() and def.id == "offer" then def = EVENTS[1] end
    ev = { def = def, at = 15 + math.random() * 60, spot = spots[math.random(1, #spots)], spawned = false, attackers = {} }
  end
  -- looters: more as days pass, more when the survivors distrust us
  local k = if karma then karma.getValue() else 0
  local n = (if day >= 3 then 1 else 0) + (if day >= 10 then 1 else 0) + (if k < -20 then 1 else 0)
  if combat then
    for i = 1, n do
      local sp = spots[#spots - i + 1]
      if sp then local p = sp.t.position; combat.spawnFaction(if i % 2 == 0 then "pistol" else "melee", p.x + 2, p.y, p.z + 2, 55, L("cb.looter"), "looters", not (fm and fm.isLooterPath())) end
    end
  end
  -- back from a save-and-quit: same dose, dust, time outside and place
  local rs = state.get("outing.resume")
  if rs then
    state.set("outing.resume", nil)
    local d0, c0, m0, px, py, pz = string.match(rs, "([%d%.%-]+)|([%d%.%-]+)|([%d%.%-]+)|([%d%.%-]+)|([%d%.%-]+)|([%d%.%-]+)")
    dose, contam, outMin = tonumber(d0) or 0, tonumber(c0) or 0, tonumber(m0) or 0
    resumePos = Vector3(tonumber(px) or 0, tonumber(py) or 0, tonumber(pz) or 0)
    ev = nil
    if hud then hud.showSubtitle(L("out.resumed"), 3) end
    return
  end
  local fwS = s:GetComponent("FalloutWind")
  if hud then hud.showSubtitle(string.format(L("out.start"), day) .. (if fwS then "  " .. fwS.outingLine() else ""), 6) end
end
function saveState()
  local p = player or go.Find("Player")
  local pos = if p then p.transform.position else Vector3(0, 0, 0)
  state.set("outing.resume", string.format("%.3f|%.3f|%.1f|%.2f|%.2f|%.2f", dose, contam, outMin, pos.x, pos.y, pos.z))
end

local function lootSpot(sp)
  local took, left = 0, {}
  -- clothes turn up too (they go to the wardrobe)
  if math.random() < 0.2 then
    local s0 = go.Find("GameSession_Live"); local eqO = s0 and s0:GetComponent("Equipment")
    local cl = eqO and eqO.findCloth() or ""
    if cl ~= "" and hud then hud.showToast(string.format(L("wd.found"), L("cl." .. cl))) end
  end
  for _, it in ipairs(sp.items) do
    local id, n = it[1], it[2]
    local ok = 0
    for i = 1, n do if inv.add("aaron", id, 1) then ok += 1 else break end end
    took += ok
    if ok < n then table.insert(left, { id, n - ok }) end
  end
  sp.items = left
  if #left == 0 then state.set("outing.looted." .. sp.t.name, true) end
  tm.skipMinutes(10)
  if hud then hud.showSubtitle(if took > 0 then string.format(L("out.took"), took) .. (if #left > 0 then "  " .. L("out.full") else "") else L("out.empty"), 2.5) end
end

local function goBack(decon)
  done = true
  local loot = {}
  -- back to the sewers: everything stays in the bag (there is no stockroom down there)
  local toSewers = state.get("outing.returnScene") == "Sewers"
  for e in string.gmatch(inv.list("aaron"), "[^,]+") do
    local id, n = string.match(e, "([^:]+):(%d+)")
    local cat = id and cfg.item(id, "cat")
    if id and not toSewers and cat ~= "tool" and cat ~= "equip" and id ~= "first_aid" then table.insert(loot, e); inv.remove("aaron", id, tonumber(n)) end
  end
  local residual = contam
  if decon then tm.skipMinutes(self.deconMinutes); residual = contam * 0.1; state.set("outing.deconWater", self.deconWater) else state.set("outing.deconWater", 0) end
  if toSewers then
    state.set("sewer.dose", (tonumber(state.get("sewer.dose") or 0) or 0) + dose + residual * 2)
    state.set("outing.dose", nil)
  else
    state.set("outing.dose", dose + residual * 2)   -- dust carried inside keeps irradiating
  end
  state.set("outing.loot", table.concat(loot, ","))
  if hud then hud.hideObjective() end
  local s = go.Find("GameSession_Live")
  local loader = s and s:GetComponent("SceneLoader")
  local back = state and state.get("outing.returnScene") or "Shelter"
  if state then state.set("outing.returnScene", nil) end
  if loader then loader.load(back) end
end

local function evTick(dt)
  if not ev or ev.over then return end
  if not ev.spawned then
    ev.at -= dt
    if ev.at > 0 then return end
    -- it happens within earshot of Aaron
    if not player or (ev.spot.t.position - player.transform.position).magnitude > 30 then return end
    ev.spawned = true
    local p = ev.spot.t.position + Vector3(1.5, 0, 2.5)
    if ev.def.id == "offer" then
      ev.recruiter = combat.spawnFaction("pistol", p.x, p.y, p.z, 60, L("fac.recruiter"), "looters", false)
      if hud then hud.showSubtitle(L("fac.offerSeen"), 4) end
    else
      ev.victim = combat.spawnFaction(ev.def.kind, p.x, p.y, p.z, 140, L(ev.def.label), ev.def.victim, false)
      for i = 1, 2 do table.insert(ev.attackers, combat.spawnFaction(if i == 1 then "melee" else "pistol", p.x + 4 + i, p.y, p.z - 2, 50, L("cb.looter"), "looters", false)) end
      if hud then hud.showSubtitle(string.format(L("fac.clashSeen"), L(ev.def.label)), 4) end
    end
    return
  end
  if ev.def.id == "offer" then return end
  local vlo = ev.victim and ev.victim:GetComponent("Looter")
  local victimDown = vlo == nil or vlo.isDead() or not ev.victim.activeInHierarchy
  local attackersDown, hitLooters = true, false
  for _, a in ipairs(ev.attackers) do
    local lo = a:GetComponent("Looter")
    if lo then
      if lo.wasHitByPlayer() then hitLooters = true end
      if not lo.isDead() and a.activeInHierarchy then attackersDown = false end
    end
  end
  if not (victimDown or attackersDown) then return end
  ev.over = true
  local hitVictim = vlo ~= nil and vlo.wasHitByPlayer()
  if not fm then return end
  if hitLooters and not hitVictim then
    fm.add(ev.def.victim, if victimDown then 10 else 25); fm.add("looters", -30); fm.add("community", 5, true)
    if karma then karma.AddKarma(5, "defended a survivor", false) end
  elseif hitVictim then
    fm.add("looters", 25); fm.add(ev.def.victim, -30)
    if karma then karma.AddKarma(-10, "sided with looters", false) end
  end
end
function getEvent() if not ev then return "" end; return ev.def.id .. (if ev.spawned then ":on" else ":wait") .. (if ev.over then ":over" else "") end
function forceEvent(id) for _, d in ipairs(EVENTS) do if d.id == id then ev = { def = d, at = 0, spot = spots[1], spawned = false, attackers = {} } end end end
function getDose() return dose end
function getContam() return contam end
function spotItems(i) local sp = spots[i]; if not sp then return -1 end; local n = 0; for _, it in ipairs(sp.items) do n += it[2] end; return n end
function returnNow(decon) goBack(decon) end

function update()
  if done or not tm then return end
  if not go.IsAlive(player) then player = go.Find("Player"); if not player then return end end
  if resumePos then
    local cc = player:GetComponent("CharacterController")
    if cc then cc.enabled = false end
    player.transform.position = resumePos
    if cc then cc.enabled = true end
    resumePos = nil
  end
  local now = tm.getElapsedMinutes()
  local dm = now - lastMin
  lastMin = now
  if dm > 0 then
    outMin += dm
    local r = rate()
    local hzO = go.Find("GameSession_Live"):GetComponent("HotZones")
    local pz = go.Find("Player")
    local zf = if hzO and pz then hzO.doseFactor(pz.transform.position.x, pz.transform.position.z) else 1
    dose += r * protection() * dm / 60 * zf
    -- an oilskin sheds the rain and the dust it brings down; a mask keeps the dust out of the lungs
    local s0 = go.Find("GameSession_Live"); local eqO = s0 and s0:GetComponent("Equipment")
    local wet = weather and weather.getRain() > 0.3
    local oil = eqO and eqO.isWorn("oilskin") and wet
    local mask = eqO and eqO.isWorn("gas_mask")
    if oil then eqO.wear("oilskin", 2 * dm / 60) end
    if mask then eqO.wear("gas_mask", 3 * dm / 60) end
    contam += r * dm / 60 * (if covered() then 0.3 else 1) * (if wet then 1.5 else 1) * 0.02 * (if oil then 0.5 else 1) * (if mask then 0.6 else 1)
  end
  if dose >= 6000 and combat then combat.hurtAaron(1000, false, "radiation") end
  evTick(Time.deltaTime)
  -- nearest loot spot or the airlock
  local p = player.transform.position
  local best, bestD = nil, 2.0
  for _, sp in ipairs(spots) do local d = (sp.t.position - p).magnitude; if d < bestD then best, bestD = sp, d end end
  local atLock = airlock ~= nil and (airlock.position - p).magnitude < 2.5
  local rec = ev and ev.recruiter
  local atRec = rec ~= nil and rec.activeInHierarchy and (rec.transform.position - p).magnitude < 2.5 and not ev.over
  local target = if atRec then "recruiter" elseif atLock then "airlock" elseif best then best else nil
  if target ~= near then
    near = target
    if not hud then
    elseif target == "recruiter" then hud.showPrompt(L("fac.prompt.join"))
    elseif target == "airlock" then hud.showPrompt(L("out.prompt.back"))
    elseif target then hud.showPrompt(L("out.prompt.loot." .. target.kind))
    else hud.hidePrompt() end
  end
  if Input.GetKeyDown("e") then
    if near == "recruiter" then if fm then fm.joinLooters() end; ev.over = true; near = nil; if hud then hud.hidePrompt(); hud.showSubtitle(L("fac.joinedSay"), 5) end
    elseif near == "airlock" then goBack(state.get("outing.waterLeft") == nil or (tonumber(state.get("outing.waterLeft")) or 0) >= self.deconWater)
    elseif near then lootSpot(near) end
  end
  hudT -= Time.deltaTime
  if hudT <= 0 and hud then
    hudT = 0.5
    local cm = go.Find("GameSession_Live"):GetComponent("ClueManager")
    local meter = cm ~= nil and cm.getFlag("rad_meter")
    local doseTxt = if meter then string.format(L("out.dose"), dose, rate()) else L("out.doseUnknown")
    local c = if contam > 20 then L("out.c.high") elseif contam > 5 then L("out.c.mid") else L("out.c.low")
    hud.showObjective(L("out.title") .. " — " .. string.format(L("out.hud"), math.floor(outMin / 60), math.floor(outMin % 60), doseTxt, c))
  end
end
