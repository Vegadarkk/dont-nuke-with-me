-- StealthGuard: a reusable guard NPC. Patrols at night and notices Aaron by sight (vision cone:
-- shorter at night, in fog and rain, longer with the flashlight; low cover hides a crouching
-- Aaron) or by noise (footsteps, thrown cans, forced doors). Detection meter above the head:
-- unaware -> suspicious (goes to look) -> alert. The cone shows on the ground when stealth matters.
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Stealth
-- Inputs (inspector properties): patrol (GameObject), model (GameObject), body (GameObject),
--   cone (GameObject), meter (GameObject), flashlight (GameObject), viewAngle (float), viewRange (float),
--   walkSpeed (float), runSpeed (float), dutyFrom (float), dutyTo (float), hearing (float)
-- API (functions other scripts call): isOnDuty, canGrab, setHeld, isHonest, isDown, isDead, bodyFound, takedown, release,
--   getState, getMeter
-- Events / hooks: none
-- Talks to: Hud, Localization, PlayerController, StealthManager, TimeManager, WeatherManager
-- Config keys read: none
-- Session keys (SessionState): none
-- ──────────────────────────────────────────────────
properties = {
  patrol = { type = GameObject },
  model = { type = GameObject },
  body = { type = GameObject },          -- the skinned mesh, hidden off duty
  cone = { type = GameObject },
  meter = { type = GameObject },
  flashlight = { type = GameObject },
  viewAngle = { type = float, default = 70.0 },
  viewRange = { type = float, default = 13.0 },
  walkSpeed = { type = float, default = 1.3 },
  runSpeed = { type = float, default = 3.0 },
  dutyFrom = { type = float, default = 20.0 },
  dutyTo = { type = float, default = 6.0 },
  hearing = { type = float, default = 1.0 },
}

local tm, stealth, weather, hud, loc
local player, pc, camT, anim
local points = {}
local wpIdx, waitT = 1, 0
local meterV = 0
local state = "unaware"
local target = nil
local lastSeen, lastSaid = -99, -99
local senseT = 0
local lastNoiseT = 0
local onDuty = nil
local night = true
local range = 10
local fillT, markText
local coneLayers = {}
local LAYER_ALPHA = { 0.05, 0.08, 0.12 }
local speedParam = 0
local lookT = 0
local downUntil = -1      -- game minute he gets up again (knocked out / tied); huge = dead
local held = false
local honest = math.random() < 0.5

local function L(k) return if loc then loc.t(k) else k end

function start()
  local s = go.Find("GameSession_Live")
  if s then
    tm = s:GetComponent("TimeManager"); stealth = s:GetComponent("StealthManager")
    weather = s:GetComponent("WeatherManager"); loc = s:GetComponent("Localization")
    local h = s.transform:Find("Session UI/HUD"); hud = h and h.gameObject:GetComponent("Hud")
  end
  if self.patrol then
    local t = self.patrol.transform
    for i = 0, t.childCount - 1 do table.insert(points, t:GetChild(i).position) end
  end
  anim = self.model and self.model:GetComponent("CharacterAnimator")
  if anim then anim.applyRootMotion = false; anim:SetBool("Grounded", true); anim:SetFloat("MotionSpeed", 1) end
  if self.meter then
    local f = self.meter.transform:Find("Fill"); fillT = f
    local m = self.meter.transform:Find("Mark"); markText = m and m.gameObject:GetComponent("WorldText")
  end
  if self.cone then
    local t = self.cone.transform
    for i = 0, t.childCount - 1 do
      local mr = t:GetChild(i).gameObject:GetComponent("MeshRenderer")
      if mr then table.insert(coneLayers, mr) end
    end
  end
end

local function say(key)
  if Time.time - lastSaid < 6 then return end
  lastSaid = Time.time
  local ss = go.Find("GameSession_Live"); local bk = ss and ss:GetComponent("Barks")
  local GSTATE = { ["guard.huh"] = "suspicious", ["guard.alert"] = "alert", ["guard.lost"] = "giveup", ["guard.caught"] = "caught" }
  if not (bk and ((GSTATE[key] and bk.say(go, "guard", GSTATE[key], true)) or bk.sayText(go, L(key), 3.5, true))) and hud then hud.showSubtitle(L("guard.name") .. " : " .. L(key), 4, false) end
end

