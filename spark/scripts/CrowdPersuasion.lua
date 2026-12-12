-- CrowdPersuasion: warning strangers in the city. Passersby walk the sidewalks near Aaron;
-- E next to one opens a short talk: warn with words, show a piece of evidence, or hand a flyer.
-- G shouts the warning to everyone around. Each stranger reacts: convinced (leaves town, a life
-- warned), skeptic, or hostile (reports Aaron). Classified documents and shouting raise the
-- police suspicion gauge; at 100 Aaron is arrested (24 h in a cell); a second arrest keeps him
-- jailed through the strike. Numbers are tunable below.
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Persuasion, police & arrest
-- Inputs (inspector properties): passerbyPrefab (GameObject), count (Int), radius (Float)
-- API (functions other scripts call): warn, warnCrowd, crowdCount, isChasing, policeCount, policeObject,
--   removePolice, forceArrest, policeDistance, movePolice, shout, walkerCount, walkerReact, nearestIndex
-- Events / hooks: none
-- Talks to: CityGraph, ClueManager, CrowdManager, EndingUI, FactionManager, Hud, InteractionManager,
--   Inventory, KarmaManager, ListPanel, Localization, PersuasionManager, PoliceForce, PrecinctBooking,
--   NpcPhone, SessionState, StealthManager, TensionManager, TimeManager, TrafficManager
-- Config keys read: none
-- Session keys (SessionState): crowd.warned
-- ──────────────────────────────────────────────────
properties = {
  passerbyPrefab = { type = GameObject },
  count = { type = Int, default = 8 },
  radius = { type = Float, default = 22 },
}
local SUS = { plea = 2, flyer = 4, shout = 12 }
local BASE = { plea = 0.12, flyer = 0.22, shout = 0.08 }
local pers, cm, inv, tm, ten, karma, fm, state, hud, loc, lp, ending
local walkers = {}
local player
local talking = nil
local nearW = nil
local shoutCd = 0
local evs = {}
local crowdW = {}          -- the regular crowd's pedestrians, warned the same way (keyed by object)
local police = {}          -- { o, goal, wt }
local crowdMgr
local function crowdList()
  local out = {}
  if crowdMgr == nil then local gm = go.Find("Game Managers"); crowdMgr = (gm and gm:GetComponent("CrowdManager")) or false end
  if crowdMgr and crowdMgr.enabled then
    for i = 1, crowdMgr.getCount() do
      local o = crowdMgr.agentObj(i)
      if o and o.activeInHierarchy then
        if not crowdW[o] then crowdW[o] = { o = o, react = "", goal = o.transform.position, wt = nil, crowd = true } end
        table.insert(out, crowdW[o])
      end
    end
  end
  return out
end

local function L(k) return if loc then loc.t(k) else k end
local function setLabel(w, key, r, g, b) if w.wt then w.wt.text = L(key); w.wt.color = Color(r, g, b, 1) end end

-- walking: before the strike people keep to the sidewalk graph (CityGraph) and cross at crosswalks,
-- waiting while a car is near; a chasing officer takes the navmesh. Everyone avoids people and
-- obstacles ahead, and gets unstuck (sidestep, re-route, then a jump to the nearest sidewalk node).
local graph, traffic
local function getGraph()
  if not graph then local gm = go.Find("Game Managers"); graph = gm and gm:GetComponent("CityGraph") end
  return graph
end
local function planRoute(w, from, goalIdx)
  local g = getGraph()
  if not g then return false end
  local s = g.route(g.nearest(from.x, from.z), goalIdx)
  if s == "" then return false end
  w.route = {}
  for v in string.gmatch(s, "%d+") do table.insert(w.route, tonumber(v)) end
  w.ri = 1; w.crossing = false
  return true
end
local barksC, combatC, crowdT = nil, nil, nil
local function barkW(o, f, s, u)
  if barksC == nil then local ss = go.Find("GameSession_Live"); barksC = ss and ss:GetComponent("Barks") or false end
  if barksC then barksC.say(o, f, s, u == true) end
end
local phoneC = nil
local function phoneRef()
  if phoneC == nil then local gm = go.Find("Game Managers"); phoneC = gm and gm:GetComponent("NpcPhone") or false end
  return phoneC or nil
end
local function CT()
  if crowdT == nil then local ss = go.Find("GameSession_Live"); local c = ss and ss:GetComponent("GameConfig"); crowdT = c and c.tune("crowd") or false end
  return crowdT or nil
