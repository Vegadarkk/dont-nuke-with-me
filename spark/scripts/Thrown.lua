-- Thrown: a can or bottle Aaron throws as a distraction. Flies in an arc, then makes a noise
-- where it lands (guards go to look). Disappears after a while.
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Stealth
-- Inputs (inspector properties): flightTime (float), noiseRadius (float)
-- API (functions other scripts call): launch
-- Events / hooks: none
-- Talks to: StealthManager
-- Config keys read: none
-- Session keys (SessionState): none
-- ──────────────────────────────────────────────────
properties = {
  flightTime = { type = float, default = 0.75 },
  noiseRadius = { type = float, default = 10.0 },
}

local from, to = nil, nil
local t = 0
local landed = false
local life = 0

function launch(a, b)
  from, to = a, b
  t = 0
  landed = false
  go.transform.position = a
end

function update()
  if not from then return end
  local dt = Time.deltaTime
  if not landed then
    t = t + dt / self.flightTime
    local k = math.min(1, t)
    local p = from + (to - from) * k + Vector3(0, 3.0 * 4 * k * (1 - k), 0)
    go.transform.position = p
    go.transform:Rotate(Vector3(600 * dt, 200 * dt, 0))
    if k >= 1 then
      landed = true
      local s = go.Find("GameSession_Live")
      local st = s and s:GetComponent("StealthManager")
      if st then st.emitNoise(to, self.noiseRadius, true) end
    end
  else
    life = life + dt
    if life > 20 then go:Destroy() end
  end
end
