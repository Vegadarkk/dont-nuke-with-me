-- PlayerController: Aaron's movement: walk/run/crouch/jump with keyboard (ZQSD or WASD), gamepad or touch stick; stamina, speed multipliers (flash blindness, injuries), lock during sequences, can throwing.
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Player control & cameras
-- Inputs (inspector properties): walkSpeed (float), runSpeed (float), jumpHeight (float), gravity (float),
--   turnSpeed (float), crouchSpeed (float), throwPrefab (GameObject)
-- API (functions other scripts call): setLocked, setSpeedMul, isCrouched, vestWorn, lastStepNoise, setDrag
-- Events / hooks: none
-- Talks to: MapSystem, PhoneManager, SessionState, SettingsManager, StealthManager, SurfaceNoise, Thrown,
--   WeatherManager
-- Config keys read: none
-- Session keys (SessionState): cans, stamina, uiOpen
-- ──────────────────────────────────────────────────
properties = {
  walkSpeed = { type = float, default = 2.0 },
  runSpeed  = { type = float, default = 6.0 },
  jumpHeight = { type = float, default = 1.3 },
  gravity   = { type = float, default = 20.0 },
  turnSpeed = { type = float, default = 12.0 },
  crouchSpeed = { type = float, default = 0.85 },
  throwPrefab = { type = GameObject },
}

local anim, cc, camT
local velX, velZ, ySpeed = 0.0, 0.0, 0.0

local pad = nil -- gamepad slot 1, looked up until one connects
local settings = nil -- SettingsManager on the Game Session (keyboard layout)
local elapsed, lastGroundedAt = 0.0, -10.0
local speedParam = 0.0
local airTime = 0.0
-- step 3B: crouch, stamina, noise, throwing
local state, stealth, weather, phoneMgr, mapSys
-- a worn bulletproof vest (torso slot): slower running, louder crouched steps (GameConfig vestRunFactor, vestCrouchNoise)
local vestOn, vestT, vestRun, vestNoise, lastNoise = false, 0, 0.9, 1.5, 0
function vestWorn() return vestOn end
-- dragging a body (BodyDrag): speed x mul, no running, every step at least this loud
local dragMul, dragNoise = 1, 0
function setDrag(mul, noise) dragMul = math.clamp(mul or 1, 0.05, 1); dragNoise = noise or 0 end
function lastStepNoise() return lastNoise end
local crouched, locked, exhausted = false, false, false
local stamina, lastStaminaSent = 100.0, -1
local stepTimer = 0.0
local standH, standCY = 1.8, 0.9

local function setCrouch(b)
  crouched = b
  if stealth then stealth.setCrouching(b) end
  if cc then
    if b then cc.height = standH * 0.68; cc.center = Vector3(0, standCY * 0.68, 0)
    else cc.height = standH; cc.center = Vector3(0, standCY, 0) end
  end
end

function setLocked(b) locked = b end
-- slowed down (flash blindness, injuries): 1 = normal
local speedMul = 1
function setSpeedMul(m) speedMul = math.clamp(m, 0, 1) end
function isCrouched() return crouched end

local function mapOpen()
  if mapSys == nil then
    local s = go.Find("GameSession_Live")
    local t = s and s.transform:Find("Session UI/HUD/MapController")
    mapSys = t and t.gameObject:GetComponent("MapSystem") or false
  end
  if state and state.get("uiOpen") then return true end
  -- the map script may not be started yet on the first frames after a scene load
  return mapSys and mapSys.isOpen ~= nil and mapSys.isOpen()
end

local function surfaceFactor()
  local hit = Physics.Raycast(go.transform.position + Vector3(0, 0.5, 0), Vector3(0, -1, 0), 1.5)
  if hit and hit.collider then
    local sn = hit.collider.gameObject:GetComponent("SurfaceNoise")
    if sn then return sn.multiplier end
  end
  return 1.0
end

local function throwItem()
  if not state or state.getNum("cans") <= 0 or not self.throwPrefab then return end
  state.add("cans", -1)
  local fwd = go.transform.forward
  local from = go.transform.position + Vector3(0, 1.4, 0)
  local to = go.transform.position + Vector3(fwd.x, 0, fwd.z) * 9
  local hit = Physics.Raycast(to + Vector3(0, 6, 0), Vector3(0, -1, 0), 12)
  if hit and hit.collider then to = hit.point end
  local o = go.Instantiate(self.throwPrefab)
  local t = o:GetComponent("Thrown")
  if t then t.launch(from, to) end
