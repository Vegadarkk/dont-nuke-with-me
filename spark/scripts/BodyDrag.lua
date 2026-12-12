-- BodyDrag: bodies stay where they fall. K next to a body (a dead fighter, or the night guard knocked out, tied or
-- dead) grabs it: Aaron drags it behind him, slowly (no running) and loudly; K again lets go. A body lying in view of a
-- living guard or fighter (range, view cone, clear line) alerts him once: he comes to look, calls his side, and before
-- the strike the police hear of it (suspicion). Out of sight = nobody's view reaches it. Added to the player at runtime
-- by PlayerController, so it works on every map.
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Stealth & guards
-- Inputs (inspector properties): none
-- API (functions other scripts call): isDragging, toggle, nearBody, bodyCount, foundCount, visibleNow, debugKillNearest
-- Events / hooks: none
-- Talks to: GameConfig, Hud, Localization, Looter, PersuasionManager, PlayerController, SessionState, StealthGuard,
--   TimeManager
-- Config keys read: tune("body")
-- Session keys (SessionState): uiOpen
-- ──────────────────────────────────────────────────
local CFG: any = { grabRange = 1.7, speedMul = 0.4, noise = 7, seeRange = 12, seeAngle = 110, suspicion = 25, key = "k" }
local state, tm, hud, loc, pers, pc
local dragging = nil      -- the body being dragged
local yOff = 0
local checkT, promptT = 0, 0
local seen = {}           -- [body id | watcher id] = true: each watcher reacts to a body once
local foundBodies = {}
local found, visible = 0, 0
local guardObj, guardComp = nil, nil
local looters = {}        -- Looter components by entity id
local nearest = nil

local function L(k) return if loc then loc.t(k) else k end
local function flatDist(a, b) local dx, dz = a.x - b.x, a.z - b.z; return math.sqrt(dx * dx + dz * dz) end
local function looter(o)
  local k = o.entityId
  if looters[k] == nil then looters[k] = o:GetComponent("Looter") or false end
  return looters[k]
end
local function guard()
  if guardComp == nil then guardObj = go.Find("Night Guard"); guardComp = guardObj and guardObj:GetComponent("StealthGuard") or false end
  return guardComp
end
local function isBody(o)
  if not go.IsAlive(o) then return false end
  if guard() and o == guardObj then return guardComp.isDown() end
  local lo = looter(o)
  return lo ~= false and lo.isDead()
end
-- every body on the map: dead fighters (tag Enemy) and the night guard while he is down
local function bodies()
  local out = {}
  local n = go.GetGameObjectWithTagCount("Enemy")
  for i = 0, n - 1 do
    local o = go.GetGameObjectWithTagAt("Enemy", i)
    local lo = o and looter(o)
    if lo and lo.isDead() then table.insert(out, o) end
  end
  if guard() and go.IsAlive(guardObj) and guardObj.activeInHierarchy and guardComp.isDown() then table.insert(out, guardObj) end
  return out
end
local function sees(w, bp, body)
  local me = w.transform.position
  local d = flatDist(me, bp)
  if d > CFG.seeRange then return false end
  if d > 1.5 then
    local f = w.transform.forward
    if (f.x * (bp.x - me.x) + f.z * (bp.z - me.z)) / d < math.cos(math.rad(CFG.seeAngle * 0.5)) then return false end
  end
  local hit = Physics.LinecastHit(me + Vector3(0, 1.6, 0), bp + Vector3(0, 0.3, 0))
  if hit == nil or hit.collider == nil or hit.collider.gameObject == nil then return true end
  local hid = hit.collider.gameObject.entityId
  return hid == body.entityId or hid == w.entityId
end
local function notice(b, w, lo)
  local key = b.entityId .. "|" .. w.entityId
  if seen[key] then return end
  seen[key] = true
  local bp = b.transform.position
  local pos = Vector3(bp.x, bp.y, bp.z)
  if lo then
    lo.alertTo(pos, false)
    -- he calls his side: same faction within 22 m
    local n = go.GetGameObjectWithTagCount("Enemy")
    for i = 0, n - 1 do
      local o = go.GetGameObjectWithTagAt("Enemy", i)
      local l2 = o and o ~= w and looter(o)
      if l2 and not l2.isDead() and l2.getFaction() == lo.getFaction() and flatDist(o.transform.position, w.transform.position) < 22 then l2.alertTo(pos, true) end
    end
  elseif guardComp then guardComp.bodyFound() end
  if not foundBodies[b.entityId] then
    foundBodies[b.entityId] = true
    found += 1
    if hud then hud.showToast(L("body.found")) end
    if pers and tm and tm.getStrikeMinutesLeft() > 0 then pers.addSuspicion(CFG.suspicion) end
    Debug.Log("BodyDrag: body found by " .. w.name)
  end
