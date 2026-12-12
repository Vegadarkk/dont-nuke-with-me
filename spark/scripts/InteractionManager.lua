-- InteractionManager: one per map. Finds the nearest Interactable in reach of the player,
-- shows its prompt and runs it on E (or the gamepad's south button).
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Interaction & close-ups
-- Inputs (inspector properties): player (GameObject), interactKey (string), introKey (string)
-- API (functions other scripts call): getCurrentLocationId, getInteractionCount, lockSeconds, startLock, lockResult,
--   isActing, actionInfo (timed pick / force of locks, GameConfig tune("locks"))
-- Events / hooks: none
-- Talks to: BarterUI, Hud, InspectSpot, Interactable, KarmaManager, Localization, PauseMenu, PcTerminal,
--   PlayerController, SceneLoader, SessionState, ShelterUI, ShopUI, StealthManager, TalkUI
-- Config keys read: none
-- Session keys (SessionState): uiClosedAt, uiOpen
-- ──────────────────────────────────────────────────
properties = {
  player = { type = GameObject },
  interactKey = { type = string, default = "e" },
  introKey = { type = string, default = "" },
}

local points = {}
local current = nil
local pad = nil
local hud, pause, loader, loc
local interactions = 0
local promptTimer = 0
local introDone = false
local tickTimer = 0
local action = nil      -- forcing or picking a lock: { comp, kind, t, dur, noise, pos }
local stealth, karma, pc
local shop, state, talk, shelterUI, pcTerm

function start()
  local n = go.GetGameObjectWithTagCount("Interactable")
  for i = 0, n - 1 do
    local o = go.GetGameObjectWithTagAt("Interactable", i)
    local c = o and o:GetComponent("Interactable")
    if c then table.insert(points, { obj = o, comp = c, pos = o.transform.position, hours = (c.kind == "location" and not c.alwaysOpen) or c.kind == "door" }) end
  end
  local s = go.Find("GameSession_Live")
  if s then
    local h = s.transform:Find("Session UI/HUD")
    hud = h and h.gameObject:GetComponent("Hud")
    pause = s:GetComponent("PauseMenu")
    loader = s:GetComponent("SceneLoader")
    loc = s:GetComponent("Localization")
    stealth = s:GetComponent("StealthManager")
    state = s:GetComponent("SessionState")
    local pcT = s.transform:Find("Session UI/HUD/PanelController")
    shop = pcT and pcT.gameObject:GetComponent("ShopUI")
    talk = pcT and pcT.gameObject:GetComponent("TalkUI")
    shelterUI = pcT and pcT.gameObject:GetComponent("ShelterUI")
    pcTerm = pcT and pcT.gameObject:GetComponent("PcTerminal")
    karma = s:GetComponent("KarmaManager")
  end
  if self.player then pc = self.player:GetComponent("PlayerController") end
  pad = Gamepad.get(1)
end

local scanT = 0
local function retinaMul() local s0 = go.Find("GameSession_Live"); local st0 = s0 and s0:GetComponent("SessionState"); return if st0 and st0.get("aaron.retina") then 1.25 else 1 end   -- retinal burn: searching and looting 25 % slower
function debugRetinaMul() return retinaMul() end
-- locks (GameConfig TUNE.locks): pick time fixed per lock between pickMin and pickMax, force time, noise, who interrupts
local function lockCfg() local s0 = go.Find("GameSession_Live"); local c0 = s0 and s0:GetComponent("GameConfig"); return (c0 and c0.tune("locks")) or {} end
function lockSeconds(lockId, kind)
  local t = lockCfg()
  if kind == "force" then return (t.forceSeconds or 4) * retinaMul() end
  local h = 0
  for i = 1, #lockId do h = (h * 31 + string.byte(lockId, i)) % 1000 end
  local lo, hi = t.pickMin or 5, t.pickMax or 8
  return (lo + (hi - lo) * h / 999) * retinaMul()
end
-- someone sees Aaron at work: a police officer, a guard nearby, or an enemy with a clear line of sight
local function seenBy()
  local range = lockCfg().seenRange or 12
  local cp = go:GetComponent("CrowdPersuasion")
  if cp and cp.policeDistance() < range then return "police" end
  -- guards and enemies within range with a clear line of sight (walls hide Aaron)
  local p = self.player.transform.position
  for _, tag in ipairs({ "Guard", "Enemy" }) do
    local n = go.GetGameObjectWithTagCount(tag)
    for i = 0, n - 1 do
      local e = go.GetGameObjectWithTagAt(tag, i)
      if e and e.activeInHierarchy and (e.transform.position - p).magnitude < range then
        local lo = e:GetComponent("Looter")
        local sg = e:GetComponent("StealthGuard")
        if not ((lo and lo.isDead()) or (sg and sg.isDown())) then
          local from, to = e.transform.position + Vector3(0, 1.6, 0), p + Vector3(0, 1.2, 0)
          local d = to - from
          local blocked = Physics.Raycast(from, d.normalized, math.max(0.1, d.magnitude - 0.5))
          if not blocked then return if tag == "Guard" then "guard" else "enemy" end
        end
      end
    end
  end
  return nil
end
-- lock actions started by other scripts (a drawer close-up, a padlock, a car door): poll lockResult(id)
local lockResults = {}
function startLock(kind, lockId, x, y, z)
  if action then return false end
  action = { comp = nil, ext = lockId, kind = kind, t = 0, dur = lockSeconds(lockId, kind), noise = 0, pos = Vector3(x, y, z), seenT = 0 }
  lockResults[lockId] = "running"
  if kind == "pick" and stealth then stealth.emitNoise(action.pos, lockCfg().pickNoise or 1.5, false) end
  if pc then pc.setLocked(true) end
  return true
end
function lockResult(lockId)
  local r = lockResults[lockId] or ""
  if r ~= "running" then lockResults[lockId] = nil end
  return r
end
function isActing() return action ~= nil end
function actionInfo() if not action then return "" end; return string.format("%s|%s|%.2f|%.2f", action.kind, action.ext or (action.comp and action.comp.locationId) or "", action.t, action.dur) end
function update()
  if not hud or not go.IsAlive(self.player) then return end
  if loader and loader.isBusy() then return end
  if not introDone then
    introDone = true
    if self.introKey ~= "" and loc then hud.showToast(loc.t(self.introKey)) end
  end
  if pause and pause.isPaused() then return end
  tickTimer = tickTimer - Time.deltaTime
  if tickTimer <= 0 then
    tickTimer = 1
    for _, it in ipairs(points) do if it.hours and it.obj.activeInHierarchy then it.comp.tick() end end
  end
  local best, bestD = current, math.huge
  scanT -= Time.unscaledDeltaTime
  if scanT <= 0 then
    scanT = 0.1   -- nearest point searched 10 times a second (performance)
    best = nil
    local p = self.player.transform.position
    for _, it in ipairs(points) do
      if it.dyn == nil then it.dyn = it.comp.dynamicPosition == true; it.r = it.comp.radius or 2 end   -- read once, not 10x a second
      if it.dyn then it.pos = it.obj.transform.position end
      local dx, dz = it.pos.x - p.x, it.pos.z - p.z
      local d = dx * dx + dz * dz
      if not it.obj.activeInHierarchy then d = math.huge end
      if math.abs(it.pos.y - p.y) > 2.2 then d = math.huge end
      local r = it.r
      if d <= r * r and d < bestD then best, bestD = it, d end
    end
  end
  promptTimer = promptTimer - Time.deltaTime
  if best ~= current or (current and promptTimer <= 0) then
    if best ~= current then hud.hideCard() end
    current = best
    promptTimer = 0.5
    if current then hud.showPrompt(current.comp.getPrompt()) else hud.hidePrompt() end
  end
  if action then
    action.t = action.t + Time.deltaTime
    local k = math.min(1, action.t / action.dur)
    hud.showPrompt(loc.f(if action.kind == "force" then "door.forcing" else "door.picking", math.floor(k * 100)))
    if action.kind == "force" then
      action.noise = action.noise - Time.deltaTime
      if action.noise <= 0 then action.noise = 0.8; if stealth then stealth.emitNoise(action.pos, lockCfg().forceNoise or 15, true) end end
    else
      -- picking is quiet but slow: anyone who sees Aaron at it stops him
      action.seenT = (action.seenT or 0) - Time.deltaTime
      if action.seenT <= 0 then
        action.seenT = 0.25
        local who = seenBy()
        if who then
          if action.ext then lockResults[action.ext] = "interrupted" end
          local s0 = go.Find("GameSession_Live")
          local tm0 = s0 and s0:GetComponent("TimeManager")
          if who == "police" and tm0 and tm0.getElapsedMinutes() < tm0.strikeMin() then local pers0 = s0:GetComponent("PersuasionManager"); if pers0 then pers0.addSuspicion(lockCfg().seenSuspicion or 20) end end
          if state then state.set("lock.lastInterrupt", who) end
          hud.showToast(loc.t("lock.seen"))
          if pc then pc.setLocked(false) end
          action = nil; current = nil
          return
        end
      end
    end
    if k >= 1 then
      local c = action.comp
      local how = if action.kind == "force" then "forced" else "picked"
      if state then state.set("lock.last", (action.ext or (c and c.locationId) or "") .. ":" .. how .. ":" .. string.format("%.1f", action.dur)) end
      if action.ext then lockResults[action.ext] = how; c = nil
      else c.finishDoor(how) end
      if c and c.kind == "trunk" then c.interact() end
      hud.showToast(loc.t("lock.done." .. how))
      if c and (c.flagId == "breakin" or c.flagId == "backdoor" or c.kind == "pickup") then
        local s0 = go.Find("GameSession_Live")
        local tm0 = s0 and s0:GetComponent("TimeManager")
        local cfg0 = s0 and s0:GetComponent("GameConfig")
        if tm0 and tm0.getElapsedMinutes() < tm0.strikeMin() then
          if action.kind == "force" and math.random() < ((cfg0 and cfg0.num("breakinPoliceChance")) or 0.5) then
            local pers0 = s0:GetComponent("PersuasionManager")
            if pers0 then pers0.addSuspicion(45) end
            local gm0 = go.Find("Game Managers")
            local cp0 = gm0 and gm0:GetComponent("CrowdPersuasion")
            if cp0 then cp0.movePolice(action.pos.x + 9, action.pos.z - 4) end
            hud.showToast(loc.t("breakin.police"))
          end
        end
      end
      if action.kind == "force" then
        if stealth then stealth.emitNoise(action.pos, lockCfg().forceEndNoise or 20, true) end
        -- forcing costs no karma: its price is the noise that draws nearby enemies
      end
      if pc then pc.setLocked(false) end
      action = nil
      current = nil
    end
    return
  end
  if state and (state.get("uiOpen") or Time.unscaledTime - (state.get("uiClosedAt") or -10) < 0.2) then
    if state.get("uiOpen") then hud.hidePrompt(); current = nil end
    return
  end
  local pressed = Input.GetKeyDown(self.interactKey)
  if not pressed then
    if not pad then pad = Gamepad.get(1) end
    if pad and pad:wasPressed("south") then pressed = true end
  end
  local secondary = Input.GetKeyDown("f") or (pad ~= nil and pad:wasPressed("west"))
  local ck = current and current.comp.kind
  if (pressed or secondary) and current and (ck == "door" or ck == "teleport" or ck == "pickup" or ck == "trunk") and current.comp.isLocked() then
    local c = current.comp
    local kind = nil
    if secondary and c.canForce() then kind = "force"
    elseif pressed and c.canPick() then kind = "pick"
    elseif pressed and c.canForce() then kind = "force" end
    if kind then
      action = { comp = c, kind = kind, t = 0, dur = lockSeconds(c.locationId, kind), noise = 0, pos = current.pos, seenT = 0 }
      if kind == "pick" and stealth then stealth.emitNoise(current.pos, lockCfg().pickNoise or 1.5, false) end
      hud.hideCard()
      if pc then pc.setLocked(true) end
      return
    end
  end
  if pressed and current then
    local c = current.comp
    if hud.isCardOpen() and c.kind ~= "cable" then
      hud.hideCard()
    else
      if tostring(c.kind) == "view" then
        local spot = current.obj:GetComponent("InspectSpot")
        if spot then hud.hideCard(); hud.hidePrompt(); spot.enter(); return end
      end
      if tostring(c.kind) == "monitor" and pcTerm and c.isPowered() then hud.hideCard(); hud.hidePrompt(); pcTerm.open(); return end
      if tostring(c.kind) == "trader" then
        local pcT = go.Find("GameSession_Live").transform:Find("Session UI/HUD/PanelController")
        local bt = pcT and pcT.gameObject:GetComponent("BarterUI")
        if bt then hud.hideCard(); hud.hidePrompt(); bt.open(c.personId, c.getTitle()); return end
      end
      if tostring(c.kind) == "person" and talk then hud.hideCard(); hud.hidePrompt(); talk.open(c.personId, c.getTitle()); return end
      if tostring(c.kind) == "shelter" and shelterUI then hud.hideCard(); hud.hidePrompt(); shelterUI.open(c.shelterId, c.getTitle()); return end
      if tostring(c.kind) == "location" and c.storeId ~= "" and shop and (c.isOpen() or c.storeId == "freshway" or c.storeId == "supermarket") then
        hud.hideCard(); hud.hidePrompt()
        shop.openStore(c.storeId, c.getTitle())
        return
      end
      if tostring(c.kind) == "generator" then
        local hp = go:GetComponent("HospitalPower")
        if hp then hud.hideCard(); hud.hidePrompt(); hp.openMenu(); return end
      end
      local result = c.interact()
      interactions = interactions + 1
      if result == "teleport" then
        local dest = c.target
        if go.IsAlive(dest) then
          -- interiors sleep (inactive) until entered: wake the one we are going into before moving Aaron
          local up = dest.transform
          while up and up.gameObject do   -- the scene root above top-level objects has no game object
            if string.sub(up.gameObject.name, 1, 11) == "Interior - " or up.gameObject.name == "Valve Vault 9 Interior" then up.gameObject:SetActive(true); break end
            up = up.parent
          end
          local cc = self.player:GetComponent("CharacterController")
          if cc then cc.enabled = false end
          local ccMove = self.player:GetComponent("CharacterController")
          if ccMove then ccMove.enabled = false end
          self.player.transform.position = dest.transform.position
          if ccMove then ccMove.enabled = true end
          if cc then cc.enabled = true end
          if loc then hud.showToast(loc.t(c.actionKey)) end
        end
        result = "none"
        current = nil
      end
      if result ~= "none" then
        hud.showCard(c.getTitle(), c.getBody(), c.getStatusText(), c.getStatusKind())
        hud.showPrompt(c.getPrompt())
      end
      if result == "clue" and loc then hud.showToast(loc.t("toast.clue")) end
      if result == "pickup" and loc then hud.showToast(loc.f("toast.pickup", c.getTitle())) end
    end
  end
end

function getCurrentLocationId()
  if current then return current.comp.locationId end
  return ""
end

function getInteractionCount() return interactions end
