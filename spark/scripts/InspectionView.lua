-- InspectionView: a static first-person close-up for detailed interactions. open() blends the
-- camera from the isometric view to a fixed framing; the mouse clicks hotspots (child objects
-- named "hs_<id>" with a collider); Esc or right-click blends back. Owners read clicks with
-- consumeEvent(): "hit:<id>" or "closed".
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Interaction & close-ups
-- Inputs (inspector properties): none
-- API (functions other scripts call): open, close, isOpen, getOwner
-- Events / hooks: consumeEvent
-- Talks to: Hud, Localization, PlayerController, SessionState
-- Config keys read: none
-- Session keys (SessionState): uiClosedAt, uiOpen
-- ──────────────────────────────────────────────────
local camGo, camT, camC
local paused = {}
local active, closing = false, false
local owner = ""
local t, dur = 0, 0.6
local fromP, fromR, toP, toR, homeP, homeR
local events = {}
local state, hud, loc, pc
local hoverT = 0
local lastHover = nil
local wasOrtho, oldFov = false, 60

local function L(k) return if loc then loc.t(k) else k end
local function push(e) table.insert(events, e) end
local function lerpV(a, b, k) return Vector3(a.x + (b.x - a.x) * k, a.y + (b.y - a.y) * k, a.z + (b.z - a.z) * k) end

function start()
  local s = go.Find("GameSession_Live")
  if s then state = s:GetComponent("SessionState"); loc = s:GetComponent("Localization") end
  hud = go.transform.parent.gameObject:GetComponent("Hud")
end

function open(o, px, py, pz, rx, ry, rz)
  camGo = go.Find("Camera")
  if not camGo then return end
  camT = camGo.transform
  camC = camGo:GetComponent("Camera")
  paused = {}
  for _, n in ipairs({ "IsoCamera", "FollowCamera", "CutawayController" }) do
    local c = camGo:GetComponent(n)
    if c and c.enabled then c.enabled = false; table.insert(paused, c) end
  end
  homeP, homeR = camT.position, camT.rotation
  if camC then wasOrtho, oldFov = camC.orthographic, camC.fieldOfView; camC.orthographic = false; camC.fieldOfView = 50 end
  if hud then hud.setMinimapVisible(false); hud.hideObjective() end
  fromP, fromR = homeP, homeR
  toP, toR = Vector3(px, py, pz), Quaternion.Euler(rx, ry, rz)
  t, active, closing, owner, events = 0, true, false, o, {}
  if state then state.set("uiOpen", true) end
  local p = go.Find("Player")
  pc = p and p:GetComponent("PlayerController")
  if pc then pc.setLocked(true) end
  -- first person: Aaron stands just behind the camera
  if p then
    local f = toR * Vector3(0, 0, 1)
    local cc = p:GetComponent("CharacterController")
    if cc then cc.enabled = false end
    local q = p.transform.position
    local ccMove = p:GetComponent("CharacterController")
    if ccMove then ccMove.enabled = false end
    p.transform.position = Vector3(px - f.x * 0.7, q.y, pz - f.z * 0.7)
    if ccMove then ccMove.enabled = true end
    if cc then cc.enabled = true end
  end
end

function close()
  if not active or closing then return end
  closing = true
  t = 0
  fromP, fromR = camT.position, camT.rotation
  toP, toR = homeP, homeR
end

function isOpen() return active end
function getOwner() return owner end
function consumeEvent() if #events == 0 then return "" end; return table.remove(events, 1) end
-- test hook: the hotspot under the mouse and the mouse position
function debugHover() local m = Input.mousePosition; local h = nil; if camC then local hit = camC:ScreenPointRaycast(m.x, m.y, 8); h = hit and hit.collider and hit.collider.gameObject.name end; local hp = ""; if camC then local hit2 = camC:ScreenPointRaycast(m.x, m.y, 8); if hit2 then hp = string.format(" d=%.2f p=%.2f,%.2f,%.2f", hit2.distance, hit2.point.x, hit2.point.y, hit2.point.z) end end
  local cp = camT and camT.position or Vector3(0, 0, 0)
  return string.format("%s @%.0f,%.0f t=%.2f%s cam=%.2f,%.2f,%.2f", tostring(h), m.x, m.y, t, hp, cp.x, cp.y, cp.z) end

local function hotspotUnderMouse()
  if not camC then return nil end
  local m = Input.mousePosition
  local hit = camC:ScreenPointRaycast(m.x, m.y, 8)
  if hit and hit.collider then
    local n = hit.collider.gameObject.name
    if string.sub(n, 1, 3) == "hs_" then return string.sub(n, 4) end
  end
  return nil
end

function update()
  if not active then return end
  local dt = Time.unscaledDeltaTime
  t = math.min(dur, t + dt)
  local k = t / dur
  k = k * k * (3 - 2 * k)
  camT.position = lerpV(fromP, toP, k)
  camT.rotation = Quaternion.Slerp(fromR, toR, k)
  if closing then
    if t >= dur then
      for _, c in ipairs(paused) do c.enabled = true end
      if camC then camC.orthographic = wasOrtho; camC.fieldOfView = oldFov end
      if hud then hud.setMinimapVisible(true) end
      active, closing = false, false
      if state then state.set("uiOpen", false); state.set("uiClosedAt", Time.unscaledTime) end
      if pc then pc.setLocked(false) end
      push("closed")
      owner = ""
    end
    return
  end
  if t < dur then return end
  hoverT = hoverT - dt
  if hoverT <= 0 then
    hoverT = 0.15
    local h = hotspotUnderMouse()
    if h ~= lastHover then
      lastHover = h
      if h and hud and loc and loc.has("hs." .. h) then hud.showSubtitle(L("hs." .. h), 1.2) end
    end
  end
  if Input.GetMouseButtonDown(0) then
    local h = hotspotUnderMouse()
    if h then push("hit:" .. h) end
  end
  if Input.GetKeyDown("Escape") or Input.GetMouseButtonDown(1) then close() end
end
