-- MapSystem: South Tacoma (and the station) drawn as a light vector map. The HUD minimap
-- shows it around Aaron, turned with the camera; the phone's Map app (M) shows it full screen,
-- zoomable and pannable, with category filters, custom markers and a GPS route to a waypoint.
-- Places appear once Aaron has walked near them or read a clue. After the strike the network
-- dies: with the offline map everything stays, without it only areas Aaron has seen remain.
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Map & minimap
-- Inputs (inspector properties): minimapScale (float), discoverRadius (float)
-- API (functions other scripts call): open, close, isOpen, getWaypointActive, clearWaypoint, dotCount;
--   test hooks: fogOn, tileTotal, fogTiles, shownPois, routeSegments, testWaypoint, routeText
-- Events / hooks: none
-- Talks to: ClueManager, CrowdPersuasion, Hud, Interactable, Localization, Looter, PhoneManager, SewerSim,
--   StealthGuard, StealthManager, TimeManager
-- Config keys read: none
-- Session keys (SessionState): map.paper (read), map.explored (explored city tiles "i,j;i,j;...", kept by saves),
--   map.wp (waypoint "<scene>|x,z", kept by saves)
-- ──────────────────────────────────────────────────
properties = {
  minimapScale = { type = float, default = 2.3 },
  discoverRadius = { type = float, default = 35.0 },
}

local DATA = {
  Scene = { rects = { {92,-19.25,68,333,1},{-141.5,-154.75,51,70,2},{-124,-100.25,14,8.5,2},{-124,-111.75,14,14,2},{-158,-105.75,18,22,2},{-28,21.25,44,20,3},{-27,21.25,37,15,3},{29,21.25,46,20,3},{29,21.25,41,15,3},{-25,-22.25,38,22,3},{-25,-22.25,33,17,3},{29,-22.25,46,22,3},{29,-22.25,41,17,3},{-2,-49.25,108,8,3},{55,-10,6,86.5,3},{-77,-22.25,42,22,3},{-77,-22.25,37,17,3},{-78,-49.25,44,8,3},{-139.5,-67.75,51,2.5,3},{-22,-67.75,160,2.5,3},{-53.5,-92.75,223,2.5,3},{-32.28,-61.25,139.43,11,3},{-11.71,-99.75,81.43,11.5,3},{-11.71,-147.75,81.43,4,3},{-96,-106.75,32,25.5,3},{-11.71,-164.25,81.43,29,4},{-72,-128.75,20,38,4},{-2,0,108,22.5,5},{-2,-39.25,108,12,5},{0,22.25,12,22,5},{0,-22.25,12,22,5},{-50,-22.25,12,22,5},{-74,22,55,65.5,5},{-78,-39.25,44,12,5},{-53.5,-80.5,223,22.5,5},{-108,-57.25,12,24,5},{-107,-39.25,14,12,5},{35,-122.75,12,57,5},{-140.5,-106.75,12,25.5,5},{-140.5,-145.13,12,50.75,5},{-141.5,-138.63,51,11.75,5},{-141.5,-170.63,51,11.75,5},{-37,18.75,12.5,14.5,6},{-20,17.75,11.5,12.5,6},{18,27.75,23,28,6},{-33,-24.75,16.5,16.5,6},{-16,-26.75,12,12.5,6},{16,-25.75,12.5,14.5,6},{37.43,-27.75,11.5,12.5,6},{-63,-26.75,9.5,12.5,6},{-76,-25.75,12.5,14.5,6},{-88,-25.75,14.5,14.5,6},{36.21,18.75,16.5,16.5,6},{-12,-127.25,70.5,44.5,6},{-70,-128.75,24,38.5,6},{-16.5,-74.32,14,28,6},{-94,-106.75,28,25.5,6},{47,-62.25,16,13.5,6},{-95,-63.25,12.5,11.5,6},{-81,-63.25,13.5,11.5,6},{-67,-63.25,13.5,11.5,6},{-54,-62.75,10.5,10.5,6},{-39,-62.25,10.5,9.5,6},{-28.5,-62.75,9.5,10.5,6},{5,-62.75,10.5,10.5,6},{16.5,-62.25,9.5,9.5,6},{-159.5,-131.75,11.5,15,6},{-151,-131.75,11.5,15,6},{-124.5,-131.75,11.5,15,6},{-159.5,-163.25,11.5,15,6},{-151,-163.25,11.5,15,6},{-124.5,-163.25,11.5,15,6},{-129,-99.25,15,11.5,6},{-129,-110.25,15,11.5,6} }, nodes = { {-50,0},{48,0},{-50,-39.25},{48,-39.25},{0,15.25},{0,29.25},{0,-29.25},{0,-15.25},{-50,-29.25},{-50,-15.25},{-76,29.25},{-96,-39.25},{-60,-39.25},{-161,-80.5},{54,-80.5},{-108,-65.25},{-108,-49.25},{-108,-39.25},{35,-147.25},{35,-98.25},{-140.5,-116.25},{-140.5,-97.75},{-140.5,-164.25},{-140.5,-123.25},{-164,-138.5},{-119,-138.5},{-164,-170.5},{-119,-170.5},{0,0},{0,-39.25},{-108,-80.5},{-140.5,-138.5},{-11,-80.5},{-11,-58.25},{-11,-105.75},{-11,-148.75},{-109.21,-143.75},{-140.5,-149.75},{-101,-143.75},{-101,-91.75} }, edges = { {1,29},{2,29},{3,30},{4,30},{5,29},{5,6},{7,30},{7,8},{8,29},{3,9},{9,10},{1,10},{12,13},{3,13},{14,31},{15,31},{16,31},{16,17},{17,18},{19,20},{21,22},{23,32},{24,32},{25,32},{26,32},{23,27},{23,28},{33,34},{33,35},{35,36},{37,38},{37,39},{39,40},{19,36} }, bounds = { -171, -193.75, 61, 38.25 } },
  Map1_Station = { rects = { {0,0,400,400,4},{0,-2,68,56,4},{0,-60,8,60,4},{150,0,200,400,1},{24,9,7.5,3.5,6},{24,3,7.5,3.5,6},{24,-3,7.5,3.5,6},{0,-1.5,60,20,6},{-24,11,5,19,6},{10,-23,2,5.5,6},{0,4,24,16,3},{7,-4,10,0.5,6},{-12,4,0.5,16,6},{0,12,24,0.5,6},{12,4,0.5,16,6},{-7,4,10,0.5,6},{7.5,4,8.5,0.5,6},{0,8,0.5,8,6},{-6,11.5,9,1,6},{-0.5,6.5,1,2.5,6},{11,5.5,1,2,6},{11,0,1,2.5,3} }, nodes = {}, edges = {}, bounds = { -40, -40, 40, 40 } },
}
-- 1 water, 2 parks/grass, 3 sidewalks & plazas, 4 base ground, 5 roads, 6 buildings
local KIND = {
  Color(0.16, 0.36, 0.58, 1), Color(0.30, 0.40, 0.29, 1), Color(0.60, 0.57, 0.50, 1),
  Color(0.19, 0.20, 0.19, 1), Color(0.15, 0.15, 0.17, 1), Color(0.36, 0.33, 0.38, 1),
}
local BUILDING_EDGE = Color(0.14, 0.13, 0.16, 1)
local BUILDING_ENTER = Color(0.48, 0.44, 0.52, 1)
local ROAD_LINE = Color(0.64, 0.58, 0.40, 0.9)
local WRECK = Color(0.05, 0.05, 0.05, 1)
local CATS = {
  food = { "fork-knife", Color(0.95, 0.6, 0.2, 1) }, medical = { "first-aid", Color(0.9, 0.3, 0.3, 1) },
  fuel = { "gas-pump", Color(0.95, 0.85, 0.3, 1) }, weapons = { "crosshair", Color(0.7, 0.75, 0.45, 1) },
  money = { "coins", Color(0.4, 0.85, 0.5, 1) }, shelter = { "fallout-shelter", Color(0.95, 0.75, 0.25, 1) },
  police = { "police-car", Color(0.4, 0.6, 0.95, 1) }, friends = { "users", Color(0.85, 0.5, 0.85, 1) },
  supplies = { "wrench", Color(0.7, 0.7, 0.72, 1) },
}
local CAT_ORDER = { "food", "medical", "fuel", "weapons", "money", "shelter", "police", "friends", "supplies" }
local CAT_OF = {
  cascade_mall = "food", freshway = "food", supermarket = "food", harbor_cafe = "food", quickstop = "food",
  latino_market = "food", asian_market = "food", pharmacy = "medical", hospital = "medical",
  gas_station = "fuel", gun_shop = "weapons", bank = "money", pawn_shop = "money", apartment = "shelter",
  police_station = "police", fire_station = "police", hardware_store = "supplies", garage = "supplies",
  locksmith = "supplies",
}
local EXTRA = {
  Scene = {
    { id = "bunker", cat = "shelter", x = -160, z = 34.25, key = "poi.bunker", clue = "bunker_location" },
    { id = "jesse", cat = "friends", x = -126, z = -105.75, key = "poi.jesse", known = true },
  },
}

