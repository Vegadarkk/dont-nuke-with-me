-- WindCheck: L drops a pinch of grass or dust. It drifts with the wind of the moment: a streak runs from Aaron's hand
-- downwind and a line says where it goes and where the wind comes from (exact, but only for now). Added to the player
-- at runtime by PlayerController, so it works on every map.
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Strike & fallout
-- Inputs (inspector properties): none
-- API (functions other scripts call): drop, lastLine, drops, isDrifting
-- Events / hooks: none
-- Talks to: FalloutWind, Hud, SessionState
-- Config keys read: none
-- Session keys (SessionState): uiOpen
-- ──────────────────────────────────────────────────
local fw, hud, state
local line = nil
local t = -1            -- seconds since the drop (-1 = nothing in the air)
local from, dir = Vector3(0, 0, 0), Vector3(0, 0, 1)
local last, count, cool = "", 0, 0
local DRIFT = 2.5       -- seconds the pinch stays in the air; it travels 3 m

function start()
  local s = go.Find("GameSession_Live")
  if s then
    fw = s:GetComponent("FalloutWind"); state = s:GetComponent("SessionState")
    local h = s.transform:Find("Session UI/HUD"); hud = h and h.gameObject:GetComponent("Hud")
  end
end
-- drops the pinch: returns the line shown ("" when nothing is known or it is too soon)
function drop()
  if not fw or cool > 0 then return "" end
  cool = 1
  local y = math.rad(fw.downwindYaw())
  dir = Vector3(math.sin(y), 0, math.cos(y))
  from = go.transform.position + Vector3(0, 1.2, 0)
  if not line then
    line = go:GetComponent("LineRenderer") or go:AddComponent("LineRenderer")
    -- borrow a plain material from Aaron's stand-in so the streak is not drawn with the missing-material pink
    local look = go.transform:Find("StandIn/Look")
    if line and look then
      for i = 0, look.childCount - 1 do
        local mr = look:GetChild(i).gameObject:GetComponent("MeshRenderer")
        if mr and mr.material then line.material = mr.material; break end
      end
    end
    if line then line:SetTint(Color(0.8, 0.72, 0.45, 1)) end
    if line then line.useWorldSpace = true; line.positionCount = 2; line.startWidth = 0.07; line.endWidth = 0.02; line.startColor = Color(0.78, 0.7, 0.45, 0.9); line.endColor = Color(0.78, 0.7, 0.45, 0.2) end
  end
  if line then line.enabled = true; line.SetPosition(line, 0, from); line.SetPosition(line, 1, from) end
  t = 0
  count += 1
  last = fw.grassLine()
  if hud then hud.showSubtitle(last, 5) end
  return last
end
function lastLine() return last end
function drops() return count end
function isDrifting() return t >= 0 end

function update()
  local dt = Time.deltaTime
  if dt <= 0 then return end
  if cool > 0 then cool -= dt end
  if Input.GetKeyDown("l") and not (state and state.get("uiOpen")) then drop() end
  if t < 0 then return end
  t += dt
  local k = math.min(1, t / DRIFT)
  if line then
    line.SetPosition(line, 0, from + dir * (3 * math.max(0, k - 0.35)) + Vector3(0, -1.1 * math.max(0, k - 0.35), 0))
    line.SetPosition(line, 1, from + dir * (3 * k) + Vector3(0, -1.1 * k, 0))
  end
  if t >= DRIFT + 0.5 then t = -1; if line then line.enabled = false end end
end
