-- StealthManager: noise events for the stealth system. Anything can emit a noise (footsteps,
-- a thrown can, a forced door); NPC guards poll recent noises. Shows a fading ring on the
-- ground when stealth is relevant (Aaron crouching, a guard nearby) or the noise is loud.
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Stealth
-- Inputs (inspector properties): ringPrefab (GameObject)
-- API (functions other scripts call): emitNoise, getNoiseCount, getNoisePos, getNoiseRadius, getNoiseTime,
--   setCrouching, isCrouching, guardNear, isGuardNear
-- Events / hooks: none
-- Talks to: none
-- Config keys read: none
-- Session keys (SessionState): none
-- ──────────────────────────────────────────────────
properties = {
  ringPrefab = { type = GameObject },
}

local noises = {}      -- ring buffer of { pos, radius, time }
local head = 0
local MAX = 16
local rings = {}
local ringIdx = 0
local crouching = false
local guardNearUntil = 0

function emitNoise(pos, radius, loud)
  head = head % MAX + 1
  noises[head] = { pos = Vector3(pos.x, pos.y, pos.z), radius = radius, time = Time.time }
  local show = loud or radius >= 10 or crouching or Time.time < guardNearUntil
  if show and self.ringPrefab then
    ringIdx = ringIdx % 6 + 1
    local r = rings[ringIdx]
    if not r or not go.IsAlive(r.obj) then
      local o = go.Instantiate(self.ringPrefab)
      r = { obj = o, mr = o:GetComponent("MeshRenderer") }
      rings[ringIdx] = r
    end
    r.obj:SetActive(true)
    r.obj.transform.position = Vector3(pos.x, pos.y + 0.06, pos.z)
    r.max = radius
    r.age = 0
  end
end

function update()
  local dt = Time.deltaTime
  for _, r in ipairs(rings) do
    if r.age ~= nil and go.IsAlive(r.obj) and r.obj.activeSelf then
      r.age = r.age + dt
      local k = math.min(1, r.age / 0.9)
      local s = 0.3 + r.max * 2 * k
      r.obj.transform.localScale = Vector3(s, 1, s)
      if r.mr then r.mr:SetOverrideColor("_BaseColor", Color(1, 0.8, 0.4, 0.55 * (1 - k))) end
      if k >= 1 then r.obj:SetActive(false) end
    end
  end
end

-- number-only form (tests, UI tools)
function emitNoiseAt(x, y, z, radius, loud) emitNoise(Vector3(x, y, z), radius, loud) end
function getNoiseCount() return MAX end
function getNoisePos(i) local n = noises[i]; return if n then n.pos else Vector3(0, -999, 0) end
function getNoiseRadius(i) local n = noises[i]; return if n then n.radius else 0 end
function getNoiseTime(i) local n = noises[i]; return if n then n.time else -999 end
function setCrouching(b) crouching = b end
function isCrouching() return crouching end
function guardNear() guardNearUntil = Time.time + 1.5 end
function isGuardNear() return Time.time < guardNearUntil end