local hud, phone, clues, loc, stealth
local mmRoot, rotator, arrowRT, northRT, noMapT
local screen, viewport, vpRT, holder, statusT, dlFill, dlLabel, infoT, hintT, titleT, clearT, closeT
local tplRoot
local content, contentRT
local sceneName = ""
local data = nil
local pois, tiles, segs, markers, guardDots = {}, {}, {}, {}, {}
local adj = {}
local discovered, explored = {}, {}
local playerMark
local catOn = {}
local wp = nil
local wpDirty, wpSaved = false, nil   -- the waypoint is mirrored in the session state (map.wp) so a saved game keeps it
local openFlag = false
local zoom, pan = 3.6, Vector2(0, 0)
local timer, routeTimer, sceneTimer = 3, 1, 1.5   -- first build waits until the scene has settled after load
local lastYaw = 999
local player, camT
local downPos, dragged = nil, false
local seenLoc = -1
local pad = nil

local function L(k) return if loc then loc.t(k) else k end
local function find(root, path) local t = root and root.transform:Find(path); return t and t.gameObject end
local function rtOf(o) return o:GetComponent("RectTransform") end

local function spawn(name, parent)
  local t = find(tplRoot, name)
  if not t then return nil end
  t:SetActive(true)
  local o = go.Instantiate(t)
  t:SetActive(false)
  o.transform:SetParent(parent.transform, false)
  o:SetActive(true)
  return o
end

local function place(o, x, z, w, d)
  local r = rtOf(o)
  r.anchoredPosition = Vector2(x, z)
  if w then r.sizeDelta = Vector2(w, d) end
end

-- the paper map memorized at the gas station (ClueView cv_gas, SessionState map.paper) also lifts the fog
local function paperMap() local s0 = go.Find("GameSession_Live"); local st0 = s0 and s0:GetComponent("SessionState"); return st0 ~= nil and st0.get("map.paper") == true end
local function fogActive()
  return phone ~= nil and not phone.networkUp() and not phone.hasOfflineMap() and not paperMap()
end

local function tileKey(i, j) return sceneName .. ":" .. i .. "," .. j end