end

local function moveTowards(cur, tgt, maxDelta)
  local d = tgt - cur
  if d > maxDelta then return cur + maxDelta end
  if d < -maxDelta then return cur - maxDelta end
  return tgt
end

local noSprint = false
function setNoSprint(b) noSprint = b end
function start()
  -- bodies can be dragged on every map: the BodyDrag script rides on the player
  if not go:GetComponent("BodyDrag") then go:AddComponent("BodyDrag") end
  -- and so does the grass / dust wind test (WindCheck)
  if not go:GetComponent("WindCheck") then go:AddComponent("WindCheck") end
  anim = go:GetComponent("CharacterAnimator")
  cc = go:GetComponent("CharacterController")
  local camObj = go.Find("Camera")
  if camObj then camT = camObj.transform end   -- retried in update until found (see there)
  if anim then
    anim.applyRootMotion = false
    anim:SetBool("Grounded", true)
    anim:SetFloat("MotionSpeed", 1.0)
  end
  pad = Gamepad.get(1)
  local s = go.Find("GameSession_Live")
  settings = s and s:GetComponent("SettingsManager")
  state = s and s:GetComponent("SessionState")
  local cfgV = s and s:GetComponent("GameConfig")
  if cfgV then vestRun = cfgV.num("vestRunFactor") or vestRun; vestNoise = cfgV.num("vestCrouchNoise") or vestNoise end
  stealth = s and s:GetComponent("StealthManager")
  weather = s and s:GetComponent("WeatherManager")
  phoneMgr = s and s:GetComponent("PhoneManager")
  if cc then standH = cc.height; standCY = cc.center.y end
  if stealth then stealth.setCrouching(false) end
end