end
-- daily routine: shops and work by day, home at night, everyone at the shops on the last day or in a panic
local function routinePoint(c)
  local T = CT()
  if not T or not tm then return nil, false end
  local h = tm.getHourFloat()
  local panic = if ten then ten.getPanic() else 0
  local rush = tm.getStrikeMinutesLeft() <= T.rushMinutesLeft or panic >= T.rushPanic
  local r = math.random()
  local list = nil
  if rush and r < T.rushShopShare then list = T.shops
  elseif h >= 7 and h < 19 then if r < 0.45 then list = T.shops elseif r < 0.75 then list = T.work end
  elseif h >= 19 and h < 23 then if r < 0.5 then list = T.homes elseif r < 0.7 then list = T.shops end
  elseif r < 0.6 then list = T.homes end
  if not list then return nil, false end
  local cands = {}
  local lim = (self.radius * 1.2) ^ 2
  for _, q in ipairs(list) do if (q[1] - c.x) ^ 2 + (q[2] - c.z) ^ 2 < lim then table.insert(cands, q) end end
  if #cands == 0 then return nil, false end
  return cands[math.random(1, #cands)], list == T.shops, list == T.homes
end
local function newGoal(w)
  -- after a failed plan, wait a moment before planning again
  if w.planAt and Time.time < w.planAt then return end
  w.planAt = Time.time + 1.5
  local g = getGraph()
  local c = player and player.transform.position or w.o.transform.position
  local q, shop, home = routinePoint(c)
  w.homeDoor = if q and home then Vector3(q[1], w.o.transform.position.y, q[2]) else nil
  if q and g then
    -- never all on the doorstep: aim 2.5-4.5 m around the door
    local ang, rr = math.random() * 2 * math.pi, 2.5 + math.random() * 2
    local gi = g.nearest(q[1] + math.cos(ang) * rr, q[2] + math.sin(ang) * rr)
    if planRoute(w, w.o.transform.position, gi) then w.goal = g.pos(gi); w.atShop = shop; w.atHome = home; return end
  end
  if g then
    for _ = 1, 4 do
      local gi = g.randomNear(c.x, c.z, 6, self.radius)
      if planRoute(w, w.o.transform.position, gi) then w.goal = g.pos(gi); return end
    end
  end
  w.route = nil; w.goal = w.o.transform.position
end
-- rule: an NPC is never hidden, recycled or teleported on screen or within 40 m of Aaron; every such move is logged
local camHide = nil
local function aaronDist(p) return if player then (Vector3(p.x - player.transform.position.x, 0, p.z - player.transform.position.z)).magnitude else 999 end
local function offscreenAt(p)
  if not go.IsAlive(camHide) then camHide = go.Find("Camera") end
  local cc = camHide and camHide:GetComponent("Camera")
  if not cc then return true end
  local v = cc:WorldToViewportPoint(p)
  return v.z <= 0 or v.x < -0.05 or v.x > 1.05 or v.y < -0.05 or v.y > 1.05
end
local function canHide(p) return aaronDist(p) > 40 and offscreenAt(p) end
local function logHide(reason, o, p) Debug.Log(string.format("[npc] %s %s d=%.1f", reason, o.name, aaronDist(p))) end
local function spotNear(minR, maxR)
  local g = getGraph()
  local c = player and player.transform.position or Vector3(0, 0, 0)
  if g then
    -- (re)appear off screen when possible, so nobody pops into view
    local best = nil
    for _ = 1, 10 do
      local q = g.pos(g.randomNear(c.x, c.z, minR, maxR))
      best = best or q
      if offscreenAt(q) then return q end
    end
    return best
  end
  return c + Vector3(minR, 0, 0)
end
local function others()
  local out = {}
  for _, w in ipairs(walkers) do table.insert(out, w.o) end
  for _, p in ipairs(police) do table.insert(out, p.o) end
  if player then table.insert(out, player) end
  return out
end
local function blockedAhead(p, dir, dist, self0)
  local hit = Physics.Raycast(p + Vector3(0, 0.9, 0), dir, dist)
  return hit ~= nil and hit.collider ~= nil and hit.collider.gameObject ~= self0
end
-- one step towards t with separation and obstacle avoidance; the caller keeps the route
-- wall clearance: a body capsule (0.6-1.5 m above the feet, radius 0.32 m) may never overlap a building
-- collider (anything under an object with CutawayBuilding). Steps that would are refused or slid.
local function inBuilding(tr)
  local p = tr
  for _ = 1, 10 do
    if not p then return false end
    local g = p.gameObject
    if not g then return false end
    if g:GetComponent("CutawayBuilding") then return true end
    p = p.parent
  end
  return false
end
local function wallBlocked(pos)
  local hits = Physics.OverlapCapsule(pos + Vector3(0, 0.6, 0), pos + Vector3(0, 1.5, 0), 0.32)
  for _, c in ipairs(hits) do
    if c and c.transform and not c.isTrigger and inBuilding(c.transform) then return true end
  end
  return false
end
local function stepTowards(w, t, speed, dt, crowd)
  local p = w.o.transform.position
  local d = Vector3(t.x - p.x, 0, t.z - p.z)
  if d.magnitude < 0.05 then return end
  local dir = d.normalized
  local sep = Vector3(0, 0, 0)
  for _, o in ipairs(crowd) do
    if o ~= w.o and go.IsAlive(o) then
      local v = p - o.transform.position
      v = Vector3(v.x, 0, v.z)
      local m = v.magnitude
      if m < 1.5 and m > 0.01 then sep = sep + v.normalized * (1.5 - m) end   -- personal space
    end
  end
  w.side = w.side or (if math.random() < 0.5 then 1 else -1)
  if blockedAhead(p, dir, 0.8, w.o) then dir = (dir + Vector3(dir.z, 0, -dir.x) * w.side * 1.2).normalized end
  local mv = dir + sep * 2.0
  if mv.magnitude < 0.01 then return end
  mv = mv.normalized * math.min(speed * dt, d.magnitude)
  if blockedAhead(p, mv.normalized, mv.magnitude + 0.3, w.o) then mv = Vector3(0, 0, 0) end
  local y = p.y + (t.y - p.y) * math.min(1, dt * 4)
  local np = Vector3(p.x + mv.x, y, p.z + mv.z)
  if wallBlocked(np) then
    local alt = Vector3(p.x + mv.x, y, p.z)
    if not wallBlocked(alt) then np = alt
    else
      alt = Vector3(p.x, y, p.z + mv.z)
      if not wallBlocked(alt) then np = alt else np = Vector3(p.x, y, p.z); mv = Vector3(0, 0, 0) end
    end
  end
  w.o.transform.position = np
  if mv.magnitude > 0.001 then w.o.transform:SetEulerAngles(0, math.deg(math.atan2(mv.x, mv.z)), 0) end
end
-- no progress for a while: sidestep, then re-route, then jump to the nearest sidewalk node
local function unstuck(w, dt)
  w.progT = (w.progT or 0) + dt
  if w.progT < 1.5 then return end
  w.progT = 0
  local p = w.o.transform.position
  -- found inside a facade (spawned or pushed there): back to the nearest sidewalk node
  if wallBlocked(p) then local g0 = getGraph(); if g0 then w.o.transform.position = g0.pos(g0.nearest(p.x, p.z)); newGoal(w); return end end
  local moved = if w.lastP then (Vector3(p.x - w.lastP.x, 0, p.z - w.lastP.z)).magnitude else 1
  w.lastP = p
  if moved > 0.4 then w.stuck = 0; return end
  w.stuck = (w.stuck or 0) + 1
  w.side = -(w.side or 1)
  if w.stuck == 2 then newGoal(w)
  elseif w.stuck >= 3 then
    local g = getGraph()
    if g then w.o.transform.position = g.pos(g.nearest(p.x, p.z)) end
    newGoal(w); w.stuck = 0
  end
end
-- walk the route; true when the goal is reached
local function followRoute(w, speed, dt, crowd)
  local g = getGraph()
  if not g or not w.route or not w.ri or w.ri > #w.route then return true end
  local node = w.route[w.ri]
  local t = g.pos(node)
  if w.ri > 1 and not w.crossing and g.isCrossing(w.route[w.ri - 1], node) then
    if traffic == nil then local tmO = go.Find("Traffic Manager"); traffic = (tmO and tmO:GetComponent("TrafficManager")) or false end   -- cached even when traffic is off (test mode)
    local q = w.o.transform.position
    if traffic and traffic.enabled and traffic.carNear((q.x + t.x) / 2, (q.z + t.z) / 2, 12) then return false end
    w.crossing = true
  end
  local p = w.o.transform.position
  if Vector3(t.x - p.x, 0, t.z - p.z).magnitude < 0.6 then w.ri += 1; w.crossing = false; return w.ri > #w.route end
  stepTowards(w, t, speed, dt, crowd)
  unstuck(w, dt)
  return false
end
-- a chasing officer: navmesh corners straight to Aaron, anywhere
local pathBudgetC = nil
local camCompC = nil
local function offscreenC(cam0, p)
  if not camCompC and cam0 then camCompC = cam0:GetComponent("Camera") end
  if not camCompC then return false end
  local v = camCompC:WorldToViewportPoint(p)
  return v.z < 0 or v.x < -0.15 or v.x > 1.15 or v.y < -0.15 or v.y > 1.15
end
local function regLabel(o) local s0 = go.Find("GameSession_Live"); local b0 = s0 and s0:GetComponent("Barks"); if b0 and b0.registerLabel then b0.registerLabel(o) end end
-- footprint guard: anyone more than 3.5 m from the sidewalk graph (inside a building, stuck in a facade)
-- is put back on the nearest sidewalk node, once a second
local footT, offSeen, pushes, pushOn = 0, 0, 0, true
local stuckRepaths = 0
function stuckCount() return stuckRepaths end
function setFootprintGuard(b) pushOn = b end
function footprintStats() return string.format("off=%d pushed=%d", offSeen, pushes) end
local function footGuard(list, isPolice)
  local g0 = getGraph()
  if not g0 then return end
  for _, w in ipairs(list) do
    if go.IsAlive(w.o) and w.o.activeInHierarchy then
      local p = w.o.transform.position
      local gi = g0.nearest(p.x, p.z)
      local q = gi and g0.pos(gi)
      -- stuck detector: no progress for 3 s (not queueing) -> walk around via a nearby node
      if w.lastP and (Vector3(p.x - w.lastP.x, 0, p.z - w.lastP.z)).magnitude < 0.3 and (w.waitUntil or 0) <= Time.time and w ~= talking then w.stuckT = (w.stuckT or 0) + 1 else w.stuckT = 0 end
      w.lastP = p
      if (w.stuckT or 0) >= 3 then w.stuckT = 0; w.side = -(w.side or 1); stuckRepaths += 1; logHide("stuck-repath", w.o, p); planRoute(w, p, g0.randomNear(p.x, p.z, 4, 12)) end
      if q and (Vector3(q.x - p.x, 0, q.z - p.z)).magnitude <= 1.5 then w.walkBack = nil end
      if q and (Vector3(q.x - p.x, 0, q.z - p.z)).magnitude > 3.5 then
        offSeen += 1
        if pushOn and not w.walkBack then pushes += 1; w.walkBack = true; logHide("walk-back-to-sidewalk", w.o, p); planRoute(w, p, gi); w.goal = q end   -- walks back, never teleports
      end
    end
  end
end
-- street chatter helpers: solo lines from live context; pending conversation replies
local replies = {}
local blRef, bkRef, wmRef = nil, nil, nil
function barkLinesRef() if blRef == nil then local s0 = go.Find("GameSession_Live"); blRef = s0 and s0:GetComponent("BarkLines") or false end; return blRef or nil end
function barksRef() if bkRef == nil then local s0 = go.Find("GameSession_Live"); bkRef = s0 and s0:GetComponent("Barks") or false end; return bkRef or nil end
function soloTopic()
  if wmRef == nil then local s0 = go.Find("GameSession_Live"); wmRef = s0 and s0:GetComponent("WeatherManager") or false end
  local opts = {}
  local h = tm and tm.getHourFloat() or 12
  local days = tm and tm.getStrikeDaysLeft() or 7
  local panic = if ten then ten.getPanic() else 0
  if wmRef and wmRef.getRain() > 0.3 then table.insert(opts, "solo_rain") elseif h >= 9 and h < 18 then table.insert(opts, "solo_clear") end
  if h >= 22 or h < 5 then table.insert(opts, "solo_night") elseif h >= 5 and h < 9 then table.insert(opts, "solo_morning") end
  if days <= 6 then table.insert(opts, "solo_army") end
  if days <= 5 then table.insert(opts, "solo_prices") end
  -- the gas cut and the stove rush: only once the gas is really off (weighted: it is the talk of the day)
  if ten and ten.isGasCut() then table.insert(opts, "solo_gas"); table.insert(opts, "solo_gas"); table.insert(opts, "solo_rush") end
  if days <= 4 then table.insert(opts, "solo_shelves") end
  if panic > 50 or days <= 2 then table.insert(opts, "solo_panic") end
  if #opts == 0 then return "solo_night" end
  return opts[math.random(1, #opts)]
end
-- going home: walk to the door and disappear inside (the one vanish allowed near Aaron)
function doorStep(w, dt)
  local p = w.o.transform.position
  local d = Vector3(w.toDoor.x - p.x, 0, w.toDoor.z - p.z)
  if d.magnitude < 0.8 or Time.time > (w.doorUntil or 0) then
    if d.magnitude < 1.6 or canHide(p) then
      logHide("entered-door", w.o, p)
      w.o.transform.position = spotNear(self.radius * 0.7, self.radius)
    end
    w.toDoor = nil; w.homeDoor = nil; newGoal(w)
  else
    stepTowards(w, w.toDoor, 1.2, dt, {})
  end
end
local function chaseStep(p, target, speed, dt, crowd)
  p.pathT = (p.pathT or 0) - dt
  if p.pathT <= 0 then
    p.pathT = 0.5; p.corners = {}
    if Navigation.isReady then
      local gm0 = if pathBudgetC == nil then go.Find("Game Managers") else nil
      if pathBudgetC == nil then pathBudgetC = (gm0 and gm0:GetComponent("PathBudget")) or false end
      local okB = (not pathBudgetC) or pathBudgetC.take()
      if not okB then p.pathT = 0 end
      local np = if okB then Navigation.CalculatePath(p.o.transform.position, target) else nil
      if np and np.status ~= 2 and np.cornerCount > 1 then for i = 1, np.cornerCount - 1 do table.insert(p.corners, np:GetCorner(i)) end end
    end
  end
  local here = p.o.transform.position
  while p.corners and #p.corners > 0 and Vector3(p.corners[1].x - here.x, 0, p.corners[1].z - here.z).magnitude < 0.5 do table.remove(p.corners, 1) end
  local t = if p.corners and #p.corners > 0 then p.corners[1] else target
  stepTowards(p, t, speed, dt, crowd)
  unstuck(p, dt)
end

function start()
  local s = go.Find("GameSession_Live")
  if not s then return end
  pers = s:GetComponent("PersuasionManager"); cm = s:GetComponent("ClueManager"); inv = s:GetComponent("Inventory"); tm = s:GetComponent("TimeManager")
  ten = s:GetComponent("TensionManager"); karma = s:GetComponent("KarmaManager"); fm = s:GetComponent("FactionManager"); state = s:GetComponent("SessionState")
  loc = s:GetComponent("Localization")
  local h = s.transform:Find("Session UI/HUD")
  hud = h and h.gameObject:GetComponent("Hud")
  local pc = h and h:Find("PanelController")
  lp = pc and pc.gameObject:GetComponent("ListPanel"); ending = pc and pc.gameObject:GetComponent("EndingUI")
end

local function spawnWalkers()
  if not self.passerbyPrefab or #walkers > 0 then return end
  -- two police officers on patrol
  for i = 1, 2 do
    local o = go.Instantiate(self.passerbyPrefab)
    regLabel(o); local lb = o.transform:Find("Label")
    local p = { o = o, react = "", goal = o.transform.position, wt = lb and lb.gameObject:GetComponent("WorldText") }
    o.transform.position = spotNear(10, self.radius); newGoal(p)
    if p.wt then p.wt.text = L("cp.police"); p.wt.color = Color(0.45, 0.65, 1, 1) end
    table.insert(police, p)
  end
  for i = 1, self.count do
    local o = go.Instantiate(self.passerbyPrefab)
    regLabel(o); local lb = o.transform:Find("Label")
    local w = { o = o, react = "", goal = o.transform.position, wt = lb and lb.gameObject:GetComponent("WorldText") }
    -- on a sidewalk, never right next to Aaron
    o.transform.position = spotNear(7, self.radius)
    newGoal(w)
    setLabel(w, if i % 2 == 0 then "cp.passerbyF" else "cp.passerby", 1, 1, 1)
    table.insert(walkers, w)
  end
end

local function arrest()
  if lp and lp.isOpen() then lp.close() end
  pers.onArrested()
  if pers.getArrests() >= 2 then
    -- a second arrest: held in a cell through the strike (special ending)
    local st2 = go.Find("Police Station")
    local bk2 = st2 and st2:GetComponent("PrecinctBooking")
    if bk2 then bk2.jail() end
    if ending then ending.show("jailed") end
    return
  end
  -- sally port -> booking (property bag) -> holding cell for the night -> released in the lobby
  local st = go.Find("Police Station")
  local bk = st and st:GetComponent("PrecinctBooking")
  if bk then bk.arrest()
  else
    tm.skipMinutes(24 * 60)
    local cell = go.Find("Cell Bench")
    if cell and player then local cc = player:GetComponent("CharacterController"); if cc then cc.enabled = false end; player.transform.position = cell.transform.position + Vector3(0, 0.2, 0); if cc then cc.enabled = true end end
  end
  if hud then hud.showToast(L("talk.arrested")) end
end

local function react(w, how, ev)
  local p = BASE[how] or 0
  if how == "evidence" then p = 0.1 + (pers.evidencePoints(ev) or 2) * 0.1 end
  if ten then p = p + ten.getPanic() / 250 end
  if karma then p = p + karma.getValue() / 400 end
  local hostile = 0.12 + (if how == "evidence" and (ev == "work_order" or ev == "mikko_email" or ev == "scada") then 0.1 else 0)
  local roll = math.random()
  if roll < p then
    w.react = "convinced"; setLabel(w, "cp.r.convinced", 0.5, 1, 0.5)
    state.set("crowd.warned", (tonumber(state.get("crowd.warned") or 0) or 0) + 1)
    if karma then karma.AddKarma(1, "warned a stranger", false) end
    if fm then fm.add("community", 1, true) end
  elseif roll > 1 - hostile then
    w.react = "hostile"; setLabel(w, "cp.r.hostile", 1, 0.45, 0.4)
    pers.addSuspicion(20)
  else
    w.react = "skeptic"; setLabel(w, "cp.r.skeptic", 1, 0.85, 0.5)
  end
  return w.react
end

local function refresh()
  lp.setSubtitle(string.format(L("cp.sub"), math.floor(pers.getSuspicion())))
  evs = { "plea" }
  if inv.count("aaron", "flyers") > 0 then table.insert(evs, "flyer") end
  for ev in string.gmatch(pers.evidenceList(), "[^,]+") do if ev ~= "plea" and pers.hasEvidence(ev) then table.insert(evs, ev) end end
  for i, ev in ipairs(evs) do
    lp.setRow(i, if ev == "plea" then L("cp.plea") elseif ev == "flyer" then string.format(L("cp.flyer"), inv.count("aaron", "flyers")) else L("ev." .. ev), "")
  end
  lp.hideRowsFrom(#evs + 1)
  lp.setInfo(L("cp.intro"))
  lp.setButton(1, L("talk.show")); lp.setButton(2, ""); lp.setButton(3, ""); lp.setButton(4, L("talk.leave"))
end

-- a police officer within sight of Aaron
local function policeSees()
  for _, p in ipairs(police) do if (p.o.transform.position - player.transform.position).magnitude < 15 then return true end end
  return false
end
local function warnW(w, how, ev)
  if not w or w.react ~= "" then return "" end
  if policeSees() then pers.addSuspicion(if how == "shout" then 30 else 15); if hud then hud.showToast(L("cp.policeSaw")) end end
  if how == "flyer" then if not inv.remove("aaron", "flyers", 1) then return "" end end
  local r = react(w, how, ev)
  pers.addSuspicion(if how == "evidence" then pers.evidenceSus(ev) else (SUS[how] or 2))
  return r
end
function warn(i, how, ev) return warnW(walkers[i], how, ev) end
function warnCrowd(i, how, ev) local l = crowdList(); return warnW(l[i], how, ev) end
function crowdCount() return #crowdList() end
function isChasing(i) return police[i] ~= nil and police[i].chasing == true end
function policeCount() return #police end
function policeObject(i) local p = police[i]; return p and p.o end
-- an officer attacked leaves the patrol and joins the fight as a combat enemy
function removePolice(i) local p = police[i]; if p then if go.IsAlive(p.o) then p.o:Destroy() end; table.remove(police, i) end end
function forceArrest() arrest() end
function policeDistance() local b = 999; for _, p in ipairs(police) do b = math.min(b, (p.o.transform.position - player.transform.position).magnitude) end; return b end
function movePolice(x, z) for i, p in ipairs(police) do p.o.transform.position = Vector3(x + i, p.o.transform.position.y, z) end end
function shout()
  if shoutCd > 0 or not player then return 0 end
  shoutCd = 10
  local n = 0
  local all = crowdList()
  for _, w in ipairs(walkers) do table.insert(all, w) end
  for _, w in ipairs(all) do
    if w.react == "" and (w.o.transform.position - player.transform.position).magnitude < 16 then react(w, "shout"); n += 1 end
  end
  pers.addSuspicion(SUS.shout)
  if policeSees() then pers.addSuspicion(30); if hud then hud.showToast(L("cp.policeSaw")) end end
  local st = go.Find("GameSession_Live"):GetComponent("StealthManager")
  if st then st.emitNoise(player.transform.position, 25, true) end
  if hud then hud.showSubtitle(string.format(L("cp.shouted"), n), 3) end
  return n
end
-- every street NPC this script moves (walkers and police), for the wall audit
function npcObjects()
  local out = {}
  for _, w in ipairs(walkers) do if go.IsAlive(w.o) then table.insert(out, w.o) end end
  for _, p in ipairs(police) do if go.IsAlive(p.o) then table.insert(out, p.o) end end
  return out
end
function walkerCount() return #walkers end
function walkerObj(i) return if walkers[i] then walkers[i].o else nil end
function walkerReact(i) return if walkers[i] then walkers[i].react else "" end
function nearestIndex() if not player then return 0 end; local b, bd = 0, 999; for i, w in ipairs(walkers) do local d = (w.o.transform.position - player.transform.position).magnitude; if d < bd then b, bd = i, d end end; return b end

local hiddenMode, simAcc = false, 0
-- while Aaron is inside a building the walkers and police are switched off and moved 4 times a second
function setHidden(v)
  if v == hiddenMode then return end
  hiddenMode = v
  for _, w in ipairs(walkers) do if go.IsAlive(w.o) then w.o:SetActive(not v) end end
  for _, p in ipairs(police) do if go.IsAlive(p.o) then p.o:SetActive(not v) end end
end
function isHidden() return hiddenMode end
local camC, pfC, labelT = nil, nil, 0
local gossipT = 3
local sceneChk, inCity = 0, false
function update()
  if not pers then return end
  sceneChk -= Time.unscaledDeltaTime
  if sceneChk <= 0 then sceneChk = 0.5; inCity = SceneManager.GetActiveScene().name == "Scene" end   -- no string read every frame
  if not inCity then return end
  if not go.IsAlive(player) then player = go.Find("Player"); if not player then return end end
  -- Aaron inside an off-city interior (z > 600): the street is frozen (no recycling against a graph that is 900 m away)
  if player.transform.position.z > 600 then return end
  if tm.getStrikeMinutesLeft() <= 0 then return end
  if not hiddenMode then spawnWalkers() end
  local dt = Time.deltaTime
  if hiddenMode then simAcc += dt; if simAcc < 0.25 then return end; dt = simAcc; simAcc = 0 end
  shoutCd = math.max(0, shoutCd - dt)
  if not go.IsAlive(camC) then camC = go.Find("Camera") end
  local cam = camC
  labelT -= dt
  local turnLabels = labelT <= 0
  if turnLabels then labelT = 0.1 end
  local crowdAll = others()
  local T = CT()
  if not combatC then local ss = go.Find("GameSession_Live"); combatC = ss and ss:GetComponent("Combat") end
  local shotP = if combatC and T and combatC.lastShotAgo ~= nil and combatC.lastShotAgo() < 0.6 then combatC.lastShotPosition() else nil
  local panicMul = if T and ten and ten.getPanic() > 60 then T.panicWalkMul else 1
  footT -= dt
  if footT <= 0 then footT = 1.0; footGuard(walkers, false); footGuard(police, true) end
  for _, w in ipairs(walkers) do
    if w ~= talking then
      local p = w.o.transform.position
      -- gunfire: everyone near runs the other way
      if shotP and T and not w.fleeUntil and (p - shotP).magnitude < T.gunfireFleeRadius then
        w.fleeUntil = Time.time + T.fleeSeconds; w.waitUntil = nil
        local fd = Vector3(p.x - shotP.x, 0, p.z - shotP.z)
        w.fleeDir = if fd.magnitude > 0.1 then fd.normalized else Vector3(1, 0, 0)
        barkW(w.o, "civilians", "flee", false)
      end
      if w.fleeUntil and w.fleeUntil <= Time.time then w.fleeUntil = nil; newGoal(w) end
      if (p - player.transform.position).magnitude > self.radius * 1.6 then
        -- far behind: come back on a sidewalk out of the way
        if canHide(p) then logHide("recycle-far", w.o, p); w.o.transform.position = spotNear(self.radius * 0.7, self.radius) end
        newGoal(w)
      else
        local sp = if w.react == "convinced" then 2.6 else 1.3
        -- walkers far from Aaron step 10 times a second
        -- AI level of detail: > 40 m or off camera = once a second; > 22 m = 10 times a second
        local wdt = dt
        local dA = (p - player.transform.position).magnitude
        local step = if dA > 40 or offscreenC(cam, p) then 1.0 elseif dA > 22 then 0.1 else 0
        if step > 0 then
          w.acc = (w.acc or 0) + dt
          if w.acc < step then wdt = 0 else wdt = math.min(w.acc, 1.0); w.acc = 0 end
        end
        if w.toDoor then doorStep(w, dt)
        elseif w.fleeUntil then stepTowards(w, p + w.fleeDir * 3, if T then T.fleeSpeed else 3.6, dt, crowdAll)
        elseif (w.waitUntil or 0) > Time.time then -- queueing at a shop door
        elseif wdt > 0 and followRoute(w, sp * panicMul, wdt, crowdAll) then
          if w.atShop and T then w.atShop = false; w.waitUntil = Time.time + T.shopWaitMin + math.random() * (T.shopWaitMax - T.shopWaitMin)
          elseif w.atHome then w.atHome = false; if w.homeDoor then w.toDoor = w.homeDoor; w.doorUntil = Time.time + 8 else newGoal(w) end   -- walks up to the door, then goes in
          else newGoal(w) end
        end
      end
    end
    if turnLabels and w.wt and cam then w.wt.transform.rotation = cam.transform.rotation end
  end
  -- police patrol; with high suspicion an officer who spots Aaron comes for him
  for _, p in ipairs(police) do
    local pp = p.o.transform.position
    local toA = player.transform.position - pp
    -- wanted by the police: arrest on sight
    if pfC == nil then pfC = go.Find("GameSession_Live"):GetComponent("PoliceForce") or false end
    local pfW = pfC
    local wanted = pfW and pfW.getWanted() >= 1
    local chase = (pers.getSuspicion() >= 70 and toA.magnitude < 12) or (wanted and toA.magnitude < 15)
    if wanted and toA.magnitude < 15 then pfW.noteSeen() end
    p.chasing = chase
    if chase and not p.wasChasing then barkW(p.o, "police", "alert", true) end
    p.wasChasing = chase
    if not chase and shotP and T and not p.invest and (pp - shotP).magnitude < T.policeGunfireRadius then p.invest = shotP; p.investUntil = Time.time + T.policeInvestigateSeconds; barkW(p.o, "police", "gunfire", true) end
    if chase then chaseStep(p, player.transform.position, 3.4, dt, crowdAll)
    elseif p.invest then
      chaseStep(p, p.invest, 2.6, dt, crowdAll)
      if (pp - p.invest).magnitude < 3 or Time.time > (p.investUntil or 0) then p.invest = nil; barkW(p.o, "police", "giveup", false) end
    elseif toA.magnitude > 45 and canHide(pp) then logHide("police-recycle", p.o, pp); p.o.transform.position = spotNear(14, self.radius); newGoal(p)
    elseif followRoute(p, 1.4, dt, crowdAll) then newGoal(p) end
    if chase and toA.magnitude < 1.3 then barkW(p.o, "police", "arrest", true) end
    if chase and toA.magnitude < 1.3 then if wanted and pfW.getWanted() >= 2 then pfW.arrestNow() else if pfW then go.Find("GameSession_Live"):GetComponent("SessionState").set("police.wanted", 0) end; arrest() end; return end
    if turnLabels and p.wt and cam then p.wt.transform.rotation = cam.transform.rotation end
  end
  -- chatter: two walkers side by side gossip; police talk on the radio now and then
  gossipT -= dt
if gossipT <= 0 then
    gossipT = (if T then T.gossipEvery else 5) + math.random() * 3
    local pp0 = player.transform.position
    for _, w in ipairs(walkers) do
      local wp = w.o.transform.position
      if (wp - pp0).magnitude < 20 then
        local pair = false
        local mate = nil
        for _, w2 in ipairs(walkers) do if w2 ~= w and (w2.o.transform.position - wp).magnitude < 3 then pair = true; mate = w2; break end end
        local queueing = (w.waitUntil or 0) > Time.time
        if true then
          local tense = tm.getStrikeMinutesLeft() < 4320 or (ten ~= nil and ten.getPanic() > 50)
          if queueing then barkW(w.o, "civilians", "shop", false)
          elseif pair and mate then
            -- a real exchange: one says a line, the other answers
            local bl0, bk0 = barkLinesRef(), barksRef()
            if bl0 and bk0 then
              local pairText = bl0.pickConvo(bk0.lang())
              local a, b = string.match(pairText, "^(.-)|(.*)$")
              if a and bk0.sayText(w.o, a, nil, false) then table.insert(replies, { o = mate.o, text = b, t = Time.time + 2.2 }) end
            end
          elseif phoneRef() and phoneRef().hasPhone(w.o) and math.random() < phoneRef().callChance() then
            -- alone with a phone: takes a call (conversation lines, phone at the ear; NpcPhone)
            phoneRef().startCall(w.o)
          elseif tense and math.random() < 0.3 then barkW(w.o, "civilians", "panic", false)
          elseif math.random() < 0.5 then barkW(w.o, "civilians", soloTopic(), false)
          end
          break
        end
      end
    end
    if #police > 0 and math.random() < 0.3 then local pz = police[math.random(1, #police)]; if not pz.chasing then barkW(pz.o, "police", "patrol", false) end end
  end
  for i = #replies, 1, -1 do local rp = replies[i]; if Time.time >= rp.t then table.remove(replies, i); local bk0 = barksRef(); if bk0 and go.IsAlive(rp.o) then bk0.sayText(rp.o, rp.text, nil, true) end end end
  if pers.getSuspicion() >= 100 then arrest(); return end
  if talking and lp and lp.isOpen() and lp.getOwner() == "crowd" then
    local e = lp.consumeEvent()
    if e == "btn:4" then lp.close(); talking = nil
    elseif string.sub(e, 1, 4) == "row:" then lp.setSelected(tonumber(string.sub(e, 5)) or 1)
    elseif e == "btn:1" then
      local ev = evs[lp.getSelected()] or "plea"
      local r = warnW(talking, if ev == "plea" then "plea" elseif ev == "flyer" then "flyer" else "evidence", ev)
      lp.close(); talking = nil
      if hud and r ~= "" then hud.showSubtitle(L("cp.say." .. r), 3) end
    end
    return
  elseif talking then talking = nil end
  if lp and lp.isOpen() then return end
  local best, bd = nil, 1.8
  -- a door, shop or person with its own E action takes priority
  local im = go.Find("Game Managers")
  local imc = im and im:GetComponent("InteractionManager")
  if imc and (imc.getCurrentLocationId() or "") ~= "" then bd = 0 end
  local cands = crowdList()
  for _, w in ipairs(walkers) do table.insert(cands, w) end
  for _, w in ipairs(cands) do if w.react == "" then local d = (w.o.transform.position - player.transform.position).magnitude; if d < bd then best, bd = w, d end end end
  if best ~= nearW then nearW = best; if hud then if best then hud.showPrompt(L("cp.prompt")) else hud.hidePrompt() end end end
  if nearW and Input.GetKeyDown("e") then talking = nearW; nearW = nil; if hud then hud.hidePrompt() end; lp.open("crowd", L("cp.title")); refresh() end
  if Input.GetKeyDown("g") then shout() end
end