local function refreshPoiVisibility()
  local fog = fogActive()
  for _, p in ipairs(pois) do
    local vis = p.discovered and catOn[p.cat] ~= false
    if vis and fog and data then
      local i = math.floor((p.x - data.bounds[1]) / 20)
      local j = math.floor((p.z - data.bounds[2]) / 20)
      vis = explored[tileKey(i, j)] == true
    end
    p.obj:SetActive(vis)
  end
  for _, t in ipairs(tiles) do t.obj:SetActive(fog and not explored[tileKey(t.i, t.j)]) end
end

local quietDiscover = true   -- the first discovery pass after a scene loads is silent
local restPending = false   -- the map is built over several frames (time budget)
local buildRest
local rectJob, stepRects    -- city blocks are drawn 120 per frame
local tileJob               -- fog tiles are spawned 80 per frame
local poiPending, buildPois  -- place markers come after the blocks
local function stepTiles(budget)
  local tj = tileJob
  local total = tj.ni * tj.nj
  local stop = math.min(total, tj.k + budget)
  for k = tj.k, stop - 1 do
    local i, j = k // tj.nj, k % tj.nj
    local o = spawn("TileTpl", content)
    place(o, tj.b[1] + i * 20 + 10, tj.b[2] + j * 20 + 10)
    table.insert(tiles, { obj = o, i = i, j = j })
  end
  tj.k = stop
  if stop >= total then tileJob = nil; refreshPoiVisibility() end
end
local function build()
  quietDiscover = true
  if content then content:Destroy() end
  content, pois, tiles, segs, markers, guardDots, adj, wp = nil, {}, {}, {}, {}, {}, {}, nil
  tileJob, rectJob = nil, nil
  data = DATA[sceneName]
  if noMapT then noMapT.text = if data then "" else L("map.nodata") end
  if not rotator then return end
  if not data then
    -- no map here, but a blank layer keeps the dots (enemies, allies) around Aaron
    content = spawn("RectTpl", rotator)
    content.name = "MapContent"
    content:GetComponent("Shape").color = Color(0, 0, 0, 0)
    contentRT = rtOf(content)
    return
  end
  content = spawn("RectTpl", rotator)
  content.name = "MapContent"
  content:GetComponent("Shape").color = Color(0, 0, 0, 0)
  contentRT = rtOf(content)
  -- places Aaron can enter (shops, his home...) light up their block
  local doors = {}
  local nI = go.GetGameObjectWithTagCount("Interactable")
  for i = 0, nI - 1 do
    local o = go.GetGameObjectWithTagAt("Interactable", i)
    local c = o and o:GetComponent("Interactable")
    -- shop street doors are teleports into their interiors; counters inside (far from the city) are left out
    if c and (c.kind == "location" or (c.kind == "teleport" and c.actionKey == "act.enter" and c.flagId ~= "breakin")) and o.transform.position.z < 600 then table.insert(doors, o.transform.position) end
  end
  local s0 = go.Find("GameSession_Live")
  local tmS = s0 and s0:GetComponent("TimeManager")
  local struck = tmS ~= nil and tmS.getStrikeMinutesLeft() <= 0
  rectJob = { i = 0, doors = doors, struck = struck }
  stepRects = function(budget)
  local doors, struck = rectJob.doors, rectJob.struck
  local stop = math.min(#data.rects, rectJob.i + budget)
  for ri = rectJob.i + 1, stop do
    local r = data.rects[ri]
    local o = spawn("RectTpl", content)
    local sh = o:GetComponent("Shape")
    local kind = r[5]
    local col = KIND[kind] or KIND[4]
    if kind == 6 then
      sh.borderWidth = 1.2; sh.borderColor = BUILDING_EDGE
      for _, d in ipairs(doors) do
        if math.abs(d.x - r[1]) < r[3] / 2 + 3 and math.abs(d.z - r[2]) < r[4] / 2 + 3 then col = BUILDING_ENTER; break end
      end
    end
    sh.color = col
    place(o, r[1], r[2], r[3], r[4])
    if kind == 5 then
      -- a thin lighter centre line along the road
      local ln = spawn("RectTpl", content)
      local lsh = ln:GetComponent("Shape"); lsh.color = ROAD_LINE; lsh.borderWidth = 0
      if r[3] >= r[4] then place(ln, r[1], r[2], math.max(1, r[3] - 3), 0.35) else place(ln, r[1], r[2], 0.35, math.max(1, r[4] - 3)) end
      -- after the strike: wrecks and blocked spots on the road
      if struck then
        local long = math.max(r[3], r[4])
        local count = math.max(1, math.floor(long / 22))
        for k = 1, count do
          local t = ((k - 0.5) / count - 0.5) * long + ((k * 7.3) % 4 - 2)
          local side = (if k % 2 == 0 then 1 else -1) * math.min(r[3], r[4]) * 0.22
          local w = spawn("RectTpl", content)
          local wsh = w:GetComponent("Shape"); wsh.color = WRECK; wsh.borderWidth = 0
          if r[3] >= r[4] then place(w, r[1] + t, r[2] + side, 2.2, 1.2) else place(w, r[1] + side, r[2] + t, 1.2, 2.2) end
        end
      end
    end
  end
  rectJob.i = stop
  if stop < #data.rects then return end
  rectJob = nil
  if sceneName == "Scene" then
    restPending = true
  end
  end
buildRest = function()
    local b = data.bounds
    tileJob = { k = 0, ni = math.floor((b[3] - b[1]) / 20) + 1, nj = math.floor((b[4] - b[2]) / 20) + 1, b = b }
  end
  poiPending = true
end
buildPois = function()
  for i = 1, 40 do
    local o = spawn("SegTpl", content)
    o:SetActive(false)
    segs[i] = o
  end
  for i = 1, #data.nodes do adj[i] = {} end
  for _, e in ipairs(data.edges) do
    table.insert(adj[e[1]], e[2]); table.insert(adj[e[2]], e[1])
  end
  local n = go.GetGameObjectWithTagCount("Interactable")
  for i = 0, n - 1 do
    local o = go.GetGameObjectWithTagAt("Interactable", i)
    local c = o and o:GetComponent("Interactable")
    if c and (c.kind == "location" or (c.kind == "teleport" and c.actionKey == "act.enter" and c.flagId ~= "breakin")) and o.transform.position.z < 600 then
      local p = o.transform.position
      table.insert(pois, { id = c.locationId, cat = CAT_OF[c.locationId] or "supplies", x = p.x, z = p.z, comp = c })
    end
  end
  for _, e in ipairs(EXTRA[sceneName] or {}) do
    table.insert(pois, { id = e.id, cat = e.cat, x = e.x, z = e.z, key = e.key, clue = e.clue, known = e.known })
  end
  for _, p in ipairs(pois) do
    local o = spawn("PoiTpl", content)
    local cat = CATS[p.cat] or CATS.supplies
    o:GetComponent("Shape").color = cat[2]
    local ic = find(o, "Icon")
    if ic then ic:GetComponent("Icon").icon = cat[1] end
    place(o, p.x, p.z)
    p.obj = o
    p.discovered = p.known or discovered[sceneName .. p.id] == true
    if p.discovered then discovered[sceneName .. p.id] = true end
  end
  for i = 1, 3 do local g = spawn("GuardTpl", content); g:SetActive(false); guardDots[i] = g end
  playerMark = spawn("PlayerMarkTpl", content)
  playerMark:SetActive(false)
  lastYaw = 999
  refreshPoiVisibility()
end

local function nearestNode(x, z)
  local best, bd = nil, math.huge
  for i, nd in ipairs(data.nodes) do
    local d = (nd[1] - x) ^ 2 + (nd[2] - z) ^ 2
    if d < bd then best, bd = i, d end
  end
  return best
end

-- shortest path over the road graph (Dijkstra; the graph is small)
local function path(ax, az, bx, bz)
  local pts = { Vector2(ax, az) }
  if data and #data.nodes > 0 then
    local s, t = nearestNode(ax, az), nearestNode(bx, bz)
    local dist, prev, done = {}, {}, {}
    for i = 1, #data.nodes do dist[i] = math.huge end
    dist[s] = 0
    for _ = 1, #data.nodes do
      local u, ud = nil, math.huge
      for i = 1, #data.nodes do if not done[i] and dist[i] < ud then u, ud = i, dist[i] end end
      if not u or u == t then break end
      done[u] = true
      for _, v in ipairs(adj[u]) do
        local a, b = data.nodes[u], data.nodes[v]
        local nd = ud + math.sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2)
        if nd < dist[v] then dist[v] = nd; prev[v] = u end
      end
    end
    if dist[t] < math.huge then
      local chain, c = {}, t
      while c do table.insert(chain, 1, c); c = prev[c] end
      for _, i in ipairs(chain) do table.insert(pts, Vector2(data.nodes[i][1], data.nodes[i][2])) end
    end
  end
  table.insert(pts, Vector2(bx, bz))
  return pts
