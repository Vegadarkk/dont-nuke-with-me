-- CrowdManager: the living city's people. A small pool walks the sidewalks around Aaron with
-- routines tied to the clock (morning commute, daytime shopping, few at night), the weather
-- (umbrellas, hurrying, fewer people in rain) and the week's panic (nervous, hurrying people,
-- queues, arguments, looting). Every person gets a different look: base model and outfit,
-- height and build, a slight tint and accessories. A look is never shown twice at once and the
-- same base model is never next to itself. People far away stop animating, then go back to
-- the pool. Static groups: uniformed staff at their posts, bus-stop waiters, queues, looters.
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: City life: crowd, traffic, ambience
-- Inputs (inspector properties): maxAgents (int), animRadius (float), spawnMin (float), spawnMax (float),
--   despawnRadius (float), crowdRoot (GameObject), indoorRoot (GameObject), accessories (GameObject),
--   dogPrefab (GameObject), leashTemplate (GameObject), tex1 (Texture), tex2 (Texture), tex3 (Texture),
--   tex4 (Texture), tex5 (Texture), tex6 (Texture), tex7 (Texture), tex8 (Texture), tex9 (Texture),
--   tex10 (Texture), tex11 (Texture), tex12 (Texture), tex13 (Texture), tex14 (Texture), tex15 (Texture),
--   tex16 (Texture), tex17 (Texture), tex18 (Texture), tex19 (Texture), tex20 (Texture), tex21 (Texture),
--   tex22 (Texture), tex23 (Texture), tex24 (Texture), tex25 (Texture), tex26 (Texture), tex27 (Texture),
--   tex28 (Texture), tex29 (Texture), tex30 (Texture), tex31 (Texture), tex32 (Texture), tex33 (Texture),
--   tex34 (Texture), tex35 (Texture), tex36 (Texture), tex37 (Texture), tex38 (Texture), tex39 (Texture),
--   tex40 (Texture), look1 (GameObject), look2 (GameObject), look3 (GameObject), look4 (GameObject),
--   look5 (GameObject), look6 (GameObject), look7 (GameObject), look8 (GameObject), look9 (GameObject),
--   look10 (GameObject), look11 (GameObject), look12 (GameObject), look13 (GameObject), look14 (GameObject),
--   look15 (GameObject), look16 (GameObject), look17 (GameObject), look18 (GameObject), look19 (GameObject),
--   look20 (GameObject), look21 (GameObject), look22 (GameObject), look23 (GameObject), look24 (GameObject),
--   look25 (GameObject), look26 (GameObject), look27 (GameObject), look28 (GameObject), look29 (GameObject),
--   look30 (GameObject), look31 (GameObject), look32 (GameObject), look33 (GameObject), look34 (GameObject),
--   look35 (GameObject), look36 (GameObject), look37 (GameObject), look38 (GameObject), look39 (GameObject),
--   look40 (GameObject), look41 (GameObject), look42 (GameObject), look43 (GameObject), look44 (GameObject),
--   look45 (GameObject), look46 (GameObject), look47 (GameObject), look48 (GameObject), look49 (GameObject),
--   look50 (GameObject), look51 (GameObject), look52 (GameObject), look53 (GameObject), look54 (GameObject),
--   look55 (GameObject), look56 (GameObject), look57 (GameObject), look58 (GameObject), look59 (GameObject),
--   look60 (GameObject)
-- API (functions other scripts call): pedestrianNear, getCount, agentObj, getAnimatedCount
-- Events / hooks: none
-- Talks to: CityGraph, Hud, Localization, TensionManager, TimeManager, TrafficManager, WeatherManager
-- Config keys read: none
-- Session keys (SessionState): none
-- ──────────────────────────────────────────────────
properties = {
  maxAgents = { type = int, default = 16 },
  animRadius = { type = float, default = 30.0 },
  spawnMin = { type = float, default = 34.0 },
  spawnMax = { type = float, default = 50.0 },
  despawnRadius = { type = float, default = 58.0 },
  crowdRoot = { type = GameObject },
  indoorRoot = { type = GameObject },
  accessories = { type = GameObject },
  dogPrefab = { type = GameObject },
  leashTemplate = { type = GameObject },
  tex1 = { type = Texture },
  tex2 = { type = Texture },
  tex3 = { type = Texture },
  tex4 = { type = Texture },
  tex5 = { type = Texture },
  tex6 = { type = Texture },
  tex7 = { type = Texture },
  tex8 = { type = Texture },
  tex9 = { type = Texture },
  tex10 = { type = Texture },
  tex11 = { type = Texture },
  tex12 = { type = Texture },
  tex13 = { type = Texture },
  tex14 = { type = Texture },
  tex15 = { type = Texture },
  tex16 = { type = Texture },
  tex17 = { type = Texture },
  tex18 = { type = Texture },
  tex19 = { type = Texture },
  tex20 = { type = Texture },
  tex21 = { type = Texture },
  tex22 = { type = Texture },
  tex23 = { type = Texture },
  tex24 = { type = Texture },
  tex25 = { type = Texture },
  tex26 = { type = Texture },
  tex27 = { type = Texture },
  tex28 = { type = Texture },
  tex29 = { type = Texture },
  tex30 = { type = Texture },
  tex31 = { type = Texture },
  tex32 = { type = Texture },
  tex33 = { type = Texture },
  tex34 = { type = Texture },
  tex35 = { type = Texture },
  tex36 = { type = Texture },
  tex37 = { type = Texture },
  tex38 = { type = Texture },
  tex39 = { type = Texture },
  tex40 = { type = Texture },
  look1 = { type = GameObject },
  look2 = { type = GameObject },
  look3 = { type = GameObject },
  look4 = { type = GameObject },
  look5 = { type = GameObject },
  look6 = { type = GameObject },
  look7 = { type = GameObject },
  look8 = { type = GameObject },
  look9 = { type = GameObject },
  look10 = { type = GameObject },
  look11 = { type = GameObject },
  look12 = { type = GameObject },
  look13 = { type = GameObject },
  look14 = { type = GameObject },
  look15 = { type = GameObject },
  look16 = { type = GameObject },
  look17 = { type = GameObject },
  look18 = { type = GameObject },
  look19 = { type = GameObject },
  look20 = { type = GameObject },
  look21 = { type = GameObject },
  look22 = { type = GameObject },
  look23 = { type = GameObject },
  look24 = { type = GameObject },
  look25 = { type = GameObject },
  look26 = { type = GameObject },
  look27 = { type = GameObject },
  look28 = { type = GameObject },
  look29 = { type = GameObject },
  look30 = { type = GameObject },
  look31 = { type = GameObject },
  look32 = { type = GameObject },
  look33 = { type = GameObject },
  look34 = { type = GameObject },
  look35 = { type = GameObject },
  look36 = { type = GameObject },
  look37 = { type = GameObject },
  look38 = { type = GameObject },
  look39 = { type = GameObject },
  look40 = { type = GameObject },
  look41 = { type = GameObject },
  look42 = { type = GameObject },
  look43 = { type = GameObject },
  look44 = { type = GameObject },
  look45 = { type = GameObject },
  look46 = { type = GameObject },
  look47 = { type = GameObject },
  look48 = { type = GameObject },
  look49 = { type = GameObject },
  look50 = { type = GameObject },
  look51 = { type = GameObject },
  look52 = { type = GameObject },
  look53 = { type = GameObject },
  look54 = { type = GameObject },
  look55 = { type = GameObject },
  look56 = { type = GameObject },
  look57 = { type = GameObject },
  look58 = { type = GameObject },
  look59 = { type = GameObject },
  look60 = { type = GameObject },
}