local function sense(step)
  local p = player.transform.position
  local me = go.transform.position
  local dx, dz = p.x - me.x, p.z - me.z
  local dist = math.sqrt(dx * dx + dz * dz)
  if dist < 30 and stealth then stealth.guardNear() end
  range = self.viewRange * (if night then 0.65 else 1)
  if weather then range = range / (0.55 + 0.45 * weather.getFog()) * (1 - 0.3 * weather.getRain()) end
  if night and self.flashlight then range = range * 1.35 end
  local seen = false
  local crouch = pc ~= nil and pc.isCrouched()
  if dist < range and dist > 0.01 then
    local f = go.transform.forward
    local dot = (f.x * dx + f.z * dz) / dist
    if dot > math.cos(math.rad(self.viewAngle * 0.5)) then
      local eye = me + Vector3(0, 1.6, 0)
      local tgt = p + Vector3(0, if crouch then 0.75 else 1.4, 0)
      local hit = Physics.LinecastHit(eye, tgt)
      if hit == nil or hit.collider == nil or hit.collider.gameObject.entityId == player.entityId then seen = true end
    end
  end
  if seen then
    local gain = (0.35 + 1.6 * (1 - dist / range)) * (if crouch then 0.5 else 1)
    meterV = meterV + gain * step * 1.4
    lastSeen = Time.time
    target = p
  elseif state == "suspicious" and target ~= nil then
    meterV = meterV - 0.035 * step   -- keeps looking for a while before giving up
  elseif state ~= "alert" or Time.time - lastSeen > 6 then
    meterV = meterV - 0.12 * step
  end
  if stealth then
    local newest = lastNoiseT
    for i = 1, stealth.getNoiseCount() do
      local t = stealth.getNoiseTime(i)
      if t > lastNoiseT then
        if t > newest then newest = t end
        local np = stealth.getNoisePos(i)
        local r = stealth.getNoiseRadius(i) * self.hearing
        if (np.x - me.x) ^ 2 + (np.z - me.z) ^ 2 < r * r then
          meterV = math.max(meterV, 0.45) + 0.08
          target = np
          waitT = 0
        end
      end
    end
    lastNoiseT = newest
  end
  meterV = math.clamp(meterV, 0, 1)
  if meterV >= 1 then
    if state ~= "alert" then state = "alert"; say("guard.alert") end
  elseif state == "alert" then
    if Time.time - lastSeen > 6 and meterV < 0.6 then state = "suspicious"; say("guard.lost") end
  else
    local was = state
    state = if meterV >= 0.3 then "suspicious" else "unaware"
    if state == "suspicious" and was == "unaware" then say("guard.huh") end
  end
  if state == "unaware" then target = nil end
  if state == "alert" and dist < 2.2 then say("guard.caught") end
end

local function face(dx, dz, dt)
  local tgtY = math.deg(math.atan2(dx, dz))
  local curY = go.transform.eulerAngles.y
  go.transform:SetEulerAngles(0, Math.LerpAngle(curY, tgtY, math.min(1, dt * 6)), 0)
end

local function move(dt)
  local dest, speed = nil, 0
  if state == "unaware" then
    if #points > 0 then
      if waitT > 0 then
        waitT = waitT - dt
        go.transform:Rotate(Vector3(0, math.sin(Time.time * 0.8) * 25 * dt, 0))
      else dest = points[wpIdx]; speed = self.walkSpeed end
    end
  elseif state == "suspicious" then
    if target then dest = target; speed = self.walkSpeed * 0.9 end
  else
    dest = target or player.transform.position
    speed = self.runSpeed
  end
  local moved = 0
  if dest then
    local me = go.transform.position
    local dx, dz = dest.x - me.x, dest.z - me.z
    local len = math.sqrt(dx * dx + dz * dz)
    local stopAt = if state == "alert" then 1.8 else 0.5
    if len > stopAt then
      dx, dz = dx / len, dz / len
      face(dx, dz, dt)
      local blocked = Physics.Raycast(me + Vector3(0, 0.9, 0), Vector3(dx, 0, dz), 0.7)
      if blocked and blocked.collider then
        if state == "unaware" then wpIdx = wpIdx % #points + 1 end
      else
        go.transform.position = me + Vector3(dx, 0, dz) * (speed * dt)
        moved = speed
      end
    elseif state == "unaware" then
      wpIdx = wpIdx % #points + 1
      waitT = 2.5
    elseif state == "suspicious" then
      lookT = lookT + dt
      go.transform:Rotate(Vector3(0, 60 * dt, 0))
    end
  end
  if anim then
    speedParam = speedParam + (moved - speedParam) * math.min(1, dt * 8)
    if speedParam <= self.walkSpeed + 0.1 then
      anim:SetFloat("Speed", speedParam / self.walkSpeed * 2.0)
      anim:SetFloat("MotionSpeed", self.walkSpeed / 2.0)
    else
      anim:SetFloat("Speed", speedParam)
      anim:SetFloat("MotionSpeed", 1.0)
    end
  end
end

local function setVisible(b)
  if self.body then self.body:SetActive(b) end
  local col = go:GetComponent("CapsuleCollider")
  if col then col.enabled = b end
  if self.cone then self.cone:SetActive(false) end
  if self.meter then self.meter:SetActive(false) end
  if self.flashlight then self.flashlight:SetActive(false) end
end

