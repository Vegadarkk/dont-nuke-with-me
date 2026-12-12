-- IsoCamera: fixed-angle isometric follow camera with mouse-wheel zoom.
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Player control & cameras
-- Inputs (inspector properties): target (GameObject), yaw (float), pitch (float), distance (float),
--   minDistance (float), maxDistance (float), zoomStep (float), followSharpness (float),
--   zoomSharpness (float), lookAhead (float), fieldOfView (float)
-- API (functions other scripts call): none
-- Events / hooks: none
-- Talks to: PhoneManager
-- Config keys read: none
-- Session keys (SessionState): none
-- ──────────────────────────────────────────────────
local phoneMgr = nil
properties = {
  target = { type = GameObject },
  yaw = { type = float, default = 45.0 },
  pitch = { type = float, default = 48.0 },
  distance = { type = float, default = 26.0 },
  minDistance = { type = float, default = 13.0 },
  maxDistance = { type = float, default = 44.0 },
  zoomStep = { type = float, default = 3.0 },
  followSharpness = { type = float, default = 6.0 },
  zoomSharpness = { type = float, default = 8.0 },
  lookAhead = { type = float, default = 1.6 },
  fieldOfView = { type = float, default = 35.0 },
}

local desired, current
local focus, lastPos
local lead = Vector3(0, 0, 0)
local fwd
local pad = nil

function start()
  local cam = go:GetComponent("Camera")
  if cam then cam.fieldOfView = self.fieldOfView end
  desired = self.distance
  current = desired
  local p, y = math.rad(self.pitch), math.rad(self.yaw)
  fwd = Vector3(math.cos(p) * math.sin(y), -math.sin(p), math.cos(p) * math.cos(y))
  go.transform:SetEulerAngles(self.pitch, self.yaw, 0)
  pad = Gamepad.get(1)
end

function lateUpdate()
  local t = self.target
  if not go.IsAlive(t) then return end
  local dt = Time.deltaTime
  if dt <= 0 then return end

  local scroll = Input.mouseScrollDelta.y
  if phoneMgr == nil then
    local s = go.Find("GameSession_Live")
    phoneMgr = s and s:GetComponent("PhoneManager") or false
  end
  if phoneMgr and phoneMgr.isOpen() then scroll = 0 end
  if scroll ~= 0 then
    desired = math.clamp(desired - math.sign(scroll) * self.zoomStep, self.minDistance, self.maxDistance)
  end
  if not pad then pad = Gamepad.get(1) end
  if pad then
    if pad:isDown("dpadUp") then desired = math.max(self.minDistance, desired - 20 * dt) end
    if pad:isDown("dpadDown") then desired = math.min(self.maxDistance, desired + 20 * dt) end
  end
  current = current + (desired - current) * Math.Clamp01(dt * self.zoomSharpness)

  local pos = t.transform.position
  if not lastPos then lastPos = pos end
  local vx, vz = (pos.x - lastPos.x) / dt, (pos.z - lastPos.z) / dt
  lastPos = pos
  if vx * vx + vz * vz > 400 then vx, vz = 0, 0 end -- ignore teleports
  local want = Vector3(vx, 0, vz) * (self.lookAhead / 6)
  lead = lead + (want - lead) * Math.Clamp01(dt * 2)
  local goal = pos + Vector3(0, 1.0, 0) + lead
  if not focus then focus = goal end
  focus = focus + (goal - focus) * Math.Clamp01(dt * self.followSharpness)
  go.transform.position = focus - fwd * current
end