-- one row per look property: base model id, kind, bind-pose height (m), target height (m)
local LOOKS = {
  --LOOKS_BEGIN
  { base = 1, kind = "adult", h = 2.08, tgt = 1.78 },
  { base = 2, kind = "adult", h = 2.1, tgt = 1.82 },
  { base = 3, kind = "teen", h = 2.07, tgt = 1.68 },
  { base = 4, kind = "elder", h = 2.05, tgt = 1.68 },
  { base = 5, kind = "adult", h = 2.15, tgt = 1.8 },
  { base = 6, kind = "adult", h = 2.15, tgt = 1.76 },
  { base = 7, kind = "adult", h = 2.07, tgt = 1.68 },
  { base = 8, kind = "adult", h = 2.13, tgt = 1.74 },
  { base = 9, kind = "soldier", h = 2.1, tgt = 1.8 },
  { base = 10, kind = "clerk", h = 2.08, tgt = 1.76 },
  { base = 11, kind = "mail", h = 2.08, tgt = 1.66 },
  { base = 12, kind = "adult", h = 2.09, tgt = 1.66 },
  { base = 13, kind = "adult", h = 2.12, tgt = 1.58 },
  { base = 14, kind = "teen", h = 2.18, tgt = 1.7 },
  { base = 15, kind = "teen", h = 2.11, tgt = 1.62 },
  { base = 16, kind = "child", h = 2.08, tgt = 1.28 },
  { base = 17, kind = "child", h = 2.11, tgt = 1.15 },
  { base = 18, kind = "elder", h = 2.15, tgt = 1.7 },
  { base = 19, kind = "jogger", h = 2.13, tgt = 1.82 },
  { base = 20, kind = "jogger", h = 2.1, tgt = 1.68 },
  { base = 21, kind = "police", h = 2.13, tgt = 1.8 },
  { base = 22, kind = "fire", h = 2.21, tgt = 1.82 },
  { base = 23, kind = "medic", h = 2.1, tgt = 1.68 },
  { base = 16, kind = "child", h = 2.08, tgt = 1.28 },
  { base = 16, kind = "child", h = 2.08, tgt = 1.28 },
  { base = 17, kind = "child", h = 2.11, tgt = 1.15 },
  { base = 17, kind = "child", h = 2.11, tgt = 1.15 },
  { base = 1, kind = "adult", h = 2.08, tgt = 1.78 },
  { base = 1, kind = "adult", h = 2.08, tgt = 1.78 },
  { base = 18, kind = "elder", h = 2.15, tgt = 1.7 },
  { base = 18, kind = "elder", h = 2.15, tgt = 1.7 },
  { base = 19, kind = "jogger", h = 2.13, tgt = 1.82 },
  { base = 19, kind = "jogger", h = 2.13, tgt = 1.82 },
  { base = 20, kind = "jogger", h = 2.1, tgt = 1.68 },
  { base = 20, kind = "jogger", h = 2.1, tgt = 1.68 },
  { base = 5, kind = "adult", h = 2.15, tgt = 1.8 },
  { base = 5, kind = "adult", h = 2.15, tgt = 1.8 },
  { base = 6, kind = "adult", h = 2.15, tgt = 1.76 },
  { base = 6, kind = "adult", h = 2.15, tgt = 1.76 },
  { base = 8, kind = "adult", h = 2.13, tgt = 1.74 },
  { base = 8, kind = "adult", h = 2.13, tgt = 1.74 },
  { base = 4, kind = "elder", h = 2.05, tgt = 1.68 },
  { base = 4, kind = "elder", h = 2.05, tgt = 1.68 },
  { base = 14, kind = "teen", h = 2.18, tgt = 1.7 },
  { base = 14, kind = "teen", h = 2.18, tgt = 1.7 },
  { base = 15, kind = "teen", h = 2.11, tgt = 1.62 },
  { base = 15, kind = "teen", h = 2.11, tgt = 1.62 },
  { base = 13, kind = "adult", h = 2.12, tgt = 1.58 },
  { base = 13, kind = "adult", h = 2.12, tgt = 1.58 },
  { base = 12, kind = "adult", h = 2.09, tgt = 1.66 },
  { base = 12, kind = "adult", h = 2.09, tgt = 1.66 },
  { base = 7, kind = "adult", h = 2.07, tgt = 1.68 },
  { base = 7, kind = "adult", h = 2.07, tgt = 1.68 },
  --LOOKS_END
}
local LANES = {
  {-55,-12.75,51,-12.75,0.16,n1={9,2,10,2},n2={}},
  {-55,12.75,51,12.75,0.16,n1={},n2={}},
  {-55,-46.75,51,-46.75,0.16,n1={11,2},n2={}},
  {-55,-31.75,51,-31.75,0.16,n1={11,6.18,12,6.18,12,2},n2={}},
  {-7.5,12.25,-7.5,32.25,0.16,n1={},n2={}},
  {7.5,12.25,7.5,32.25,0.16,n1={},n2={}},
  {-7.5,-32.25,-7.5,-12.25,0.16,n1={},n2={}},
  {7.5,-32.25,7.5,-12.25,0.16,n1={},n2={}},
  {-57.5,-32.25,-57.5,-12.25,0.16,n1={4,1,12,2},n2={1,1}},
  {-42.5,-32.25,-42.5,-12.25,0.16,n1={4,1},n2={1,1}},
  {-99,-46.75,-57,-46.75,0.16,n1={16,2,17,2},n2={3,1}},
  {-99,-31.75,-57,-31.75,0.16,n1={18,2},n2={4,1,9,1}},
  {-169,-93.25,57,-93.25,0.16,n1={},n2={}},
  {-164,-67.75,57,-67.75,0.16,n1={},n2={}},
  {-115.5,-68.25,-115.5,-46.25,0.16,n1={},n2={17,1}},
  {-100.5,-68.25,-100.5,-46.25,0.16,n1={},n2={13,6.18,19,6.18,17,2}},
  {-113,-46.75,-101,-46.75,0.16,n1={15,2,16,2},n2={11,1,16,2}},
  {-113,-31.75,-101,-31.75,0.16,n1={},n2={12,1}},
  {27.5,-150.25,27.5,-95.25,0.16,n1={},n2={}},
  {42.5,-150.25,42.5,-95.25,0.16,n1={},n2={}},
  {-148,-168.5,-148,-120.75,3.55,n1={},n2={}},
  {-133,-168.5,-133,-120.75,3.55,n1={},n2={}},
  {-166,-146.25,-117,-146.25,3.55,n1={},n2={}},
  {-166,-131.25,-117,-131.25,3.55,n1={},n2={}},
  {-166,-178.25,-117,-178.25,3.55,n1={},n2={}},
  {-166,-163.25,-117,-163.25,3.55,n1={},n2={}}
}
local POSTS = {
  { kind = "police", x = 14.5, z = 12.15, ry = 180, when = "any" }, { kind = "police", x = 18, z = 11.85, ry = 160, when = "day" },
  { kind = "fire", x = 47.5, z = -68.85, ry = 180, when = "any" }, { kind = "medic", x = 29.5, z = 12.1, ry = 200, when = "any" },
  { kind = "clerk", x = -92.5, z = -68.45, ry = 180, when = "day" }, { kind = "clerk", x = 18.5, z = -150.35, ry = 180, when = "day" },
  { kind = "soldier", x = -39.5, z = -70.45, ry = 180, when = "checkpoint" }, { kind = "soldier", x = -45, z = -90.55, ry = 0, when = "checkpoint" },
  { kind = "police", x = -38, z = -91.25, ry = 0, when = "checkpoint" }, { kind = "soldier", x = -67, z = 9.85, ry = 180, when = "checkpoint" },
}
local BUS_STOPS = { { x = -22, z = -13.55, ry = 0 }, { x = 14, z = -46.45, ry = 0 } }
local QUEUES = {
  gas = { x = -88.4, z = -109.75, dx = -0.85, dz = 0, ry = 90 },
  freshway = { x = 17, z = -150.35, dx = 0, dz = -0.85, ry = 0 },
  hardware = { x = 16, z = -32.95, dx = 0.85, dz = 0, ry = 270 },
}
local LOOT = { x0 = 9, x1 = 25, z0 = -141.75, z1 = -111.75 }
local DENSITY = { [0] = 0.12, 0.08, 0.06, 0.06, 0.08, 0.2, 0.55, 0.85, 0.9, 0.7, 0.75, 0.85, 1.0, 0.95, 0.85, 0.85, 0.9, 1.0, 0.9, 0.7, 0.5, 0.35, 0.25, 0.18 }
local ACC = { Cap = { 0, -0.03, 0 }, Beanie = { 0, -0.04, 0 }, Glasses = { 0, -0.13, 0.1 }, Backpack = { 0, -0.62, -0.2 },
  Bag = { 0.3, -1.25, 0.04 }, Briefcase = { 0.3, -1.25, 0.02 }, Phone = { 0.08, -0.6, 0.28 }, Cup = { 0.26, -1.0, 0.14 },
  Cane = { 0.32, -1.55, 0.18 }, Umbrella = { 0.18, 0.32, 0.05 }, WaterPack = { 0, -0.8, 0.32 } }