end

-- City routes follow the streets everywhere: they run over the sidewalk graph (CityGraph on Game Managers: one
-- connected graph that keeps off the facades and crosses at crosswalks), reduced to its corners. The small road
-- graph above (7 unconnected parts in the city) stays for maps without a CityGraph and as the fallback.
local cityGO, cityG, routeCache = nil, nil, nil
local function simplify(pts, tol)   -- Douglas-Peucker, iterative
  local n = #pts
  if n < 3 then return pts end
  local keep = { [1] = true, [n] = true }
  local stack = { { 1, n } }
  while #stack > 0 do
    local seg = table.remove(stack)
    local a, b = seg[1], seg[2]
    local ax, ay = pts[a].x, pts[a].y
    local dx, dy = pts[b].x - ax, pts[b].y - ay
    local len = math.sqrt(dx * dx + dy * dy)
    local worst, wi = 0, nil
    for i = a + 1, b - 1 do
      local d
      if len < 0.001 then d = math.sqrt((pts[i].x - ax) ^ 2 + (pts[i].y - ay) ^ 2)
      else d = math.abs((pts[i].x - ax) * dy - (pts[i].y - ay) * dx) / len end
      if d > worst then worst, wi = d, i end
    end
    if wi and worst > tol then keep[wi] = true; table.insert(stack, { a, wi }); table.insert(stack, { wi, b }) end
  end
  local out = {}
  for i = 1, n do if keep[i] then table.insert(out, pts[i]) end end
  return out
end
local function routePoints(ax, az, bx, bz)
  if sceneName ~= "Scene" then return path(ax, az, bx, bz) end
  if not go.IsAlive(cityGO) then
    cityGO = go.Find("Game Managers"); cityG = cityGO and cityGO:GetComponent("CityGraph"); routeCache = nil
  end
  if not cityG then return path(ax, az, bx, bz) end
  -- the search runs again only when Aaron has moved 4 m or the waypoint changed
  local rc = routeCache
  if rc and rc.bx == bx and rc.bz == bz and (rc.ax - ax) ^ 2 + (rc.az - az) ^ 2 < 16 then
    rc.pts[1] = Vector2(ax, az)
    return rc.pts
  end
  local s = cityG.route(cityG.nearest(ax, az), cityG.nearest(bx, bz))
  if s == "" then return path(ax, az, bx, bz) end
  local raw = { Vector2(ax, az) }
  for v in string.gmatch(s, "%d+") do local q = cityG.pos(tonumber(v) or 0); table.insert(raw, Vector2(q.x, q.z)) end
  table.insert(raw, Vector2(bx, bz))
  local pts = simplify(raw, 0.8)
  routeCache = { ax = ax, az = az, bx = bx, bz = bz, pts = pts }
  return pts
