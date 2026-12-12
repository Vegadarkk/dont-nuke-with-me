-- Interactable: anything Aaron can use with E. InteractionManager finds it by the Interactable tag.
-- kind: "location" (shop/building card with opening hours), "inspect" (short description),
--       "cable" (inspect, then plug in: powers 'target'), "monitor" (reveals clueId once powered),
--       "exit" (loads sceneName through the SceneLoader), "teleport" (elevators),
--       "generator" (the hospital backup generator: InteractionManager opens HospitalPower's refuel / siphon menu),
--       "pickup" (gives itemId once: crowbar, pickgun, can), "door" (locked door: target is the
--       hinge; opens during its hours, or forced with a crowbar / picked with a pick gun).
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Interaction & close-ups
-- Inputs (inspector properties): kind (string), locationId (string), nameKey (string), descKey (string),
--   actionKey (string), radius (float), alwaysOpen (bool), openHour (float), closeHour (float),
--   closedOnSunday (bool), target (GameObject), flagId (string), clueId (string), sceneName (string),
--   itemId (string), amount (int), closedOnGasCut (bool), gasAppliance (string), storeId (string), dynamicPosition (bool),
--   personId (string), shelterId (string), keyItem (string)
-- API (functions other scripts call): isLocked, canPick, canForce, finishDoor, getDoorStatus, isOpen, tick,
--   getPrompt, getTitle, getBody, getStatusText, getStatusKind, interact, isPowered, getVisits, gasWorks
-- Events / hooks: none
-- Talks to: ClueManager, HospitalPower, Hud, Inventory, Localization, MoneyManager, NewsManager, PersuasionManager,
--   SceneLoader, SessionState, StealthManager, StrikeDirector, TensionManager, TimeManager, WardrobeUI
-- Config keys read: none
-- Session keys (SessionState): manhole.open., picked., sewers.entered, spawn.pending, tool., tool.crowbar,
--   tool.pickgun
-- ──────────────────────────────────────────────────
properties = {
  kind = { type = string, default = "location" },
  locationId = { type = string, default = "location" },
  nameKey = { type = string, default = "" },
  descKey = { type = string, default = "" },
  actionKey = { type = string, default = "act.enter" },
  radius = { type = float, default = 2.4 },
  alwaysOpen = { type = bool, default = true },
  openHour = { type = float, default = 9.0 },
  closeHour = { type = float, default = 17.0 },
  closedOnSunday = { type = bool, default = false },
  target = { type = GameObject },
  flagId = { type = string, default = "" },
  clueId = { type = string, default = "" },
  sceneName = { type = string, default = "" },
  itemId = { type = string, default = "" },
  amount = { type = int, default = 1 },
  closedOnGasCut = { type = bool, default = false },
  gasAppliance = { type = string, default = "" },   -- "stove" | "heater": a home gas appliance, dead from the gas cut on
  storeId = { type = string, default = "" },
  dynamicPosition = { type = bool, default = false },
  personId = { type = string, default = "" },    -- kind "person": who to talk to
  shelterId = { type = string, default = "" },
  keyItem = { type = string, default = "" },
  spareKey = { type = string, default = "" },
  lockKind = { type = string, default = "" },    -- kind "pickup": "drawer" = locked until picked or forced (InteractionManager)    -- kind "door": this item opens it too, while picking/forcing still work     -- kind "door": opens only with this item (no picking, no forcing)   -- kind "shelter": which shelter site   -- the point moves during play   -- opens the store screen instead of the card
}
local function strikeMin() local s0 = go.Find("GameSession_Live"); local t0 = s0 and s0:GetComponent("TimeManager"); return if t0 then t0.strikeMin() else 10075 end

local loc, tm, clues, loader
local signText, signStripe
local lastOpen = nil
local timer = 0
local visits = 0
local inspected = false
local state = nil
local picked = false
local justPicked = false
local doorOpenNow = false
local hosp = nil          -- HospitalPower, for the hospital's own objects (locationId "ho_...")

local function doorKey() return "door." .. self.locationId end
local function doorStatus() return if state then state.get(doorKey()) else nil end

local function hoursOpen()
  if not tm or self.openHour == self.closeHour then return false end
  if self.closedOnSunday and tm.getWeekday() == 0 then return false end
  local h = tm.getHourFloat()
  if self.openHour > self.closeHour then return h >= self.openHour or h < self.closeHour end   -- open late, past midnight
  return h >= self.openHour and h < self.closeHour
end

local function swing(angle, damaged)
  local h = self.target
  if not go.IsAlive(h) then return end
  h.transform.localEulerAngles = Vector3(0, angle, 0)
  local dmg = h.transform:Find("Damage")
  if dmg then dmg.gameObject:SetActive(damaged) end
  local panel = h.transform:Find("Panel")
  local mr = panel and panel.gameObject:GetComponent("MeshRenderer")
  if mr then if damaged then mr:SetTint(Color(0.55, 0.48, 0.42, 1)) else mr:ClearTint() end end
end

local function refreshDoor()
  local st = doorStatus()
  if st == "forced" then swing(-62, true); doorOpenNow = true
  elseif st == "picked" then swing(-100, false); doorOpenNow = true
  elseif hoursOpen() then swing(-100, false); doorOpenNow = true
  else swing(0, false); doorOpenNow = false end
end

function isLocked()
  -- a back door (flagId "backdoor") stays locked after the strike too, until picked or forced
  if self.kind == "teleport" and self.flagId == "backdoor" then return doorStatus() == nil end
  -- a locked drawer (pickup with lockKind) or a police car trunk: until picked or forced
  if self.kind == "pickup" then return self.lockKind ~= "" and not picked and doorStatus() == nil end
  if self.kind == "trunk" then return not picked and doorStatus() == nil end
  -- private homes (flagId "breakin"): locked until picked or forced, open to anyone after the strike
  if self.kind == "teleport" then return self.flagId == "breakin" and doorStatus() == nil and not (tm ~= nil and tm.getElapsedMinutes() >= strikeMin()) end
  return self.kind == "door" and not doorOpenNow
end
function canPick() return self.keyItem == "" and state ~= nil and state.has("tool.pickgun") end
function canForce() return self.keyItem == "" and state ~= nil and state.has("tool.crowbar") end
local function haveKey()
  if self.keyItem == "" then return false end
  local s = go.Find("GameSession_Live"); local inv = s and s:GetComponent("Inventory")
  return inv ~= nil and inv.count("aaron", self.keyItem) > 0
end
function finishDoor(how)
  if self.kind ~= "door" then if state then state.set(doorKey(), how) end; return end
  if state then state.set(doorKey(), how) end
  refreshDoor()
end
function getDoorStatus() return doorStatus() or (if doorOpenNow then "open" else "locked") end

local function L(key) return if loc then loc.t(key) else key end

local tension = nil
-- home gas appliances (gasAppliance "stove" / "heater") work until the residential gas cut, never after
function gasWorks()
  if tension == nil then local s = go.Find("GameSession_Live"); tension = s and s:GetComponent("TensionManager") or false end
  return not (tension and tension.isGasCut())
end
function isOpen()
  if self.kind ~= "location" or not tm then return true end
  if self.closedOnGasCut then
    if tension == nil then local s = go.Find("GameSession_Live"); tension = s and s:GetComponent("TensionManager") or false end
    if tension and tension.isGasCut() then return false end
  end
  if self.alwaysOpen then return true end
  if self.closedOnSunday and tm.getWeekday() == 0 then return false end
  local h = tm.getHourFloat()
  return h >= self.openHour and h < self.closeHour
end

local function refreshSign(force)
  local o = isOpen()
  if o == lastOpen and not force then return end
  lastOpen = o
  if signText then
    signText.color = if o then Color(0.97, 0.95, 0.9, 1) else Color(0.2, 0.2, 0.22, 1)
  end
  if signStripe then
    if o then signStripe:ClearOverrides() else signStripe:SetOverrideColor("_EmissionColor", Color(0, 0, 0, 1)) end
  end
end

-- mains power is gone from the strike on (grid and EMP)
local function gridDown() return tm ~= nil and tm.getElapsedMinutes() >= strikeMin() end
-- (the hospital's elevators keep running on its backup generator while it has diesel)
local function elevatorDead() return self.kind == "teleport" and string.sub(go.name, 1, 8) == "Elevator" and gridDown() and not (hosp ~= nil and hosp.isOn()) end
local function powered()
  return clues ~= nil and self.flagId ~= "" and clues.getFlag(self.flagId) and not gridDown()
end

function start()
  local s = go.Find("GameSession_Live")
  if s then
    loc = s:GetComponent("Localization")
    tm = s:GetComponent("TimeManager")
    clues = s:GetComponent("ClueManager")
    loader = s:GetComponent("SceneLoader")
    state = s:GetComponent("SessionState")
  end
  if string.sub(self.locationId, 1, 3) == "ho_" then
    local gmo = go.Find("Game Managers")
    hosp = gmo and gmo:GetComponent("HospitalPower")
  end
  if self.kind == "door" then refreshDoor() end
  if (self.kind == "pickup" or self.kind == "trunk") and state and state.has("picked." .. self.locationId) then
    picked = true
    if go.IsAlive(self.target) then self.target:SetActive(false) end
  end
  if self.kind == "location" then
    local p = go.transform.parent
    if p then
      local st = p:Find("Sign Text")
      signText = st and st.gameObject:GetComponent("WorldText")
      local ss = p:Find("Sign Stripe")
      signStripe = ss and ss.gameObject:GetComponent("MeshRenderer")
    end
    refreshSign(true)
  end
  -- a cable already plugged in earlier this run keeps its screen on when the map reloads
  if self.kind == "cable" and powered() and go.IsAlive(self.target) then self.target:SetActive(true) end
end

-- called about once a second by InteractionManager for places with opening hours
function tick()
  if self.kind == "location" and not self.alwaysOpen then refreshSign(false) end
  if self.kind == "door" then refreshDoor() end
end

local function hourText(h)
  local hh = math.floor(h)
  local mm = math.floor((h - hh) * 60 + 0.5)
  if loc and loc.getLanguage() == "fr" then
    if mm == 0 then return tostring(hh) .. "h" end
    return string.format("%dh%02d", hh, mm)
  end
  local suffix = if hh < 12 or hh == 24 then "AM" else "PM"
  local h12 = hh % 12
  if h12 == 0 then h12 = 12 end
  if mm == 0 then return tostring(h12) .. " " .. suffix end
  return string.format("%d:%02d %s", h12, mm, suffix)
end

function getPrompt()
  local name = L(self.nameKey)
  if self.kind == "location" and not isOpen() then
    return name .. "  (" .. L("card.closed") .. ")"
  end
  if self.kind == "cable" and inspected and not powered() then return L("act.plug") end
  if self.kind == "pickup" and picked then return name .. "  (" .. L("pickup.empty") .. ")" end
  if ((self.kind == "teleport" and (self.flagId == "breakin" or self.flagId == "backdoor")) or self.kind == "pickup" or self.kind == "trunk") and isLocked() then
    if canPick() and canForce() then return loc.f("door.both", name) end
    if canPick() then return loc.f("door.pick", name) end
    if canForce() then return loc.f("door.force", name) end
    return name .. "  (" .. L("door.locked") .. ")"
  end
  if self.kind == "door" then
    if not isLocked() then return loc.f("fmt.prompt", L("act.enter"), name) end
    if haveKey() then return loc.f("fmt.prompt", L("act.unlock"), name) end
    if canPick() and canForce() then return loc.f("door.both", name) end
    if canPick() then return loc.f("door.pick", name) end
    if canForce() then return loc.f("door.force", name) end
    return name .. "  (" .. L("door.locked") .. ")"
  end
  return loc and loc.f("fmt.prompt", L(self.actionKey), name) or name
end

function getTitle()
  if self.kind == "monitor" and powered() then return L("secret.title") end
  return L(self.nameKey)
end

function getBody()
  if self.kind == "monitor" and powered() then return L("secret.body") end
  if self.kind == "door" then
    local st = doorStatus()
    if st == "forced" then return L("door.d.forced") elseif st == "picked" then return L("door.d.picked") end
    if isLocked() and not canPick() and not canForce() then return L(self.descKey) .. "\n\n" .. L("door.needTool") end
  end
  if self.kind == "pickup" and picked then
    if justPicked then justPicked = false; return L(self.descKey) end
    return L("pickup.d.taken")
  end
  if self.kind == "cable" and powered() then
    if visits <= 2 and inspected then return L("i.cable.plugged") end
    return L("i.cable.done")
  end
  return L(self.descKey)
end

function getStatusText()
  if elevatorDead() then return L("card.noPower") end
  if hosp and self.locationId == "ho_fridge" then return hosp.fridgeText() end
  if hosp and self.locationId == "ho_gen" then return hosp.statusText() end
  if self.gasAppliance ~= "" then return L("card.gas." .. self.gasAppliance .. (if gasWorks() then ".on" else ".off")) end
  if self.kind == "location" then
    local hours
    if self.alwaysOpen then
      hours = L("card.allday")
    else
      hours = hourText(self.openHour) .. " – " .. hourText(self.closeHour)
      if self.closedOnSunday then hours = hours .. "  ·  " .. L("card.closedSunday") end
    end
    return L(if isOpen() then "card.open" else "card.closed") .. "  ·  " .. hours
  end
  if self.kind == "monitor" and powered() then return L("card.clueSaved") end
  if self.kind == "door" then
    local st = getDoorStatus()
    return L("door.status." .. st)
  end
  return ""
end

function getStatusKind()
  if self.kind == "location" then return if isOpen() then "open" else "closed" end
  return "info"
end

-- Runs the interaction. Returns "card", "clue" (card + clue toast) or "none".
function interact()
  visits = visits + 1
  if self.kind == "door" and self.keyItem ~= "" and isLocked() and haveKey() then finishDoor("picked"); return "door" end
  if self.kind == "door" and self.spareKey ~= "" and isLocked() then
    local s0 = go.Find("GameSession_Live"); local inv0 = s0 and s0:GetComponent("Inventory")
    if inv0 and inv0.count("aaron", self.spareKey) > 0 then finishDoor("picked"); return "door" end
  end
  Debug.Log("Interact: " .. self.locationId .. " (visit " .. tostring(visits) .. ")")
  if self.kind == "exit" then
    local s = go.Find("GameSession_Live")
    local nw = s and s:GetComponent("NewsManager")
    if nw then nw.queueRadio() end
    if loader then loader.load(self.sceneName) end
    return "none"
  elseif self.kind == "teleport" then
    if elevatorDead() then return "card" end   -- no mains power: elevators are out
    -- a teleport with a clueId stays shut until that clue is known (the vault code)
    if self.clueId ~= "" and clues and not clues.has(self.clueId) then return "card" end
    if self.flagId == "breakin" or self.flagId == "backdoor" then return if isLocked() then "card" else "teleport" end
    -- a shop door: shut outside opening hours, until the strike (then anyone walks in)
    -- (flagId "shuttered": a steel shutter stays down after the strike too, e.g. the locksmith: use the back door)
    if not self.alwaysOpen and not hoursOpen() and (self.flagId == "shuttered" or not (tm and tm.getElapsedMinutes() >= strikeMin())) then return "card" end
    return "teleport"
  elseif self.kind == "pickup" then
    if isLocked() then return "card" end
    if not picked then
      picked = true
      justPicked = true
      if state then
        state.set("picked." .. self.locationId, true)
        local GEAR = { vest = true, ammo = true, pistol = true, shotgun = true, knife = true, painkillers = true, antibiotics = true, gas_mask = true, evidence_key = true, flashlight = true, sm_walkin_key = true, hosp_keycard = true, captain_office_key = true, fire_truck_key = true, ki_pills = true, inhaler = true, rescue_inhaler = true, first_aid = true, iv_fluids = true, fuse_30a = true, fuse_20a = true, fuse_15a = true, fuse_60a = true, road_flare = true, sat_phone = true, mikko_notebook = true }
        if self.itemId == "crowbar" or self.itemId == "pickgun" then state.set("tool." .. self.itemId, true)
        elseif self.itemId == "cash" then
          local s = go.Find("GameSession_Live"); local mm = s and s:GetComponent("MoneyManager")
          if mm then mm.add(self.amount, "loot") end
        elseif GEAR[self.itemId] or self.flagId == "bag" then
          -- police gear goes straight into the bag
          local s = go.Find("GameSession_Live")
          local inv = s and s:GetComponent("Inventory")
          if inv then inv.add("aaron", self.itemId, self.amount) end
          local h = s and s.transform:Find("Session UI/HUD")
          local hud = h and h.gameObject:GetComponent("Hud")
          if hud and self.itemId == "vest" then hud.showToast(L("armor.picked")) end
        else state.add(self.itemId == "" and "items" or (self.itemId .. "s"), self.amount) end
      end
      if go.IsAlive(self.target) then self.target:SetActive(false) end
      return "pickup"
    end
  elseif self.kind == "clothes" then
    -- clothing store (before the strike): opens the character screen in shop mode
    local s = go.Find("GameSession_Live")
    local tmC = s and s:GetComponent("TimeManager")
    if tmC and tmC.getElapsedMinutes() >= strikeMin() then return "card" end
    if not isOpen() then return "card" end
    local w = s and s:GetComponent("WardrobeUI")
    if w then w.openShop() end
    return "none"
  elseif self.kind == "manhole" then
    -- a manhole (crowbar or manhole hook: slow and loud) or a storm drain outfall (walk in)
    local s = go.Find("GameSession_Live")
    local h = s and s.transform:Find("Session UI/HUD")
    local hud = h and h.gameObject:GetComponent("Hud")
    local inv = s:GetComponent("Inventory")
    local outfall = self.flagId == "outfall"
    if not outfall and not (state and state.get("tool.crowbar")) and inv.count("aaron", "manhole_hook") <= 0 then
      if hud then hud.showSubtitle(L("sw.needTool"), 3) end
      return "none"
    end
    local tmM = s:GetComponent("TimeManager")
    local sdM = s:GetComponent("StrikeDirector")
    local wasOpen = state and state.get("manhole.open." .. self.locationId)
    -- during the shockwave countdown only a manhole already open can be reached in time
    if not outfall and not wasOpen and sdM and sdM.inCountdown() then
      if hud then hud.showSubtitle(L("sw.noTime"), 4) end
      return "none"
    end
    if state and not outfall then state.set("manhole.open." .. self.locationId, true) end
    if not outfall and not wasOpen then
      tmM.skipMinutes(15)
      local stealth = s:GetComponent("StealthManager")
      if stealth then stealth.emitNoise(go.transform.position, 18, true) end
    end
    if state then state.set("spawn.pending", "Sewers|" .. self.sceneName); state.set("sewers.entered", true) end
    if loader then loader.load("Sewers") end
    return "none"
  elseif self.kind == "trunk" then
    -- a police car trunk: locked; a crowbar opens it (noisy, and a crime before the strike)
    if picked then return "card" end
    local s = go.Find("GameSession_Live")
    local h = s and s.transform:Find("Session UI/HUD")
    local hud = h and h.gameObject:GetComponent("Hud")
    if isLocked() then if hud then hud.showSubtitle(L("trunk.locked"), 3) end; return "none" end   -- opened by a timed pick or force (InteractionManager)
    picked = true
    if state then state.set("picked." .. self.locationId, true) end
    local inv = s:GetComponent("Inventory")
    local weapons = { "pistol", "shotgun", "knife" }
    local w = weapons[math.random(1, #weapons)]
    inv.add("aaron", "vest", 1); inv.add("aaron", w, 1); inv.add("aaron", "ammo", math.random(1, 2))
    local stealth = s:GetComponent("StealthManager")
    if stealth and doorStatus() == "forced" then stealth.emitNoise(go.transform.position, 16, true) end
    local tmT = s:GetComponent("TimeManager")
    if tmT and tmT.getElapsedMinutes() < strikeMin() then local pers = s:GetComponent("PersuasionManager"); if pers then pers.addSuspicion(25) end end
    if hud then hud.showSubtitle(string.format(L("trunk.loot"), L("item." .. w)), 4) end
    return "none"
  elseif self.kind == "cable" then
    if not inspected then
      inspected = true
    elseif not powered() then
      if clues then clues.setFlag(self.flagId) end
      if go.IsAlive(self.target) then self.target:SetActive(true) end
    end
  elseif self.kind == "inspect" and (self.clueId ~= "" or self.flagId ~= "") then
    if self.flagId ~= "" and clues then clues.setFlag(self.flagId) end
    if self.clueId ~= "" and clues and clues.add(self.clueId) then return "clue" end
  elseif self.kind == "monitor" then
    if powered() and clues and clues.add(self.clueId) then return "clue" end
  end
  return "card"
end

function isPowered() return powered() end
function getVisits() return visits end
