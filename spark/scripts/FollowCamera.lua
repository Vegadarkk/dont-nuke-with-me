-- FollowCamera: third-person orbit camera (drag to look, touch drag on mobile) for maps that do not use the isometric camera.
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Player control & cameras
-- Inputs (inspector properties): distance (float), height (float), pitch (float), minPitch (float),
--   maxPitch (float), orbitSensitivity (float), smooth (float), touchControls (GameObject)
-- API (functions other scripts call): none
-- Events / hooks: none
-- Talks to: TouchControls
-- Config keys read: none
-- Session keys (SessionState): none
-- ──────────────────────────────────────────────────
properties = {
  distance = { type = float, default = 4.5 },
  height = { type = float, default = 1.6 },
  pitch = { type = float, default = 15.0 },
  minPitch = { type = float, default = -20.0 },
  maxPitch = { type = float, default = 70.0 },
  orbitSensitivity = { type = float, default = 0.25 },
  smooth = { type = float, default = 12.0 },
  touchControls = { type = GameObject },
}

-- A third-person orbit camera. Hold the primary mouse button and drag to look around the
-- player; the view stays where it was put. On a touch device, a drag that starts where no UI
-- takes the pointer (see TouchControls.lua's pollLook, which reads raw touches) does the same
-- thing — but through its own lookX/lookY fields, not the raw
-- mouse path below. See the touchActive branch in lateUpdate() for why the two cannot share
-- a path. A gamepad's right
-- stick still arrives here as the same mouse button and delta as the desktop mouse.
--
-- It does not swing itself back behind the player. Movement is camera-relative (PlayerController
-- flattens this camera's forward), so pressing forward already turns the player away from the
-- camera and leaves it behind them; a camera that also chased the player's facing would, while
-- they walked sideways, rotate the meaning of "sideways" under them and spin them in place.
local targetT
local yaw, pitchNow = 0.0, 15.0

local touchScript = nil
-- A GameObject reference, not a direct { type = TouchControls } one: a cross-script
-- type token is not registered yet when the template is seeded, so that property is
-- silently dropped in a new draft. GameObject is always a known type.
local function touchState()
  if not self.touchControls then return nil end
  if not touchScript then touchScript = self.touchControls:GetComponent("TouchControls") end
  return touchScript
end

-- The player is looked up until found rather than once in start(): in a published game a
-- script's start() can run before the object it wants exists, and a camera that gave up there
-- would sit still while the player walked out of frame.
local function acquireTarget()
  local p = go.Find("Player")
  if not p then return false end
  targetT = p.transform
  yaw = targetT.eulerAngles.y
  return true
end

function start()
  pitchNow = self.pitch
  acquireTarget()
  -- The template always ships this wired, so a nil here means the creator deleted the
  -- Touch Controls. That is a supported thing to do: say so once, then run on mouse alone.
  if not self.touchControls then
    Debug.Log("FollowCamera: no Touch Controls found — using mouse look only.")
  end
end

function lateUpdate()
  if not targetT and not acquireTarget() then return end
  local dt = Time.deltaTime
  if dt <= 0 or dt > 0.5 then return end

  -- Touch look adds to the same yaw/pitch the mouse drives, so the orbit maths below is
  -- unchanged regardless of which input produced it. Fields are read defensively: `t` itself
  -- is non-nil as soon as the proxy exists, but lookX/lookY stay nil until TouchControls'
  -- start() runs (order across objects is not guaranteed, and it may have errored) — a bare
  -- `~= 0.0` check against nil is true, which used to walk straight into the arithmetic below.
  --
  -- The read is a CONSUME, not a peek: this is the side that clears lookX/lookY back to 0.0,
  -- immediately after reading them. There is no cross-object callback order — nothing
  -- guarantees TouchControls' lateUpdate runs before or after this one — so a producer-side
  -- clear races whichever consumer happens to run first and can drop the whole frame's delta
  -- before it is ever read. Only the reader knows it has actually consumed the value, so only
  -- the reader may clear it. This consume always runs, even while the controls are inactive
  -- below, so a re-enabled Touch Controls group never hands back a stale leftover delta.
  local t = touchState()
  local touchLookX, touchLookY = 0.0, 0.0
  if t then
    touchLookX = t.lookX or 0.0
    touchLookY = t.lookY or 0.0
    t.lookX, t.lookY = 0.0, 0.0
  end

  -- Touch Controls present AND active is the ONLY source of look while true — it must NOT
  -- also fall through to raw mouse. Input.simulateMouseWithTouches is true in a real WebGL
  -- build (measured: touchSupported=true even on desktop, mousePresent=true, touchCount=0),
  -- so the engine turns every drag on the move stick or a button into a held mouse button
  -- plus mousePositionDelta too. Reading both sources at once means dragging the stick to
  -- move the character also swings the camera. Raw mouse is the FALLBACK, for when the
  -- controls are absent (a creator deleted the group — self.touchControls is nil) or inactive
  -- (TouchControls keeps them hidden on anything that is not a touch device, or a creator
  -- turned the group off) — otherwise desktop mouse-look would be lost entirely.
  --
  -- The test is the CONTROLS' published `controlsVisible`, not the group object's
  -- activeInHierarchy. The group stays active whether or not the controls are on screen —
  -- it has to, or the script that watches for a first touch would stop running — so
  -- activeInHierarchy is now true on desktop too and would wrongly claim touch owns look,
  -- killing mouse look entirely. `or false` covers the frames before TouchControls' start()
  -- has published the field.
  local touchActive = t ~= nil and (t.controlsVisible or false)
  if touchActive then
    if touchLookX ~= 0.0 or touchLookY ~= 0.0 then
      yaw = yaw + touchLookX * self.orbitSensitivity
      pitchNow = Math.Clamp(pitchNow - touchLookY * self.orbitSensitivity, self.minPitch, self.maxPitch)
    end
  elseif Input.GetMouseButton(0) or Input.GetMouseButton(1) then
    local d = Input.mousePositionDelta
    yaw = yaw + d.x * self.orbitSensitivity
    pitchNow = Math.Clamp(pitchNow - d.y * self.orbitSensitivity, self.minPitch, self.maxPitch)
  end

  local tp = targetT.position

  -- Where the camera wants to be: behind the look-at point along the yaw, tilted by the pitch.
  -- Spelled out per component so it leans on nothing but scalar math.
  local lookX, lookY, lookZ = tp.x, tp.y + self.height, tp.z
  local yawRad, pitchRad = yaw * Math.Deg2Rad, pitchNow * Math.Deg2Rad
  local flat = Math.Cos(pitchRad) * self.distance
  local wantX = lookX - Math.Sin(yawRad) * flat
  local wantY = lookY + Math.Sin(pitchRad) * self.distance
  local wantZ = lookZ - Math.Cos(yawRad) * flat
  if wantY < tp.y + 0.3 then wantY = tp.y + 0.3 end   -- never below the feet

  local cur = go.transform.position
  local f = Math.Min(1.0, self.smooth * dt)
  local px = cur.x + (wantX - cur.x) * f
  local py = cur.y + (wantY - cur.y) * f
  local pz = cur.z + (wantZ - cur.z) * f
  go.transform.position = Vector3(px, py, pz)

  -- Aim at the look-at point: Atan2 of the offset to it gives the yaw and pitch, which
  -- SetEulerAngles takes directly. Assigning
  -- transform.rotation = Quaternion.LookRotation(Vector3(dx, dy, dz)) would aim the same way.
  local dx, dy, dz = lookX - px, lookY - py, lookZ - pz
  local flatLen = Math.Sqrt(dx * dx + dz * dz)
  if flatLen * flatLen + dy * dy > 0.0001 then
    local lookYaw = Math.Atan2(dx, dz) * Math.Rad2Deg
    local lookPitch = -Math.Atan2(dy, flatLen) * Math.Rad2Deg
    go.transform:SetEulerAngles(lookPitch, lookYaw, 0)
  end
end