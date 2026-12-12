-- GroundAudit: testing aid, does nothing until called. Finds places where Aaron would fall out of the world: a point
-- is a hole when there is free standing room there (no solid within 0.3 m) and no collider at all below it. Used
-- with a grid over the city streets (2 m), the levels under the city and every interior (1 m).
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Config & test mode
-- Inputs (inspector properties): none
-- API (functions other scripts call): probe(x, y, z), scan(x0, x1, z0, z1, yTop, yBottom, yStep, step, needEnclosed),
--   buildingCount(), scanBuilding(i, step, needEnclosed), streamHoles(step), streamHoleCount(step), column(x, y, z),
--   floodStart(x, y, z, step, maxCells), floodSeed(x, y, z), floodSeeds(list), floodBounds(x0, x1, z0, z1), floodStep(n), floodHoles(),
--   floodEdges(from, count), placeAaron(x, y, z), interiorsWake(), interiorsFloodBegin(step), floodDone(),
--   floodHoleCount(), floodCellCount()
-- Events / hooks: none
-- Talks to: CutawayBuilding (reads each box), Physics queries
-- Config keys read: none
-- Session keys (SessionState): none
-- ──────────────────────────────────────────────────
local DOWN = Vector3(0, -1, 0)
local DIRS = { Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1) }

local function ray(o, d, dist)
  local h = Physics.Raycast(o, d, dist)
  if h ~= nil and h.collider ~= nil then return h end
  return nil
end
-- walled in on all four sides within 40 m: inside a room, not out in the void next to one
local function enclosed(p)
  for _, d in ipairs(DIRS) do if not ray(p, d, 40) then return false end end
  return true
end

-- Indoor streaming holes: while Aaron is inside an enterable CutawayBuilding box that streams the outdoor out,
-- CutawayController switches off every other Town child and these roots, so only the building's own colliders
-- (and roots that stay on) can hold him up. A box point with standing room and no such floor is a hole.
local OUT = { Props = true, Harbor = true, ["Olympic Peninsula Sign"] = true, Puddles = true, Crowd = true, Traffic = true,
  ["Ambient Life"] = true, Ground = true, ["Town Limits"] = true, ["Rain FX"] = true, Story = true, Town = true, Player = true,
  ["Station Yard"] = true, ["Perimeter Fence"] = true, ["Port Backdrop"] = true, ["Pine Trees"] = true, ["Station Site"] = true, ["Site Limits"] = true }
local blds = nil
local function buildings()
  if blds == nil then
    blds = {}
    local n = go.GetGameObjectWithTagCount("Cutaway")
    for i = 0, n - 1 do
      local o = go.GetGameObjectWithTagAt("Cutaway", i)
      local cb = o and o:GetComponent("CutawayBuilding")
      if cb and cb.streamsOutdoor() then table.insert(blds, { o = o, cb = cb }) end
    end
  end
  return blds
end
function buildingCount() return #buildings() end
-- name of the top-level object above a transform (transform.root is the scene root itself)
local function topName(tr)
  local t = tr
  for _ = 1, 40 do
    local pr = t.parent
    if pr == nil or pr.name == "Scene Root" then break end
    t = pr
  end
  return t.name
end
local function keptFloor(p, bt)
  local hits = Physics.RaycastAll(p, DOWN, 60)
  for _, h in ipairs(hits) do
    local tr = h.collider and h.collider.transform
    if tr and (tr:IsChildOf(bt) or not OUT[topName(tr)]) then return true end
  end
  return false
end
-- scanBuilding(i, step) -> "name|samples|free|holes|hx0/hx1/hz0/hz1|fx0/fx1/fz0/fz1|box x0/x1/z0/z1" : hole and
-- own-floor extents in the building's local x/z at street level (local y 1.0), plus the box itself
function scanBuilding(i, step, needEnclosed)
  local b = buildings()[i]
  if not b then return "" end
  local q = Physics.queriesHitTriggers
  Physics.queriesHitTriggers = false
  local cb, t = b.cb, b.o.transform
  local x0, x1 = cb.centerX - cb.sizeX * 0.5, cb.centerX + cb.sizeX * 0.5
  local z0, z1 = cb.centerZ - cb.sizeZ * 0.5, cb.centerZ + cb.sizeZ * 0.5
  local ly = math.max(1.0, cb.centerY - cb.sizeY * 0.5 + 1.0)
  local n, free, holes = 0, 0, 0
  local h = { 1e9, -1e9, 1e9, -1e9 }
  local f = { 1e9, -1e9, 1e9, -1e9 }
  local ok, err = pcall(function()
    local lx = x0 + 0.05
    while lx < x1 do
      local lz = z0 + 0.05
      while lz < z1 do
        n += 1
        local p = t:TransformPoint(Vector3(lx, ly, lz))
        local kf = keptFloor(p, t)
        if kf then
          f[1] = math.min(f[1], lx); f[2] = math.max(f[2], lx); f[3] = math.min(f[3], lz); f[4] = math.max(f[4], lz)
        end
        if not Physics.CheckSphere(p, 0.3) then
          free += 1
          if not kf and (needEnclosed ~= true or enclosed(p)) then
            holes += 1
            h[1] = math.min(h[1], lx); h[2] = math.max(h[2], lx); h[3] = math.min(h[3], lz); h[4] = math.max(h[4], lz)
          end
        end
        lz += step
      end
      lx += step
    end
  end)
  Physics.queriesHitTriggers = q
  if not ok then return b.o.name .. "|error|" .. tostring(err) end
  return string.format("%s|%d|%d|%d|%.1f/%.1f/%.1f/%.1f|%.1f/%.1f/%.1f/%.1f|%.1f/%.1f/%.1f/%.1f", b.o.name, n, free, holes,
    h[1], h[2], h[3], h[4], f[1], f[2], f[3], f[4], x0, x1, z0, z1)
