-- WindFlag: a flag on a pole outside the shelter. Its cloth (child "Pivot") swings to where the wind of the moment
-- blows (FalloutWind.downwindYaw) and sways a little, so the drift can be read before stepping out.
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Strike & fallout
-- Inputs (inspector properties): none (child "Pivot" holds the cloth)
-- API (functions other scripts call): yaw, windFrom
-- Events / hooks: none
-- Talks to: FalloutWind
-- Config keys read: none
-- Session keys (SessionState): none
-- ──────────────────────────────────────────────────
local fw = nil
local pivot = nil
local base, timer, t = 0, 0, 0
function start()
  local s = go.Find("GameSession_Live")
  fw = s and s:GetComponent("FalloutWind")
  pivot = go.transform:Find("Pivot")
  if fw then base = fw.downwindYaw() end
end
function yaw() return base end
function windFrom() return if fw then fw.dirNow() else "" end
function update()
  local dt = Time.deltaTime
  if dt <= 0 or not pivot then return end
  t += dt
  timer -= dt
  if timer <= 0 and fw then timer = 1; base = fw.downwindYaw() end
  pivot.localEulerAngles = Vector3(0, base + math.sin(t * 2.3) * 6, 0)
end