end

local function drawRoute()
  for _, s in ipairs(segs) do s:SetActive(false) end
  if not wp or not player then return end
  local p = player.transform.position
  local pts = routePoints(p.x, p.z, wp.x, wp.y)
  local k = 1
  for i = 1, #pts - 1 do
    local a, b = pts[i], pts[i + 1]
    local dx, dy = b.x - a.x, b.y - a.y
    local len = math.sqrt(dx * dx + dy * dy)
    if len > 0.5 and segs[k] then
      local r = rtOf(segs[k])
      r.anchoredPosition = Vector2((a.x + b.x) / 2, (a.y + b.y) / 2)
      r.sizeDelta = Vector2(len + 2.6, 2.6)
      r.localEulerAngles = Vector3(0, 0, math.deg(math.atan2(dy, dx)))
      segs[k]:SetActive(true)
      k = k + 1
    end
  end
end

local function setWaypoint(x, z)
  wp = Vector2(x, z)
  wpDirty = true
  routeTimer = 0
end

local function poiName(p)
  if p.comp then return p.comp.getTitle() end
  return L(p.key)
end

local function refreshSide()
  if not screen then return end
  if titleT then titleT.text = L(if sceneName == "Scene" then "map.title.city" else "map.title.station") end
  local st = if phone then phone.getOfflineState() else "none"
  if statusT then
    if phone and phone.networkUp() then statusT.text = L("map.online")
    elseif phone and phone.hasOfflineMap() then statusT.text = L("map.offlineOk")
    elseif paperMap() then statusT.text = L("map.paperOk")
    else statusT.text = L("map.gpsOnly") end
  end
  if dlLabel then
    if st == "done" then dlLabel.text = L("map.downloaded")
    elseif st == "downloading" then dlLabel.text = loc.f("map.downloading", math.floor(phone.getDownloadProgress() * 100))
    elseif phone and not phone.networkUp() then dlLabel.text = L("map.noDownload")
    else dlLabel.text = L("map.download") end
  end
  if dlFill then dlFill.fillAmount = if phone then phone.getDownloadProgress() else 0 end
  if hintT then hintT.text = L("map.hint") end
  if clearT then clearT.text = L("map.clear") end
  if closeT then closeT.text = L("map.close") end
  local legend = screen.transform:Find("Panel/Side/Legend")
  if legend then
    for _, c in ipairs(CAT_ORDER) do
      local row = legend:Find("Cat_" .. c)
      if row then
        local on = catOn[c] ~= false
        local lt = row:Find("Label")
        if lt then lt.gameObject:GetComponent("Text").text = L("cat." .. c) end
        row.gameObject:GetComponent("Shape").color = if on then Color(1, 1, 1, 0.1) else Color(1, 1, 1, 0.02)
        local dot = row:Find("Dot")
        if dot then
          local col = CATS[c][2]
          dot.gameObject:GetComponent("Shape").color = if on then col else Color(col.r, col.g, col.b, 0.25)
        end
      end
    end
  end
end

local function applyView()
  if contentRT and openFlag then
    contentRT.localEulerAngles = Vector3(0, 0, 0)
    contentRT.localScale = Vector3(zoom, zoom, 1)
    contentRT.anchoredPosition = pan
  end
end

function open()
  if not data then if hud then hud.showToast(L("map.nodata")) end; return end
  if phone and phone.getBattery() <= 0 then if hud then hud.showToast(L("phone.dead")) end; return end
  openFlag = true
  screen:SetActive(true)
  content.transform:SetParent(holder.transform, false)
  local p = if player then player.transform.position else Vector3(0, 0, 0)
  zoom = if sceneName == "Scene" then 3.6 else 8
  pan = Vector2(-p.x * zoom, -p.z * zoom)
  playerMark:SetActive(true)
  for _, o in ipairs(pois) do if o.obj then rtOf(o.obj).localEulerAngles = Vector3(0, 0, 0) end end
  for _, m in ipairs(markers) do rtOf(m.obj).localEulerAngles = Vector3(0, 0, 0) end
  if hud then hud.setMinimapVisible(false) end
  if phone then phone.setOpen(true) end
  refreshSide()
  applyView()
end

function close()
  if not openFlag then return end
  openFlag = false
  screen:SetActive(false)
  if content then content.transform:SetParent(rotator.transform, false) end
  if playerMark then playerMark:SetActive(false) end
  lastYaw = 999
  if hud then hud.setMinimapVisible(true) end
  if phone then phone.setOpen(false) end
end

function isOpen() return openFlag end
function getWaypointActive() return wp ~= nil end
function clearWaypoint() wp = nil; wpDirty = true; drawRoute() end

local function click(screenPos)
  local lp = vpRT:ScreenToLocalPoint(screenPos)
  if not lp then return end
  local wx, wz = (lp.x - pan.x) / zoom, (lp.y - pan.y) / zoom
  local pickR = 24 / zoom
  for _, p in ipairs(pois) do
    if p.obj.activeSelf and (p.x - wx) ^ 2 + (p.z - wz) ^ 2 < pickR * pickR then
      setWaypoint(p.x, p.z)
      local status = if p.comp then p.comp.getStatusText() else ""
      if infoT then infoT.text = poiName(p) .. "\n" .. status end
      return
    end
  end
  for i, m in ipairs(markers) do
    if (m.x - wx) ^ 2 + (m.z - wz) ^ 2 < pickR * pickR then
      m.obj:Destroy()
      table.remove(markers, i)
      if wp and math.abs(wp.x - m.x) < 0.1 and math.abs(wp.y - m.z) < 0.1 then wp = nil end
      if infoT then infoT.text = L("map.markerRemoved") end
      drawRoute()
      return
    end
  end
  if #markers >= 6 then markers[1].obj:Destroy(); table.remove(markers, 1) end
  local o = spawn("MarkerTpl", content)
  place(o, wx, wz)
  table.insert(markers, { x = wx, z = wz, obj = o })
  setWaypoint(wx, wz)
  if infoT then infoT.text = L("map.markerSet") end