local tm, ten, weather, hud, loc, traffic
local player
local agents = {}
local pool = {}          -- inactive agents kept for reuse, keyed by look index
local activeLooks = {}
local timer, spawnTimer = 0, 0
local lookProp = {}
local nextId = 0

local function L(k) return if loc then loc.t(k) else k end
local function rnd(a, b) return a + (b - a) * math.random() end

local graph
local function G()
  if not graph then graph = go:GetComponent("CityGraph") end
  return graph
end
-- a new walk across town on the sidewalk graph
local function newRoute(a)
  local g = G()
  if not g then return false end
  if a.planAt and Time.time < a.planAt then return false end
  a.planAt = Time.time + 1.5
  local pos = a.obj.transform.position
  for _ = 1, 4 do
    local gi = g.randomNear(pos.x, pos.z, 25, 70)
    local s = g.route(g.nearest(pos.x, pos.z), gi)
    if s ~= "" then
      a.route = {}
      for v in string.gmatch(s, "%d+") do table.insert(a.route, tonumber(v)) end
      a.ri = 1; a.crossing = false
      return true
    end
  end
  a.route = nil
  return false
end
local function lanePoint(li, t)
  local l = LANES[li]
  local dx, dz = l[3] - l[1], l[4] - l[2]
  local len = math.sqrt(dx * dx + dz * dz)
  local k = if len > 0 then t / len else 0
  return l[1] + dx * k, l[5], l[2] + dz * k, dx / math.max(len, 0.01), dz / math.max(len, 0.01), len