end

-- streamHoles(step) -> "total|name:holes,..." over every active streaming building (interiors: walled-in points only)
function streamHoles(step)
  local total, parts = 0, {}
  for i, b in ipairs(buildings()) do
    if b.o.activeInHierarchy then
      local s = scanBuilding(i, step, string.sub(b.o.name, 1, 11) == "Interior - ")
      local h = tonumber(string.match(s, "^[^|]*|%d+|%d+|(%d+)")) or -1
      if h ~= 0 then total += math.max(h, 1); table.insert(parts, b.o.name .. ":" .. h) end
    end
  end
  return total .. "|" .. table.concat(parts, ",")
end
function streamHoleCount(step) return tonumber(string.match(streamHoles(step), "^(%d+)")) or -1 end

-- Flood: walks a grid from a start point the way Aaron could (a step is refused when a solid lies between the two
-- cells at chest or head height) and follows the ground down steps, ramps and ledges. A cell he can step to with
-- no collider at all below it is a hole: an edge into the void. floodStart(x, y, z, step, maxCells), then
-- floodStep(n) until it returns done=1: "done|cells|queued|holes|capped|x0/x1/z0/z1/y0/y1"; floodHoles() lists
-- up to 150 "x/y/z" (y = ground height of the cell he steps from).
local F = nil
local function fkey(x, y, z)
  return math.floor((x - F.ox) / F.step + 0.5) .. "," .. math.floor((z - F.oz) / F.step + 0.5) .. "," .. math.floor(y / 1.2 + 0.5)
end
function floodStart(x, y, z, step, maxCells)
  F = { ox = x, oz = z, step = step, max = maxCells, q = { { x, y, z } }, head = 1, seen = {}, n = 0, holes = {}, nh = 0, edges = {},
    capped = false, b = { x, x, z, z, y, y } }
  F.seen[fkey(x, y, z)] = true
  return 1
end
local function floodBody(count)
  local done = 0
  while F.head <= #F.q and done < count do
    local c = F.q[F.head]
    F.head += 1; done += 1; F.n += 1
    local x, gy, z = c[1], c[2], c[3]
    local b = F.b
    b[1] = math.min(b[1], x); b[2] = math.max(b[2], x); b[3] = math.min(b[3], z); b[4] = math.max(b[4], z)
    b[5] = math.min(b[5], gy); b[6] = math.max(b[6], gy)
    for _, d in ipairs(DIRS) do
      local tx, tz = x + d.x * F.step, z + d.z * F.step
      local chest = Vector3(tx, gy + 1.0, tz)
      local lim = F.lim
      if lim and (tx < lim[1] or tx > lim[2] or tz < lim[3] or tz > lim[4]) then
        -- outside the area under test: not walked
      else
      -- the body must fit at the target and half way (0.25 m sphere at chest height), and nothing may lie between
      if not Physics.Linecast(Vector3(x, gy + 1.0, z), chest)
         and not Physics.Linecast(Vector3(x, gy + 1.55, z), Vector3(tx, gy + 1.55, tz))
         and not Physics.CheckSphere(chest, 0.25)
         and not Physics.CheckSphere(Vector3((x + tx) * 0.5, gy + 1.0, (z + tz) * 0.5), 0.25) then
        local h = ray(chest, DOWN, 300)
        if not h then
          -- a low wall, kerb or rail (top at least 0.38 m above the floor) between the two cells stops Aaron
          local barrier = false
          for i = 1, 9 do
            local t = i / 10
            local hm = ray(Vector3(x + (tx - x) * t, gy + 1.0, z + (tz - z) * t), DOWN, 0.62)
            if hm and hm.point.y > gy + 0.38 then barrier = true; break end
          end
          if not barrier then
            F.nh += 1
            if F.nh <= 150 then table.insert(F.holes, string.format("%.1f/%.1f/%.1f", tx, gy, tz)) end
            if #F.edges < 4000 then table.insert(F.edges, { x, gy, z, d.x, d.z }) end
          end
        else
          local hy = h.point.y
          local k = fkey(tx, hy, tz)
          -- a low wall between the cells (top 0.38 m above both floors) also stops him
          local top = math.max(gy, hy) + 0.38
          local low = false
          if not F.seen[k] then
            for i = 1, 9 do
              local t = i / 10
              local hm = ray(Vector3(x + (tx - x) * t, top + 0.62, z + (tz - z) * t), DOWN, 0.62)
              if hm then low = true; break end
            end
          end
          if not low and not F.seen[k] then
            F.seen[k] = true
            if #F.q < F.max then table.insert(F.q, { tx, hy, tz }) else F.capped = true end
          end
        end
      end
      end
    end
  end