local chatT = 20
function update()
  if not tm then return end
  local dt = Time.deltaTime
  if dt <= 0 then return end
  local h = tm.getHourFloat()
  local duty = h >= self.dutyFrom or h < self.dutyTo
  if duty ~= onDuty then
    onDuty = duty
    if downUntil < 1e8 then setVisible(duty) end   -- a dead guard's body stays where it lies
    meterV, state, target = 0, "unaware", nil
  end
  if not onDuty then return end
  if downUntil > 0 then
    if downUntil < 1e8 and tm.getElapsedMinutes() >= downUntil then
      downUntil = -1
      if self.model then self.model.transform.localEulerAngles = Vector3(0, 0, 0) end
      state = "suspicious"; meterV = 0.5
    else return end
  end
  if held then return end
  if not go.IsAlive(player) then
    player = go.Find("Player")
    if not player then return end
    pc = player:GetComponent("PlayerController")
  end
  if not camT then local c = go.Find("Camera"); camT = c and c.transform end
  night = h >= 19.5 or h < 6.5
  if self.flashlight then self.flashlight:SetActive(night) end
  senseT = senseT - dt
  if senseT <= 0 then senseT = 0.15; sense(0.15) end
  -- talks to himself on a quiet round
  chatT = chatT - dt
  if chatT <= 0 then chatT = 30 + math.random() * 25; if state == "unaware" then local ss = go.Find("GameSession_Live"); local bk = ss and ss:GetComponent("Barks"); if bk then bk.say(go, "guard", "patrol", false) end end end
  move(dt)
  -- vision cone on the ground: only when stealth matters
  if self.cone then
    local p = player.transform.position
    local me = go.transform.position
    local near = (p.x - me.x) ^ 2 + (p.z - me.z) ^ 2 < 900
    local show = near and (state ~= "unaware" or (stealth ~= nil and stealth.isCrouching()))
    self.cone:SetActive(show)
    if show then
      -- clip the cone at the first wall straight ahead
      local r = range
      local eye = go.transform.position + Vector3(0, 1.0, 0)
      local f = go.transform.forward
      local hit = Physics.Raycast(eye, Vector3(f.x, 0, f.z), range)
      if hit and hit.collider and hit.collider.gameObject.entityId ~= player.entityId then r = math.max(1.5, hit.distance) end
      local half = math.rad(self.viewAngle * 0.5)
      local sx = r * math.tan(half) / math.tan(math.rad(30))
      self.cone.transform.localPosition = Vector3(0, 0.07, 0)
      self.cone.transform.localRotation = Quaternion.identity
      self.cone.transform.localScale = Vector3(sx, 1, r)
      local c = if state == "alert" then Color(1, 0.22, 0.15, 1) elseif state == "suspicious" then Color(1, 0.58, 0.15, 1) else Color(1, 0.94, 0.62, 1)
      for i, mr in ipairs(coneLayers) do
        local a = LAYER_ALPHA[i] or 0.06
        if state ~= "unaware" then a = a * 1.4 end
        mr:SetOverrideColor("_BaseColor", Color(c.r, c.g, c.b, a))
      end
    end
  end
  if self.meter then
    local show = meterV > 0.02
    self.meter:SetActive(show)
    if show then
      if camT then self.meter.transform.rotation = camT.rotation end
      if fillT then
        fillT.localScale = Vector3(0.8 * meterV, 0.08, 0.02)
        fillT.localPosition = Vector3(-0.4 + 0.4 * meterV, 0, 0)
      end
      if markText then
        markText.text = if state == "alert" then "!" elseif state == "suspicious" then "?" else ""
        markText.color = if state == "alert" then Color(1, 0.3, 0.25, 1) else Color(1, 0.8, 0.3, 1)
      end
    end
  end
end

function isOnDuty() return onDuty == true end
-- arm lock from behind (TakedownUI)
function canGrab(px, pz)
  if not onDuty or downUntil > 0 or held or state == "alert" then return false end
  local p = go.transform.position
  local dx, dz = px - p.x, pz - p.z
  local d = math.sqrt(dx * dx + dz * dz)
  if d > 1.7 or d < 0.01 then return false end
  local f = go.transform.forward
  return (f.x * dx + f.z * dz) / d < -0.2
end
function setHeld(b) held = b; if anim then anim:SetFloat("Speed", 0) end end
function isHonest() return honest end
function isDown() return downUntil > 0 end
function isDead() return downUntil >= 1e8 end
-- a body lies in his view (BodyDrag): fully alert
function bodyFound() if onDuty and downUntil <= 0 then state = "alert"; meterV = 1 end end
function takedown(kind)
  held = false
  meterV, state, target = 0, "unaware", nil
  local now = tm.getElapsedMinutes()
  downUntil = if kind == "ko" then now + 120 elseif kind == "tie" then now + 9 * 60 else 1e9
  if self.cone then self.cone:SetActive(false) end
  if self.meter then self.meter:SetActive(false) end
  if self.flashlight then self.flashlight:SetActive(false) end
  -- every takedown leaves him on the ground, dead or not (BodyDrag: Aaron can drag the body out of sight)
  if self.model then self.model.transform.localEulerAngles = Vector3(-88, 0, 0) end
end
function release(betray)
  held = false
  if betray then state = "alert"; meterV = 1 end
end
function getState() return state end
function getMeter() return meterV end