end

local function nearSameBase(base, x, z)
  for _, a in ipairs(agents) do
    if a.base == base then
      local p = a.obj.transform.position
      if (p.x - x) ^ 2 + (p.z - z) ^ 2 < 400 then return true end
    end
  end
  return false
end

local function pickLook(kinds, x, z)
  local cands = {}
  for i, lk in ipairs(LOOKS) do
    if lookProp[i] and not activeLooks[i] and kinds[lk.kind] and not nearSameBase(lk.base, x, z) then table.insert(cands, i) end
  end
  if #cands == 0 then return nil end
  return cands[math.random(1, #cands)]
end

local function attach(a, name)
  if not self.accessories then return end
  local t = self.accessories.transform:Find(name)
  if not t then return end
  self.accessories:SetActive(true)
  local o = go.Instantiate(t.gameObject)
  self.accessories:SetActive(false)
  o.transform:SetParent(a.obj.transform, false)
  local off = ACC[name] or { 0, 0, 0 }
  local h = LOOKS[a.look].h
  o.transform.localPosition = Vector3(off[1], h + off[2], off[3])
  o.transform.localRotation = Quaternion.identity
  o:SetActive(true)
  table.insert(a.acc, o)
end

local function findSkin(o)
  local t = o.transform
  for i = 0, t.childCount - 1 do
    local c = t:GetChild(i)
    local sk = c.gameObject:GetComponent("SkinnedMeshRenderer")
    if sk then return sk end
    for j = 0, c.childCount - 1 do
      local sk2 = c:GetChild(j).gameObject:GetComponent("SkinnedMeshRenderer")
      if sk2 then return sk2 end
    end
  end
  return nil
end

local function spawn(look, x, y, z, ry, role, parent)
  local lk = LOOKS[look]
  local obj = nil
  local list = pool[look]
  if list and #list > 0 then obj = table.remove(list) end
  if not obj then
    obj = go.Instantiate(lookProp[look])
    if not obj then return nil end
  end
  obj.transform:SetParent((parent or self.crowdRoot).transform, true)
  obj:SetActive(true)
  local h = lk.tgt * rnd(0.95, 1.05)
  local s = h / lk.h
  local build = rnd(0.92, 1.08)
  obj.transform.localScale = Vector3(s * build, s, s * build)
  obj.transform.position = Vector3(x, y, z)
  obj.transform:SetEulerAngles(0, ry or 0, 0)
  nextId = nextId + 1
  local a = { obj = obj, look = look, base = lk.base, kind = lk.kind, role = role, acc = {}, offset = rnd(-0.45, 0.45), t = 0, dir = 1,
    lane = 1, speed = 1.35, speedNow = 0, timer = 0, id = nextId, anim = obj:GetComponent("CharacterAnimator"), skin = findSkin(obj), animOn = true }
  if a.anim then a.anim.applyRootMotion = false; a.anim:SetBool("Grounded", true); a.anim:SetFloat("MotionSpeed", 1); a.anim.enabled = true end
  if a.skin then
    a.skin:ClearOverrides()
    -- outfit variant: same body, another outfit texture
    if lk.tex and self["tex" .. lk.tex] then a.skin:SetOverrideTexture("_BaseMap", self["tex" .. lk.tex]) end
    local v = rnd(0.9, 1.04)
    a.skin:SetOverrideColor("_BaseColor", Color(v, v * rnd(0.98, 1.02), v * rnd(0.97, 1.03), 1))
  end
  activeLooks[look] = true
  table.insert(agents, a)
  return a
end

local function despawn(i)
  local a = agents[i]
  if a.dog and go.IsAlive(a.dog) then a.dog:Destroy() end
  if a.leash and go.IsAlive(a.leash) then a.leash:Destroy() end
  for _, o in ipairs(a.acc) do if go.IsAlive(o) then o:Destroy() end end
  activeLooks[a.look] = nil
  if go.IsAlive(a.obj) then
    a.obj:SetActive(false)
    pool[a.look] = pool[a.look] or {}
    table.insert(pool[a.look], a.obj)
  end
  table.remove(agents, i)
end

local function dressFor(a, hour, rain, nervous)
  local k = a.kind
  if rain and (a.role == "walk" or a.role == "shop" or a.role == "commute") and k ~= "child" then attach(a, "Umbrella")
  elseif a.role == "shop" then attach(a, "Bag")
  elseif a.role == "commute" then attach(a, if math.random() < 0.5 then "Backpack" else "Briefcase")
  elseif a.role == "phone" then attach(a, "Phone")
  elseif a.role == "loot" then attach(a, "WaterPack") end
  if k == "elder" and a.role ~= "post" then attach(a, "Cane") end
  if (k == "adult" or k == "teen") and a.role ~= "post" then
    local r = math.random()
    if r < 0.14 then attach(a, "Cap") elseif r < 0.24 and (hour < 9 or rain) then attach(a, "Beanie") end
    if math.random() < 0.18 then attach(a, "Glasses") end
    if not rain and a.role == "walk" and hour >= 6 and hour < 11 and math.random() < 0.25 then attach(a, "Cup") end
    if k == "teen" and a.role == "walk" and math.random() < 0.5 then attach(a, "Backpack") end
  end
end

local function setRole(a, role, hour, rain, nervous)
  a.role = role
  local base = if role == "jog" then 3.0 elseif role == "hurry" then 2.7 elseif role == "commute" then 1.55 elseif role == "phone" then 0.95
    elseif a.kind == "elder" then 0.85 elseif a.kind == "child" then 1.25 else rnd(1.2, 1.5)
  if rain and role ~= "jog" then base = base * 1.25 end
  if nervous and role ~= "jog" then base = base * 1.15 end
  a.speed = base
end

local function playerPos()
  if not go.IsAlive(player) then player = go.Find("Player") end
  return if player then player.transform.position else nil
end

local function trySpawnWalker(p, hour, rain, nervous)
  for _ = 1, 10 do
    -- on the sidewalk graph, out of sight range
    local li, t = 1, 0
    local x, y, z
    local gq = G()
    if gq and gq.count() > 0 then
      local q = gq.pos(gq.randomNear(p.x, p.z, self.spawnMin, self.spawnMax))
      x, y, z = q.x, q.y, q.z
    else
      li = math.random(1, #LANES); x, y, z = lanePoint(li, rnd(0, 10))
    end
    local d = math.sqrt((x - p.x) ^ 2 + (z - p.z) ^ 2)
    if d > self.spawnMin and d < self.spawnMax then
      -- role by the hour
      local r = math.random()
      local role = "walk"
      local kinds = { adult = true, teen = true, elder = true, mail = hour >= 9 and hour < 17 }
      if hour >= 6 and hour < 9 and r < 0.4 then role = "commute"; kinds = { adult = true, police = true, medic = true, clerk = true, fire = true }
      elseif hour >= 6 and hour < 10 and r < 0.55 and not rain then role = "jog"; kinds = { jogger = true }
      elseif hour >= 10 and hour < 19 and r < 0.45 then role = "shop"
      elseif r < 0.6 then role = "phone"; kinds = { adult = true, teen = true }
      elseif nervous and r < 0.75 then role = "hurry" end
      local look = pickLook(kinds, x, z) or pickLook({ adult = true, teen = true, elder = true }, x, z)
      if not look then return end
      local a = spawn(look, x, y, z, 0, role)
      if not a then return end
      a.lane = li; a.t = t; a.dir = if math.random() < 0.5 then 1 else -1
      setRole(a, role, hour, rain, nervous)
      dressFor(a, hour, rain, nervous)
      -- some people walk a dog on a leash
      if role == "walk" and self.dogPrefab and a.kind ~= "child" and hour >= 7 and hour < 21 and math.random() < 0.2 then
        local d = go.Instantiate(self.dogPrefab)
        if d then
          d.transform:SetParent(self.crowdRoot.transform, true)
          d.transform.position = Vector3(x, y, z)
          local ma = d:GetComponent("ModelAnimator")
          if ma then ma:Play("preset:quadruped:walk") end
          a.dog = d
          if self.leashTemplate then
            if self.accessories then self.accessories:SetActive(true) end
            a.leash = go.Instantiate(self.leashTemplate)
            if self.accessories then self.accessories:SetActive(false) end
            a.leash.transform:SetParent(self.crowdRoot.transform, true)
          end
          a.speed = math.min(a.speed, 1.25)
        end
      end
      -- a parent sometimes walks with a child
      if role == "walk" and a.kind == "adult" and hour >= 8 and hour < 19 and math.random() < 0.25 then
        local cl = pickLook({ child = true }, x, z)
        if cl then
          local c = spawn(cl, x + 0.7, y, z, 0, "follow")
          if c then c.leader = a; c.speed = a.speed; dressFor(c, hour, rain, nervous) end
        end
      end
      return
    end
  end
end

local function ensureStatic(key, count, make)
  local have = 0
  for _, a in ipairs(agents) do if a.group == key then have = have + 1 end end
  for i = have + 1, count do make(i) end
end

local function clearGroup(key)
  for i = #agents, 1, -1 do if agents[i].group == key then despawn(i) end end
end

function start()
  local s = go.Find("GameSession_Live")
  if s then
    tm = s:GetComponent("TimeManager"); ten = s:GetComponent("TensionManager"); weather = s:GetComponent("WeatherManager")
    loc = s:GetComponent("Localization")
    local h = s.transform:Find("Session UI/HUD"); hud = h and h.gameObject:GetComponent("Hud")
  end
  local tg = go.Find("Traffic Manager")
  traffic = tg and tg:GetComponent("TrafficManager")
  for i = 1, #LOOKS do lookProp[i] = self["look" .. i] end
  if self.accessories then self.accessories:SetActive(false) end
end

-- for traffic: is anyone standing or walking within r metres of (x, z)?
function pedestrianNear(x, z, r)
  for _, a in ipairs(agents) do
    local p = a.obj.transform.position
    if (p.x - x) ^ 2 + (p.z - z) ^ 2 < r * r then return true end
  end
  return false
end
-- people standing in the queue "gas" | "freshway" | "hardware"
function queueCount(name) local n = 0; for _, a in ipairs(agents) do if a.group == "q_" .. name then n += 1 end end; return n end
function getCount() return #agents end
function agentObj(i) local a = agents[i]; return a and a.obj end
function getAnimatedCount()
  local n = 0
  for _, a in ipairs(agents) do if a.animOn then n = n + 1 end end
  return n
end

local storesC, rushBarkT = nil, 0   -- StoreManager (stove rush after the gas cut, fetched on first use); seconds to the next queue argument
local function staticGroups(p, hour, day, panic)
  local function near(x, z, r) return (p.x - x) ^ 2 + (p.z - z) ^ 2 < r * r end
  -- staff at posts
  for i, ps in ipairs(POSTS) do
    local ok = ps.when == "any" or (ps.when == "day" and hour >= 8 and hour < 20) or (ps.when == "checkpoint" and ten ~= nil and ten.isCheckpoints())
    local key = "post" .. i
    if ok and near(ps.x, ps.z, 48) then
      ensureStatic(key, 1, function()
        local look = pickLook({ [ps.kind] = true }, ps.x, ps.z)
        if look then local a = spawn(look, ps.x, 0.16, ps.z, ps.ry, "post"); if a then a.group = key; a.static = true end end
      end)
    else clearGroup(key) end
  end
  -- bus stop waiters (daytime)
  for i, b in ipairs(BUS_STOPS) do
    local key = "bus" .. i
    local want = if hour >= 6 and hour < 21 then (if hour < 9 or (hour >= 16 and hour < 19) then 3 else 2) else 0
    if want > 0 and near(b.x, b.z, 48) then
      ensureStatic(key, want, function(n)
        local look = pickLook({ adult = true, teen = true, elder = true }, b.x, b.z)
        if look then
          local a = spawn(look, b.x + (n - 2) * 1.1, 0.16, b.z - 0.2 * n, b.ry + rnd(-25, 25), "bus")
          if a then a.group = key; a.static = true; a.stop = i; dressFor(a, hour, false, false) end
        end
      end)
    else clearGroup(key) end
  end
  -- queues: gas station and FreshWay from Sept 18-19, hardware store (propane) on Sept 20
  local shortage = if ten then ten.getShortageLevel() else 0
  -- the stove rush after the gas cut (StoreManager.rushActive) also lines people up at these three stores
  local RUSHQ = { gas = "gas_station", freshway = "freshway", hardware = "hardware_store" }
  if storesC == nil then local s0 = go.Find("GameSession_Live"); storesC = s0 and s0:GetComponent("StoreManager") or false end
  local function rush(name) return storesC and RUSHQ[name] ~= nil and storesC.rushActive(RUSHQ[name]) end
  local qs = {
    gas = (shortage >= 1 and shortage <= 2 and hour >= 7 and hour < 21) or rush("gas"),
    freshway = (shortage >= 1 and hour >= 7 and hour < 22 and not (ten and ten.isLooting())) or rush("freshway"),
    hardware = (ten ~= nil and ten.isGasCut() and day >= 7 and hour >= 7 and hour < 14) or rush("hardware"),
  }
  for name, q in pairs(QUEUES) do
    local key = "q_" .. name
    local n = if qs[name] then math.clamp(math.floor(panic / 9), 3, 9) else 0
    if n > 0 and near(q.x, q.z, 50) then
      ensureStatic(key, n, function(k)
        local look = pickLook({ adult = true, teen = true, elder = true }, q.x, q.z)
        if look then
          local a = spawn(look, q.x + q.dx * k + rnd(-0.12, 0.12), 0.16, q.z + q.dz * k + rnd(-0.12, 0.12), q.ry + rnd(-20, 20), "queue")
          if a then a.group = key; a.static = true; dressFor(a, hour, false, true) end
        end
      end)
    else clearGroup(key) end
  end
  -- arguments in a rush queue: every few seconds someone in line snaps (speech bubble through Barks)
  rushBarkT -= 0.5
  if rushBarkT <= 0 then
    rushBarkT = 4 + math.random() * 4
    local cands = {}
    for _, a in ipairs(agents) do
      if a.role == "queue" and a.group and rush(string.sub(a.group, 3)) then table.insert(cands, a) end
    end
    if #cands > 0 then
      local s0 = go.Find("GameSession_Live")
      local b = s0 and s0:GetComponent("Barks")
      if b and b.say(cands[math.random(1, #cands)].obj, "civilians", "rush", false) then Debug.Log("CrowdManager: rush queue argument") end
    end
  end
  -- looting crowd inside the FreshWay (Sept 20 afternoon)
  local looting = ten ~= nil and ten.isLooting()
  if looting and near(15, -100, 60) then
    ensureStatic("loot", 7, function()
      local look = pickLook({ adult = true, teen = true }, 15, -100)
      if look then
        local a = spawn(look, rnd(LOOT.x0, LOOT.x1), 0.16, rnd(LOOT.z0, LOOT.z1), 0, "loot", self.indoorRoot)
        if a then a.group = "loot"; a.speed = rnd(2.6, 3.4); a.dest = nil; dressFor(a, hour, false, true) end
      end
    end)
  else clearGroup("loot") end
end

-- wall clearance: a body capsule (0.6-1.5 m above the feet, radius 0.32 m) may never overlap a building
-- collider (anything under an object with CutawayBuilding). Steps that would are refused.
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
local function moveAgent(a, dt, p)
  local anim = a.anim
  if a.static then
    if a.role == "loot" then
      local pos = a.obj.transform.position
      if not a.dest or ((a.dest.x - pos.x) ^ 2 + (a.dest.z - pos.z) ^ 2) < 1 then a.dest = Vector3(rnd(LOOT.x0, LOOT.x1), pos.y, rnd(LOOT.z0, LOOT.z1)) end
      local dx, dz = a.dest.x - pos.x, a.dest.z - pos.z
      local len = math.sqrt(dx * dx + dz * dz)
      do local np = pos + Vector3(dx / len, 0, dz / len) * (a.speed * dt); if not wallBlocked(np) then a.obj.transform.position = np end end
      a.obj.transform:SetEulerAngles(0, math.deg(math.atan2(dx, dz)), 0)
      if anim and a.animOn then anim:SetFloat("Speed", 6); anim:SetFloat("MotionSpeed", a.speed / 6) end
    elseif anim and a.animOn then
      anim:SetFloat("Speed", 0)
    end
    return
  end
  if a.role == "follow" then
    local ld = a.leader
    if not ld or not go.IsAlive(ld.obj) or not ld.obj.activeSelf then a.dead = true; return end
    local lt = ld.obj.transform
    local tgt = lt.position + lt.right * 0.75 - lt.forward * 0.25
    local pos = a.obj.transform.position
    local d = tgt - pos
    a.obj.transform.position = pos + d * math.min(1, dt * 4)
    a.obj.transform.rotation = lt.rotation
    if anim and a.animOn then
      local sp = ld.speedNow
      anim:SetFloat("Speed", math.clamp(sp / math.max(0.3, ld.speed), 0, 1) * 2); anim:SetFloat("MotionSpeed", math.clamp(ld.speed / 1.6, 0.5, 1.5))
    end
    return
  end
  if a.role == "chat" then
    a.timer = a.timer - dt
    if anim and a.animOn then anim:SetFloat("Speed", 0) end
    if a.timer > 0 then return end
    a.role = "walk"
  end
  -- walking the sidewalk graph (CityGraph): routes, crosswalks (wait while a car is near), Aaron and
  -- obstacles ahead (yield, sidestep), and an unstuck fallback (re-route, then the nearest node)
  local g = G()
  if g and (not a.route or a.ri > #a.route) then newRoute(a) end
  local pos = a.obj.transform.position
  local x, y, z, fx, fz = pos.x, pos.y, pos.z, 0, 1
  if g and a.route and a.ri <= #a.route then
    local node = a.route[a.ri]
    local t = g.pos(node)
    local wait = false
    if a.ri > 1 and not a.crossing and g.isCrossing(a.route[a.ri - 1], node) then
      if traffic and traffic.enabled and traffic.carNear((pos.x + t.x) / 2, (pos.z + t.z) / 2, 12) then wait = true else a.crossing = true end
    end
    local dx, dz = t.x - pos.x, t.z - pos.z
    local dl = math.sqrt(dx * dx + dz * dz)
    if dl < 0.6 then a.ri += 1; a.crossing = false end
    if dl > 0.01 then fx, fz = dx / dl, dz / dl end
    local want = if wait then 0 else a.speed
    if p then
      local px, pz = p.x - pos.x, p.z - pos.z
      local along, side = px * fx + pz * fz, px * fz - pz * fx
      if along > 0 and along < 1.4 and math.abs(side) < 0.7 then want = 0 end
    end
    local hit = Physics.Raycast(pos + Vector3(0, 0.9, 0), Vector3(fx, 0, fz), 0.9)
    if hit and hit.collider and hit.collider.gameObject ~= a.obj then
      local s = a.side or 1
      local nx, nz = fx + fz * s * 1.2, fz - fx * s * 1.2
      local m = math.sqrt(nx * nx + nz * nz)
      fx, fz = nx / m, nz / m
      local hit2 = Physics.Raycast(pos + Vector3(0, 0.9, 0), Vector3(fx, 0, fz), 0.7)
      if hit2 and hit2.collider and hit2.collider.gameObject ~= a.obj then want = 0 end
    end
    a.speedNow = a.speedNow + (want - a.speedNow) * math.min(1, dt * 6)
    local stepL = math.min(a.speedNow * dt, math.max(dl, 0.01))
    x, z = pos.x + fx * stepL, pos.z + fz * stepL
    y = pos.y + (t.y - pos.y) * math.min(1, dt * 4)
    a.progT = (a.progT or 0) + dt
    if a.progT > 2 then
      a.progT = 0
      local lp = a.lastP
      a.lastP = pos
      if lp and Vector3(pos.x - lp.x, 0, pos.z - lp.z).magnitude < 0.3 and not wait then
        a.stuck = (a.stuck or 0) + 1; a.side = -(a.side or 1)
        if a.stuck == 2 then newRoute(a) end
        if a.stuck >= 3 then local q = g.pos(g.nearest(pos.x, pos.z)); x, y, z = q.x, q.y, q.z; a.stuck = 0; newRoute(a) end
      else a.stuck = 0 end
    end
  end
  local rx, rz = fz, -fx
  do local np = Vector3(x, y, z); if not wallBlocked(np) then a.obj.transform.position = np end end
  if a.dog and go.IsAlive(a.dog) then
    local dp = a.dog.transform.position
    local tgt = Vector3(x + rx * (a.offset - 0.8) + fx * 1.2, y, z + rz * (a.offset - 0.8) + fz * 1.2)
    local nd = dp + (tgt - dp) * math.min(1, dt * 3)
    a.dog.transform.position = nd
    a.dog.transform:SetEulerAngles(0, math.deg(math.atan2(fx, fz)), 0)
    if a.leash then
      local hand = a.obj.transform.position + Vector3(rx * 0.25, 0.9, rz * 0.25) * 1
      local collar = nd + Vector3(0, 0.45, 0) + Vector3(fx, 0, fz) * 0.35
      local mid = (hand + collar) * 0.5
      local dv = collar - hand
      a.leash.transform.position = mid
      a.leash.transform.rotation = Quaternion.LookRotation(dv)
      a.leash.transform.localScale = Vector3(0.015, 0.015, dv.magnitude)
    end
  end
  local cur = a.obj.transform.eulerAngles.y
  a.obj.transform:SetEulerAngles(0, Math.LerpAngle(cur, math.deg(math.atan2(fx, fz)), dt * 7), 0)
  if anim and a.animOn then
    if a.role == "jog" or a.role == "hurry" then
      anim:SetFloat("Speed", math.clamp(a.speedNow / a.speed, 0, 1) * 6); anim:SetFloat("MotionSpeed", a.speed / 6)
    else
      anim:SetFloat("Speed", math.clamp(a.speedNow / math.max(0.3, a.speed), 0, 1) * 2); anim:SetFloat("MotionSpeed", math.clamp(a.speed / 2, 0.35, 1.5))
    end
  end
end

function update()
  local dt = Time.deltaTime
  if dt <= 0 or not tm then return end
  local p = playerPos()
  if not p then return end
  for i = #agents, 1, -1 do
    local a = agents[i]
    if not go.IsAlive(a.obj) then table.remove(agents, i)
    else
      moveAgent(a, dt, p)
      if a.dead then despawn(i) end
    end
  end
  timer = timer - dt
  if timer > 0 then return end
  timer = 0.5
  local hour = tm.getHourFloat()
  local day = if ten then ten.getDay() else 1
  local panic = if ten then ten.getPanic() else 0
  local rain = weather ~= nil and weather.getRain() > 0.3
  local nervous = panic >= 45
  -- level of detail and despawning
  local r2 = self.animRadius ^ 2
  for i = #agents, 1, -1 do
    local a = agents[i]
    local q = a.obj.transform.position
    local d2 = (q.x - p.x) ^ 2 + (q.z - p.z) ^ 2
    local on = d2 < r2
    if on ~= a.animOn and a.anim then a.animOn = on; a.anim.enabled = on end
    if not a.static and d2 > self.despawnRadius ^ 2 then despawn(i)
    elseif a.role == "bus" and d2 > 1600 and traffic and traffic.isBusAt(a.stop) and math.random() < 0.35 then Debug.Log(string.format("[npc] bus-boarded %s d=%.1f", a.obj.name, math.sqrt(d2))); despawn(i) end   -- never within 40 m of Aaron
  end
  staticGroups(p, hour, day, panic)
  -- walkers: target count from the hour, the weather and the panic
  local dens = DENSITY[math.floor(hour) % 24] or 0.5
  if rain then dens = dens * 0.7 end
  if day >= 7 then dens = dens * 0.6 end
  local walkers = 0
  for _, a in ipairs(agents) do if not a.static then walkers = walkers + 1 end end
  local target = math.floor(self.maxAgents * dens + 0.5)
  if walkers < target then trySpawnWalker(p, hour, rain, nervous) end
  -- two people stop to chat (or argue, later in the week)
  if math.random() < 0.04 then
    for _, a in ipairs(agents) do
      if a.role == "walk" and not a.static then
        for _, b in ipairs(agents) do
          if b ~= a and b.role == "walk" and not b.static and b.lane == a.lane and math.abs(b.t - a.t) < 3 then
            a.role, b.role = "chat", "chat"
            a.timer, b.timer = rnd(15, 30), rnd(15, 30)
            local pa, pb = a.obj.transform.position, b.obj.transform.position
            a.obj.transform:SetEulerAngles(0, math.deg(math.atan2(pb.x - pa.x, pb.z - pa.z)), 0)
            b.obj.transform:SetEulerAngles(0, math.deg(math.atan2(pa.x - pb.x, pa.z - pb.z)), 0)
            if nervous and hud and (pa.x - p.x) ^ 2 + (pa.z - p.z) ^ 2 < 100 then hud.showSubtitle(L("crowd.argue" .. math.random(1, 4)), 4, false) end
            break
          end
        end
        break
      end
    end
  end
end