end
-- floodEdges(from, count) -> "ex,gy,ez,dx,dz;..." : for each hole, the last point with floor under it on the way
-- from the cell Aaron stands on toward the void (found in 5 cm steps) and the step direction; "" past the end
function floodEdges(from, count)
  if not F then return "" end
  local q = Physics.queriesHitTriggers
  Physics.queriesHitTriggers = false
  local parts = {}
  for i = from, math.min(#F.edges, from + count - 1) do
    local e = F.edges[i]
    local last = 0
    for k = 1, 40 do
      local t = k * 0.05 * F.step
      if t > F.step then break end
      if ray(Vector3(e[1] + e[4] * t, e[2] + 1.0, e[3] + e[5] * t), DOWN, 300) then last = t else break end
    end
    table.insert(parts, string.format("%.2f,%.2f,%.2f,%d,%d", e[1] + e[4] * last, e[2], e[3] + e[5] * last, e[4], e[5]))
  end
  Physics.queriesHitTriggers = q
  return table.concat(parts, ";")
end
-- floodSeeds("x,y,z;x,y,z;...") -> how many of the points became starts (one call for many points)
function floodSeeds(list)
  local n = 0
  for sx, sy, sz in string.gmatch(list, "([^,;]+),([^,;]+),([^,;]+)") do
    n += floodSeed(tonumber(sx), tonumber(sy), tonumber(sz))
  end
  return n
end
-- Hooks for the kept check "interior doors and walk-off edges" (data-only test steps cannot move Aaron or wake rooms):
-- placeAaron(x, y, z) puts the player there; interiorsWake() switches every "Interior - ..." room on (they sleep
-- until entered); interiorsFloodBegin(step) starts a flood from every object in those rooms; floodDone() walks 1500
-- more cells and returns 1 when finished; floodHoleCount() / floodCellCount() read the result.
function placeAaron(x, y, z)
  local p = go.Find("Player")
  if not p then return 0 end
  local cc = p:GetComponent("CharacterController")
  if cc then cc.enabled = false end
  p.transform.position = Vector3(x, y, z)
  if cc then cc.enabled = true end
  return 1
end
local function interiorRoots()
  local out = {}
  local sr = go.transform.parent
  if sr then
    for i = 0, sr.childCount - 1 do
      local c = sr:GetChild(i)
      if string.sub(c.name, 1, 11) == "Interior - " then table.insert(out, c) end
    end
  end
  return out
end
function interiorsWake()
  local n = 0
  for _, t in ipairs(interiorRoots()) do t.gameObject:SetActive(true); n += 1 end
  return n
end
function interiorsFloodBegin(step)
  F = { ox = 0, oz = 0, step = step, max = 120000, q = {}, head = 1, seen = {}, n = 0, holes = {}, nh = 0, edges = {},
    capped = false, b = { 1e9, -1e9, 1e9, -1e9, 1e9, -1e9 } }
  local seeds = 0
  local function walk(t, depth)
    -- only interaction spots: they sit on the floor Aaron uses (a roof or shelf pivot would start a walk up there)
    if t.gameObject:GetComponent("Interactable") then
      local p = t.position
      seeds += floodSeed(p.x, p.y, p.z) + floodSeed(p.x + 0.9, p.y, p.z) + floodSeed(p.x - 0.9, p.y, p.z)
        + floodSeed(p.x, p.y, p.z + 0.9) + floodSeed(p.x, p.y, p.z - 0.9)
    end
    if depth < 5 then for i = 0, t.childCount - 1 do walk(t:GetChild(i), depth + 1) end end
  end
  for _, t in ipairs(interiorRoots()) do
    for i = 0, t.childCount - 1 do
      local c = t:GetChild(i)
      if c.name ~= "Exit Blockers" then walk(c, 1) end
    end
  end
  return seeds
end
function floodDone() return if string.sub(floodStep(1500), 1, 1) == "1" then 1 else 0 end
function floodHoleCount() return if F then F.nh else -1 end
function floodCellCount() return if F then F.n else -1 end
-- floodBounds(x0, x1, z0, z1): keep the walk inside this rectangle (call after floodStart)
function floodBounds(x0, x1, z0, z1) if F then F.lim = { x0, x1, z0, z1 } end; return 1 end
function floodStep(count)
  if not F then return "1|0|0|0|0|" end
  local q, qb = Physics.queriesHitTriggers, Physics.queriesHitBackfaces
  Physics.queriesHitTriggers = false
  Physics.queriesHitBackfaces = true     -- one-sided wall meshes stop Aaron from both sides
  local ok, err = pcall(floodBody, count)
  Physics.queriesHitTriggers = q
  Physics.queriesHitBackfaces = qb
  if not ok then return "1|error|" .. tostring(err) end
  local b = F.b
  return string.format("%d|%d|%d|%d|%d|%.0f/%.0f/%.0f/%.0f/%.1f/%.1f", if F.head > #F.q then 1 else 0, F.n, #F.q - F.head + 1, F.nh,
    if F.capped then 1 else 0, b[1], b[2], b[3], b[4], b[5], b[6])
end
function floodHoles() return if F then table.concat(F.holes, ";") else "" end
-- floodSeed(x, y, z) -> 1 when a standable spot under the point (ground within 5 m, body room) became another start
function floodSeed(x, y, z)
  if not F then return 0 end
  local q = Physics.queriesHitTriggers
  Physics.queriesHitTriggers = false
  local added = 0
  local h = ray(Vector3(x, y + 1.2, z), DOWN, 5)
  if h then
    local gy = h.point.y
    if not Physics.CheckSphere(Vector3(x, gy + 1.0, z), 0.25) then
      local k = fkey(x, gy, z)
      if not F.seen[k] then F.seen[k] = true; table.insert(F.q, { x, gy, z }); added = 1 end
    end
  end
  Physics.queriesHitTriggers = q
  return added
end

-- column(x, y, z) -> every collider under the point: "name<root>@y" (triggers ignored)
function column(x, y, z)
  local q = Physics.queriesHitTriggers
  Physics.queriesHitTriggers = false
  local hits = Physics.RaycastAll(Vector3(x, y, z), DOWN, 200)
  Physics.queriesHitTriggers = q
  local parts = {}
  for _, h in ipairs(hits) do
    local tr = h.collider and h.collider.transform
    if tr then table.insert(parts, string.format("%s<%s>@%.2f", tr.name, topName(tr), h.point.y)) end
  end
  return table.concat(parts, "; ")
end

-- probe(x, y, z) -> "free=<bool> enclosed=<bool> below=<object>@<y>" for one point (triggers ignored)
function probe(x, y, z)
  local q = Physics.queriesHitTriggers
  Physics.queriesHitTriggers = false
  local p = Vector3(x, y, z)
  local free = not Physics.CheckSphere(p, 0.3)
  local h = ray(p, DOWN, 200)
  local enc = enclosed(p)
  Physics.queriesHitTriggers = q
  local below = "nothing"
  if h then below = string.format("%s@%.2f", h.collider.gameObject.name, h.point.y) end
  return string.format("free=%s enclosed=%s below=%s", tostring(free), tostring(enc), below)
end

local function scanBody(x0, x1, z0, z1, yTop, yBottom, yStep, step, needEnclosed)
  local n, holes = 0, {}
  local x = x0
  while x <= x1 do
    local z = z0
    while z <= z1 do
      local y = yTop
      while y >= yBottom do
        local p = Vector3(x, y, z)
        n += 1
        if not Physics.CheckSphere(p, 0.3) and (not needEnclosed or enclosed(p)) and not ray(p, DOWN, 200) then
          table.insert(holes, string.format("%.1f/%.1f/%.1f", x, y, z))
          break
        end
        if yStep <= 0 then break end
        y -= yStep
      end
      z += step
    end
    x += step
  end
  return n .. "|" .. #holes .. "|" .. table.concat(holes, ";")
end

-- scan(...) -> "samples|holes|x/y/z;x/y/z;..." : one entry per grid column with a hole (highest level found).
-- yStep 0 = one level (yTop). needEnclosed = only count points walled in on four sides (interiors, underground).
function scan(x0, x1, z0, z1, yTop, yBottom, yStep, step, needEnclosed)
  local q = Physics.queriesHitTriggers
  Physics.queriesHitTriggers = false
  local ok, res = pcall(scanBody, x0, x1, z0, z1, yTop, yBottom, yStep, step, needEnclosed == true)
  Physics.queriesHitTriggers = q
  if ok then return res end
  return "error|0|" .. tostring(res)
end