end

local function onDown(ui, fn)
  local s = ui and ui:GetComponent("Shape")
  if s then s:OnPointerDown(fn) end
end

function start()
  local s = go.Find("GameSession_Live")
  if s then
    local h = s.transform:Find("Session UI/HUD")
    hud = h and h.gameObject:GetComponent("Hud")
    phone = s:GetComponent("PhoneManager")
    clues = s:GetComponent("ClueManager")
    loc = s:GetComponent("Localization")
    stealth = s:GetComponent("StealthManager")
  end
  local hudGo = go.transform.parent.gameObject
  screen = find(hudGo, "MapScreen")
  mmRoot = find(hudGo, "Minimap")
  rotator = find(mmRoot, "Viewport/RoundMask/Rotator")
  local ar = find(mmRoot, "PlayerArrow"); arrowRT = ar and rtOf(ar)
  local nr = find(mmRoot, "North"); northRT = nr and rtOf(nr)
  local nm = find(mmRoot, "NoMap"); noMapT = nm and nm:GetComponent("Text")
  viewport = find(screen, "Panel/Viewport"); vpRT = rtOf(viewport)
  holder = find(screen, "Panel/Viewport/Holder")
  tplRoot = find(go, "Templates")
  for _, c in ipairs({ "RectTpl", "PoiTpl", "SegTpl", "TileTpl", "MarkerTpl", "GuardTpl", "PlayerMarkTpl" }) do
    local t = find(tplRoot, c)
    if t then t:SetActive(false) end
  end
  local function txt(p) local o = find(screen, p); return o and o:GetComponent("Text") end
  statusT, infoT, hintT, titleT = txt("Panel/Side/Status"), txt("Panel/Side/Info"), txt("Panel/Viewport/Hint"), txt("Panel/Side/Title")
  dlLabel, clearT, closeT = txt("Panel/Side/Download/Label"), txt("Panel/Side/ClearRoute/Label"), txt("Panel/Side/Close/Label")
  local pf = find(screen, "Panel/Side/Download/Progress"); dlFill = pf and pf:GetComponent("Shape")
  onDown(find(screen, "Panel/Side/Download"), function() if phone then phone.startDownload() end; refreshSide() end)
  onDown(find(screen, "Panel/Side/ClearRoute"), function() wp = nil; wpDirty = true; drawRoute(); if infoT then infoT.text = "" end end)
  onDown(find(screen, "Panel/Side/Close"), function() close() end)
  for _, c in ipairs(CAT_ORDER) do
    local cat = c
    onDown(find(screen, "Panel/Side/Legend/Cat_" .. c), function()
      catOn[cat] = catOn[cat] == false
      refreshSide(); refreshPoiVisibility()
    end)
  end
  local vs = viewport and viewport:GetComponent("Shape")
  if vs then
    vs:OnPointerDown(function(e) downPos = e.position; dragged = false end)
    vs:OnPointerDrag(function(e)
      local cs = vpRT.lossyScale.x
      if cs <= 0 then cs = 1 end
      pan = pan + e.delta * (1 / cs)
      if downPos and (e.position - downPos).magnitude > 8 then dragged = true end
      applyView()
    end)
    vs:OnPointerUp(function(e) if not dragged then click(e.position) end end)
  end
  screen:SetActive(false)
  pad = Gamepad.get(1)
end

local camGo = nil
local function minimapView()
  if not contentRT or not player then return end
  local p = player.transform.position
  local yaw = if camT then camT.eulerAngles.y else 45
  local s = self.minimapScale
  local rotRT = rotator and go.IsAlive(rotator) and rtOf(rotator)
  if rotRT then rotRT.localEulerAngles = Vector3(0, 0, yaw) end
  contentRT.localEulerAngles = Vector3(0, 0, 0)
  contentRT.localScale = Vector3(s, s, 1)
  contentRT.anchoredPosition = Vector2(-p.x * s, -p.z * s)
  if arrowRT then arrowRT.localEulerAngles = Vector3(0, 0, yaw - player.transform.eulerAngles.y - 45) end
  if math.abs(yaw - lastYaw) > 0.5 then
    lastYaw = yaw
    if northRT then northRT.anchoredPosition = Vector2(-math.sin(math.rad(yaw)) * 134, math.cos(math.rad(yaw)) * 134) end
    -- markers of a scene that was left may already be gone
    for _, o in ipairs(pois) do if o.obj and go.IsAlive(o.obj) then local rt = rtOf(o.obj); if rt then rt.localEulerAngles = Vector3(0, 0, -yaw) end end end
    for _, m in ipairs(markers) do if m.obj and go.IsAlive(m.obj) then local rt = rtOf(m.obj); if rt then rt.localEulerAngles = Vector3(0, 0, -yaw) end end end
  end
end