end
-- who can see which body right now
local function watch()
  local bs = bodies()
  visible = 0
  if #bs == 0 then return end
  local n = go.GetGameObjectWithTagCount("Enemy")
  local me = go.transform.position
  for _, b in ipairs(bs) do
    local bp = b.transform.position
    local inView = false
    if flatDist(bp, me) < 60 then
      for i = 0, n - 1 do
        local o = go.GetGameObjectWithTagAt("Enemy", i)
        local lo = o and o ~= b and looter(o)
        if lo and not lo.isDead() and not lo.followPlayer and lo.getFaction() ~= "shelter" then
          local st = lo.getState()
          if st ~= "surrender" and st ~= "tied" and sees(o, bp, b) then inView = true; notice(b, o, lo) end
        end
      end
      if guard() and guardObj ~= b and guardComp.isOnDuty() and not guardComp.isDown() and sees(guardObj, bp, b) then inView = true; notice(b, guardObj, nil) end
    end
    if inView then visible += 1 end
  end
end
local function findNearest()
  local me = go.transform.position
  local best, bd = nil, CFG.grabRange
  for _, b in ipairs(bodies()) do
    local d = flatDist(b.transform.position, me)
    if d <= bd then best, bd = b, d end
  end
  return best
end
local function drop(say)
  dragging = nil
  if pc then pc.setDrag(1, 0) end
  if say and hud then hud.showSubtitle(L("body.dropped"), 2) end
end
local function grab(o)
  dragging = o
  yOff = o.transform.position.y - go.transform.position.y
  if pc then pc.setDrag(CFG.speedMul, CFG.noise) end
  if hud then hud.showSubtitle(L("body.dragging"), 3) end
end

function start()
  local s = go.Find("GameSession_Live")
  if s then
    state = s:GetComponent("SessionState"); tm = s:GetComponent("TimeManager"); loc = s:GetComponent("Localization")
    pers = s:GetComponent("PersuasionManager")
    local h = s.transform:Find("Session UI/HUD"); hud = h and h.gameObject:GetComponent("Hud")
    local cfg = s:GetComponent("GameConfig")
    local t = cfg and cfg.tune("body")
    if t then for k, v in pairs(t) do CFG[k] = v end end
  end
  pc = go:GetComponent("PlayerController")
end

function isDragging() return dragging ~= nil end
function nearBody() return nearest ~= nil end
function bodyCount() return #bodies() end
function foundCount() return found end
function visibleNow() watch(); return visible end
-- K: grab the nearest body, or let go of the one in hand. Returns "grab" | "drop" | "none".
function toggle()
  if dragging then drop(true); return "drop" end
  local o = findNearest()
  if o then grab(o); return "grab" end
  return "none"
end
-- tests: the nearest living fighter within 30 m drops dead
function debugKillNearest()
  local me = go.transform.position
  local best, bd = nil, 30
  local n = go.GetGameObjectWithTagCount("Enemy")
  for i = 0, n - 1 do
    local o = go.GetGameObjectWithTagAt("Enemy", i)
    local lo = o and looter(o)
    if lo and not lo.isDead() then local d = flatDist(o.transform.position, me); if d < bd then best, bd = lo, d end end
  end
  if best then best.takeHit(9999, false, false); return true end
  return false
end

function update()
  local dt = Time.deltaTime
  if dt <= 0 or not pc then return end
  if dragging then
    if not isBody(dragging) then drop(false)
    else
      local p = go.transform.position
      local f = go.transform.forward
      dragging.transform.position = Vector3(p.x - f.x * 0.9, p.y + yOff, p.z - f.z * 0.9)
    end
  end
  if Input.GetKeyDown(CFG.key) and not (state and state.get("uiOpen")) then toggle() end
  promptT -= dt
  if promptT <= 0 then
    promptT = 0.25
    nearest = if dragging then nil else findNearest()
    if nearest and hud and not (state and state.get("uiOpen")) then hud.showSubtitle(L("body.prompt"), 0.4) end
  end
  checkT -= dt
  if checkT <= 0 then checkT = 0.5; watch() end
end