function update()
  if not cc then return end
  local dt = Time.deltaTime
  if dt <= 0 or dt > 0.5 then return end
  elapsed = elapsed + dt

  local h, v = 0.0, 0.0
  -- AZERTY (default): Z/Q/S/D. QWERTY: W/A/S/D. Some browsers report keys by position and
  -- others by letter, so AZERTY also accepts W/A: Z/Q work either way.
  local az = settings == nil or settings.isAzerty()
  if Input.GetKey("w") or (az and Input.GetKey("z")) or Input.GetKey("UpArrow") then v = v + 1 end
  if Input.GetKey("s") or Input.GetKey("DownArrow") then v = v - 1 end
  if Input.GetKey("d") or Input.GetKey("RightArrow") then h = h + 1 end
  if Input.GetKey("a") or (az and Input.GetKey("q")) or Input.GetKey("LeftArrow") then h = h - 1 end

  -- The stick adds to the keys rather than replacing them, so a device with both works. Fields
  -- are read defensively: `t` itself is non-nil as soon as the proxy exists, but the numeric
  -- fields stay nil until TouchControls' start() runs (order across objects is not guaranteed,
  -- and it may have errored) — falling back to 0 here keeps keyboard/mouse input alive either way.
  if not pad then pad = Gamepad.get(1) end
  if pad then
    local st = pad.leftStick
    if math.abs(st.x) > 0.15 or math.abs(st.y) > 0.15 then h = h + st.x; v = v + st.y end
  end

  local len = Math.Sqrt(h * h + v * v)
  local hasInput = len > 0.001
  if hasInput then h = h / len; v = v / len end

  -- camera-relative move direction (flattened camera forward/right). The camera is looked up
  -- until found: in a published game start() can run before it exists.
  if not camT then
    local camObj = go.Find("Camera")
    if camObj then camT = camObj.transform end
  end
  local dirX, dirZ = h, v
  if camT then
    local fwd = camT.forward
    local fx, fz = fwd.x, fwd.z
    local fl = Math.Sqrt(fx * fx + fz * fz)
    if fl > 0.001 then
      fx = fx / fl; fz = fz / fl
      dirX = fx * v + fz * h
      dirZ = fz * v - fx * h
    end
  end

  local running = (Input.GetKey("LeftShift") or Input.GetKey("RightShift")) and not noSprint and dragMul >= 1   -- no sprint while blinded or dragging a body
                  or (pad ~= nil and (pad:isDown("leftShoulder") or pad:isDown("leftStickButton") or pad.rightTrigger > 0.5))
  local uiBusy = phoneMgr ~= nil and phoneMgr.isBusy()
  if Input.GetKeyDown("c") or Input.GetKeyDown("LeftControl") or Input.GetKeyDown("RightControl")
     or (pad ~= nil and not uiBusy and pad:wasPressed("east")) then setCrouch(not crouched) end
  if locked or mapOpen() then hasInput = false end
  if exhausted and stamina > 25 then exhausted = false end
  if stamina <= 1 then exhausted = true end
  running = running and hasInput and not exhausted
  if crouched and running then setCrouch(false) end
  vestT -= dt
  if vestT <= 0 and state then vestT = 0.25; vestOn = state.get("equip.torso") == "vest" end
  local targetSpeed = 0.0
  if hasInput then
    if running then targetSpeed = self.runSpeed * (if vestOn then vestRun else 1) elseif crouched then targetSpeed = self.crouchSpeed else targetSpeed = self.walkSpeed end
    targetSpeed = targetSpeed * speedMul * dragMul
  end
  if (Input.GetKeyDown("g") or (pad ~= nil and not uiBusy and pad:wasPressed("north"))) and not locked then throwItem() end

  velX = moveTowards(velX, dirX * targetSpeed, 25.0 * dt)
  velZ = moveTowards(velZ, dirZ * targetSpeed, 25.0 * dt)
  local curSpeed = Math.Sqrt(velX * velX + velZ * velZ)

  local grounded = cc.isGrounded
  if grounded then
    lastGroundedAt = elapsed
    airTime = 0.0
    if ySpeed < 0 then ySpeed = -2.0 end
  else
    airTime = airTime + dt
  end
  ySpeed = ySpeed - self.gravity * dt
  if cc.enabled then cc:Move(Vector3(velX * dt, ySpeed * dt, velZ * dt)) end

  if curSpeed > 0.05 then
    local tgtY = Quaternion.LookRotation(Vector3(velX, 0, velZ)).eulerAngles.y
    local curY = go.transform.eulerAngles.y
    go.transform:SetEulerAngles(0, Math.LerpAngle(curY, tgtY, dt * self.turnSpeed), 0)
  end

  -- stamina: running drains it, it comes back when walking or standing
  if running and curSpeed > 3 then stamina = math.max(0, stamina - 11 * dt) else stamina = math.min(100, stamina + 9 * dt) end
  if state and math.abs(stamina - lastStaminaSent) > 0.4 then lastStaminaSent = stamina; state.set("stamina", stamina) end
  -- footsteps make noise: run loud, walk medium, crouch quiet; surface and rain change it
  if curSpeed > 0.3 and grounded then
    stepTimer = stepTimer - dt
    if stepTimer <= 0 then
      local base = if curSpeed > 3.5 then 9.0 elseif crouched then 1.2 * (if vestOn then vestNoise else 1) else 4.5
      if dragNoise > 0 then base = math.max(base, dragNoise) end
      stepTimer = if curSpeed > 3.5 then 0.33 elseif crouched then 0.7 else 0.5
      local r = base * surfaceFactor()
      if weather then
        local wet = weather.getWetness()
        if wet > 0.4 and not crouched then r = r * (1 + 0.3 * wet) end
        r = r * (1 - 0.45 * weather.getRain())
      end
      lastNoise = r
      if stealth then stealth.emitNoise(go.transform.position, r, false) end
    end
  else
    stepTimer = 0
  end

  if anim then
    speedParam = moveTowards(speedParam, curSpeed, 15.0 * dt)
    anim:SetFloat("Speed", speedParam)
    anim:SetFloat("MotionSpeed", 1.0)
    anim:SetBool("Crouch", crouched)
    local groundedGrace = (elapsed - lastGroundedAt) < 0.12
    anim:SetBool("Grounded", groundedGrace)
    if groundedGrace then
      if ySpeed <= 0 then anim:SetBool("Jump", false) end
      anim:SetBool("FreeFall", false)
    elseif airTime > 0.15 and ySpeed < 0 then
      anim:SetBool("FreeFall", true)
      anim:SetBool("Jump", false)
    end
  end
end