-- explored city tiles live in the session state too, so a saved game keeps them: written when a new tile is seen,
-- read back when the stored text is not the one written here (a loaded save), cleared when the state was reset
local stateC, exploredSaved, exploredDirty = nil, nil, false
local function syncExplored()
  if stateC == nil then local s0 = go.Find("GameSession_Live"); stateC = (s0 and s0:GetComponent("SessionState")) or false end
  if not stateC then return end
  local sv = stateC.get("map.explored")
  if sv == nil and exploredSaved ~= nil and not exploredDirty then
    explored = {}; exploredSaved = nil
  elseif type(sv) == "string" and sv ~= exploredSaved then
    exploredSaved = sv
    for k in string.gmatch(sv, "[^;]+") do explored["Scene:" .. k] = true end
  end
  if exploredDirty then
    exploredDirty = false
    local parts = {}
    for k in pairs(explored) do local ij = string.match(k, "^Scene:(.+)$"); if ij then table.insert(parts, ij) end end
    exploredSaved = table.concat(parts, ";")
    stateC.set("map.explored", exploredSaved)
  end
  -- the waypoint: written when it changes, read back from a loaded save (only for the map it was set on)
  if wpDirty then
    wpDirty = false
    wpSaved = if wp then sceneName .. "|" .. wp.x .. "," .. wp.y else nil
    stateC.set("map.wp", wpSaved)
  else
    local sw = stateC.get("map.wp")
    if type(sw) == "string" and sw ~= wpSaved then
      wpSaved = sw
      local sc, x, z = string.match(sw, "^(.-)|(-?[%d%.]+),(-?[%d%.]+)$")
      if sc == sceneName and x then wp = Vector2(tonumber(x) or 0, tonumber(z) or 0); routeTimer = 0 end
    end
  end
end

local function slowTick()
  if not player then return end
  local p = player.transform.position
  if data and sceneName == "Scene" then
    local i = math.floor((p.x - data.bounds[1]) / 20)
    local j = math.floor((p.z - data.bounds[2]) / 20)
    for di = -1, 1 do for dj = -1, 1 do
      local k = tileKey(i + di, j + dj)
      if not explored[k] then explored[k] = true; exploredDirty = true end
    end end
  end
  syncExplored()
  if hud and phone then hud.setMinimapPower(phone.getBattery() > 0) end   -- no charge, no GPS minimap
  local r2 = self.discoverRadius * self.discoverRadius
  local quiet = quietDiscover
  for _, poi in ipairs(pois) do
    if not poi.discovered then
      local near = (poi.x - p.x) ^ 2 + (poi.z - p.z) ^ 2 < r2
      local byClue = poi.clue ~= nil and clues ~= nil and clues.has(poi.clue)
      if near or byClue then
        poi.discovered = true
        discovered[sceneName .. poi.id] = true
        -- places already in view on arrival are simply known, no message
        if hud and loc and not quietDiscover then hud.showToast(loc.f("map.newPlace", poiName(poi))) end
      end
    end
  end
  quietDiscover = false
  refreshPoiVisibility()
  local gi = 1
  local n = go.GetGameObjectWithTagCount("Guard")
  for k = 0, n - 1 do
    local g = go.GetGameObjectWithTagAt("Guard", k)
    local sg = g and g:GetComponent("StealthGuard")
    if g and sg and guardDots[gi] then
      local q = g.transform.position
      local near = (q.x - p.x) ^ 2 + (q.z - p.z) ^ 2 < 1600
      local show = sg.isOnDuty() and near and (sg.getState() ~= "unaware" or (stealth ~= nil and stealth.isCrouching()))
      guardDots[gi]:SetActive(show)
      if show then place(guardDots[gi], q.x, q.z) end
      gi = gi + 1
    end
  end
  for k = gi, #guardDots do guardDots[k]:SetActive(false) end
  if openFlag then refreshSide() end
end

-- dots: hostile NPCs (red), neutral fighters (small grey), allies (blue) and the group (green).
-- Only after Aaron has seen them (line of sight within 40 m) or heard them (within 15 m); they fade
-- a few seconds after contact is lost, and pulse while that enemy has spotted him. No wall-hack.
local enemyDots, contact = {}, {}
local wasStruck = false
local crowdP, sewerSim = nil, nil
local function enemyTick()
  if not content or not go.IsAlive(content) or not player then return end
  local now = Time.time
  local p = player.transform.position
  local eye = p + Vector3(0, 1.6, 0)
  local list = {}
  local n = go.GetGameObjectWithTagCount("Enemy")
  for k = 0, n - 1 do
    local o = go.GetGameObjectWithTagAt("Enemy", k)
    local lo = o and o:GetComponent("Looter")
    if lo and not lo.isDead() then
      local q = o.transform.position
      local d = (q - p).magnitude
      local spotted = lo.getTargetName() == player.name
      local kind = if lo.followPlayer then "ally" elseif lo.hostile or lo.targetsPlayer or spotted then "hostile" else "neutral"
      if d < 40 then
        local seen = d < 15
        if not seen then
          local to = q + Vector3(0, 1.2, 0) - eye
          local h = Physics.Raycast(eye, to.normalized, to.magnitude - 0.4)
          seen = h == nil or h.collider == nil or h.collider.gameObject == o
        end
        if seen or kind == "ally" then contact[o] = now end
      end
      local last = contact[o]
      if last and now - last < 4 then table.insert(list, { q = q, kind = kind, a = math.clamp(1 - (now - last - 0.5) / 3.5, 0, 1), spotted = spotted and kind == "hostile" }) end
    end
  end
  if sceneName == "Scene" then
    if not crowdP then local gm = go.Find("Game Managers"); crowdP = gm and gm:GetComponent("CrowdPersuasion") end
    if crowdP then
      for i = 1, crowdP.policeCount() do
        if crowdP.isChasing(i) then local o = crowdP.policeObject(i); if o then table.insert(list, { q = o.transform.position, kind = "hostile", a = 1, spotted = true }) end end
      end
    end
  elseif sceneName == "Sewers" then
    if sewerSim == nil then local d0 = go.Find("Sewer Director"); sewerSim = (d0 and d0:GetComponent("SewerSim")) or false end
    if sewerSim then for i = 1, sewerSim.followerCount() do table.insert(list, { q = sewerSim.followerPos(i), kind = "group", a = 1, spotted = false }) end end
  end
  for i, e in ipairs(list) do
    local dot = enemyDots[i]
    if not dot or not go.IsAlive(dot) then dot = spawn("GuardTpl", content); enemyDots[i] = dot end
    dot:SetActive(true)
    place(dot, e.q.x, e.q.z)
    local sh = dot:GetComponent("Shape")
    local base = if e.kind == "hostile" then Color(1, 0.18, 0.15, 1) elseif e.kind == "ally" then Color(0.35, 0.7, 1, 1) elseif e.kind == "group" then Color(0.4, 0.95, 0.5, 1) else Color(0.7, 0.7, 0.72, 1)
    local pulse = if e.spotted then 0.5 + 0.5 * math.sin(now * 9) else 0
    if sh then sh.color = Color(math.min(1, base.r), math.min(1, base.g + pulse * 0.35), math.min(1, base.b + pulse * 0.3), e.a) end
    local sc = (if e.kind == "hostile" then 1 else 0.65) * (1 + pulse * 0.45)
    local rt = rtOf(dot); if rt then rt.localScale = Vector3(sc, sc, 1) end
  end
  for i = #list + 1, #enemyDots do if enemyDots[i] and go.IsAlive(enemyDots[i]) then enemyDots[i]:SetActive(false) end end
end
function dotCount() local c = 0; for _, d in ipairs(enemyDots) do if d and go.IsAlive(d) and d.activeSelf then c += 1 end end; return c end
local enemyT, viewT = 0, 0   -- throttles: enemy scan 6-7 times a second, minimap redraw 20 times a second
function update()
  if rectJob and stepRects then stepRects(120) end
  if tileJob then stepTiles(80) end
  if poiPending and not rectJob then poiPending = false; buildPois() end
  if restPending then restPending = false; buildRest() end
  local dt = Time.unscaledDeltaTime
  sceneTimer = sceneTimer - dt
  if sceneTimer <= 0 then
    sceneTimer = 0.5
    local nm = SceneManager.GetActiveScene().name
    if nm ~= sceneName then
      if openFlag then close() end
      sceneName = nm
      player = nil
      build()
    end
  end
  if not go.IsAlive(player) then player = go.Find("Player") end
  enemyT -= dt
  if enemyT <= 0 then
    enemyT = 0.15
    enemyTick()
    -- the strike changes the streets: rebuild once to draw the wrecks
    local s1 = go.Find("GameSession_Live")
    local tm1 = s1 and s1:GetComponent("TimeManager")
    local struckNow = tm1 ~= nil and tm1.getStrikeMinutesLeft() <= 0
    if struckNow ~= wasStruck then wasStruck = struckNow; if sceneName == "Scene" then build() end end
  end
  -- the camera is per scene: find it again after a scene change
  if not go.IsAlive(camGo) then camGo = go.Find("Camera"); camT = camGo and camGo.transform end
  if loc and loc.getVersion() ~= seenLoc then seenLoc = loc.getVersion(); refreshSide() end
  if not pad then pad = Gamepad.get(1) end
  local paused = Time.timeScale == 0
  if Input.GetKeyDown("m") and not paused and sceneName ~= "MainMenu" then
    if openFlag then close() else open() end
  end
  if openFlag and (Input.GetKeyDown("Escape") or (pad and pad:wasPressed("east"))) then close() end
  if openFlag then
    local w = Input.mouseScrollDelta.y
    if pad then
      if pad:isDown("rightShoulder") then w = w + dt * 4 end
      if pad:isDown("leftShoulder") then w = w - dt * 4 end
      local st = pad.leftStick
      if math.abs(st.x) > 0.2 or math.abs(st.y) > 0.2 then pan = pan - Vector2(st.x, st.y) * (600 * dt) end
    end
    if math.abs(w) > 0.001 then
      local nz = math.clamp(zoom * (1 + w * 0.12), 1.2, 14)
      pan = pan * (nz / zoom)
      zoom = nz
    end
    if player and playerMark then
      local p = player.transform.position
      place(playerMark, p.x, p.z)
      rtOf(playerMark).localEulerAngles = Vector3(0, 0, -player.transform.eulerAngles.y - 45)
    end
    applyView()
  else
    viewT -= dt
    if viewT <= 0 then viewT = 0.1; minimapView() end
  end
  timer = timer - dt
  if timer <= 0 then timer = 0.5; slowTick() end
  routeTimer = routeTimer - dt
  if routeTimer <= 0 then
    routeTimer = 1
    if wp and player then
      local p = player.transform.position
      if (p.x - wp.x) ^ 2 + (p.z - wp.y) ^ 2 < 36 then
        wp = nil; wpDirty = true
        if hud then hud.showToast(L("map.arrived")) end
      end
    end
    drawRoute()
  end
end

-- test hooks for the post-strike map checks (read-only, except testWaypoint which sets a GPS waypoint like a map click)
function fogOn() return fogActive() end
function tileTotal() return #tiles end
function fogTiles() local n = 0; for _, t in ipairs(tiles) do if go.IsAlive(t.obj) and t.obj.activeSelf then n += 1 end end; return n end
function shownPois() local n = 0; for _, p in ipairs(pois) do if go.IsAlive(p.obj) and p.obj.activeSelf then n += 1 end end; return n end
function routeSegments() local n = 0; for _, s in ipairs(segs) do if go.IsAlive(s) and s.activeSelf then n += 1 end end; return n end
function testWaypoint(x, z) setWaypoint(x, z); drawRoute(); return wp ~= nil end
function routeText()
  if not wp or not player then return "" end
  local p = player.transform.position
  local parts = {}
  for _, q in ipairs(routePoints(p.x, p.z, wp.x, wp.y)) do table.insert(parts, string.format("%.1f,%.1f", q.x, q.y)) end
  return table.concat(parts, ";")
end
