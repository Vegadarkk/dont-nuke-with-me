-- TrafficManager: cars on Main St, Dock St and S 38th St. Cars keep their distance, stop at red
-- lights, at checkpoints (from Sept 17) and for people in front of them; a driver honks when
-- Aaron walks in the road. A bus runs a loop and stops at two bus stops. Some cars pull into a
-- parking space for a while, then leave again.
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: City life: crowd, traffic, ambience
-- Inputs (inspector properties): carPrefab (GameObject), busPrefab (GameObject), root (GameObject),
--   horn (AudioSource), brakes (AudioSource), lightA (GameObject), lightB (GameObject), carsPerLane (int),
--   cruise (float)
-- API (functions other scripts call): isBusAt, carNear, getCarCount
-- Events / hooks: none
-- Talks to: CrowdManager, TensionManager, TimeManager
-- Config keys read: none
-- Session keys (SessionState): none
-- ──────────────────────────────────────────────────
properties = {
  carPrefab = { type = GameObject },
  busPrefab = { type = GameObject },
  root = { type = GameObject },
  horn = { type = AudioSource },
  brakes = { type = AudioSource },
  lightA = { type = GameObject },     -- traffic light heads at Main x Cross (children: Red, Amber, Green)
  lightB = { type = GameObject },     -- at Dock x Cross
  carsPerLane = { type = int, default = 2 },
  cruise = { type = float, default = 8.5 },
}

-- lanes: z, x from, x to, direction (+1 east / -1 west); eastbound keeps right (south side)
local LANES = {
  -- widened streets: arterials (Main St, S 38th) use the inner of two lanes each way beside a centre turn lane; Dock St one lane each way
  { z = -3.5, x0 = -56, x1 = 52, dir = 1 }, { z = 3.5, x0 = -56, x1 = 52, dir = -1 },
  { z = -41, x0 = -114, x1 = 52, dir = 1 }, { z = -37.5, x0 = -114, x1 = 52, dir = -1 },
  { z = -84, x0 = -165, x1 = 58, dir = 1 }, { z = -77, x0 = -165, x1 = 58, dir = -1 },
}
local LIGHT_X = 0             -- both lit intersections are on the cross street at x = 0
local SLOTS = { { x = -32, z = -10.85, lane = 1 }, { x = 24, z = -10.85, lane = 1 }, { x = -14, z = 10.85, lane = 2 } }
local BUS_ROUTE = { { lane = 1, stopX = -22 }, { lane = 3, stopX = 14 } }
local COLORS = { Color(0.75, 0.12, 0.1, 1), Color(0.15, 0.2, 0.35, 1), Color(0.8, 0.8, 0.82, 1), Color(0.2, 0.35, 0.22, 1), Color(0.95, 0.95, 0.93, 1), Color(0.1, 0.1, 0.11, 1), Color(0.55, 0.4, 0.25, 1) }

local cars = {}
local bus = nil
local tm, ten, crowd
local player
local phase, phaseT = "green", 0
local hornT = 0
local slotUsed = {}
local busAt = 0
local lightHeads = {}

local function heads(o)
  if not o then return end
  local t = o.transform
  for i = 0, t.childCount - 1 do
    local h = t:GetChild(i)
    local r, a, g = h:Find("Red"), h:Find("Amber"), h:Find("Green")
    table.insert(lightHeads, { r = r and r.gameObject:GetComponent("MeshRenderer"), a = a and a.gameObject:GetComponent("MeshRenderer"), g = g and g.gameObject:GetComponent("MeshRenderer") })
  end
end

local function showLights()
  local off = Color(0, 0, 0, 1)
  for _, h in ipairs(lightHeads) do
    if h.r then h.r:SetOverrideColor("_EmissionColor", if phase == "red" then Color(2.2, 0.15, 0.08, 1) else off) end
    if h.a then h.a:SetOverrideColor("_EmissionColor", if phase == "amber" then Color(2.2, 1.2, 0.1, 1) else off) end
    if h.g then h.g:SetOverrideColor("_EmissionColor", if phase == "green" then Color(0.2, 2.0, 0.6, 1) else off) end
  end
end

local function newCar(laneIdx, x)
  local o = go.Instantiate(self.carPrefab)
  if not o then return end
  o.transform:SetParent(self.root.transform, true)
  local col = COLORS[math.random(1, #COLORS)]
  for _, n in ipairs({ "Body", "Roof" }) do
    local p = o.transform:Find(n)
    local mr = p and p.gameObject:GetComponent("MeshRenderer")
    if mr then mr:SetTint(col) end
  end
  local c = { obj = o, lane = laneIdx, x = x, speed = self.cruise, state = "drive", timer = 0 }
  table.insert(cars, c)
  return c
end

function start()
  local s = go.Find("GameSession_Live")
  tm = s and s:GetComponent("TimeManager")
  ten = s and s:GetComponent("TensionManager")
  local gm = go.Find("Game Managers")
  crowd = gm and gm:GetComponent("CrowdManager")
  heads(self.lightA); heads(self.lightB)
  showLights()
  if not self.carPrefab or not self.root then return end
  for li, l in ipairs(LANES) do
    for k = 1, self.carsPerLane do newCar(li, l.x0 + (l.x1 - l.x0) * (k - 0.5) / self.carsPerLane + math.random() * 8) end
  end
  if self.busPrefab then
    local o = go.Instantiate(self.busPrefab)
    if o then
      o.transform:SetParent(self.root.transform, true)
      bus = { obj = o, leg = 1, x = -48, speed = 7, state = "drive", timer = 0 }
    end
  end
end

local function blockedAhead(laneIdx, x, dir, selfObj, range)
  local nearest = range
  for _, c in ipairs(cars) do
    if c.obj ~= selfObj and c.lane == laneIdx and c.state ~= "parked" then
      local d = (c.x - x) * dir
      if d > 0 and d < nearest then nearest = d end
    end
  end
  if bus and bus.obj ~= selfObj and BUS_ROUTE[bus.leg].lane == laneIdx then
    local d = (bus.x - x) * dir
    if d > 0 and d < nearest then nearest = d - 4 end
  end
  return nearest
end

local function stopLine(l, x)
  -- red or amber light: stop before the crossing (6 m before the cross street)
  if phase ~= "green" and math.abs(l.z) < 40 then
    local line = LIGHT_X - 6.5 * l.dir
    local d = (line - x) * l.dir
    if d > 0 and d < 25 then return d end
  end
  -- checkpoint on S 38th from Sept 17
  if ten and ten.isCheckpoints() and l.z < -55 then
    local line = -40 - 7 * l.dir
    local d = (line - x) * l.dir
    if d > 0 and d < 25 then return d end
  end
  return 999
end

local function drive(c, l, dt, p, wantMax)
  local gap = blockedAhead(c.lane, c.x, l.dir, c.obj, 30)
  local stopD = math.min(stopLine(l, c.x), gap - 6)
  local want = wantMax
  if stopD < 18 then want = math.min(want, math.max(0, stopD) * 0.6) end
  -- people in the road ahead
  if p and math.abs(p.z - l.z) < 2.2 then
    local d = (p.x - c.x) * l.dir
    if d > 0 and d < 10 then
      want = 0
      if hornT <= 0 and self.horn then
        self.horn.transform.position = c.obj.transform.position
        self.horn:Play()
        hornT = 3.5
      end
    end
  end
  if crowd and crowd.pedestrianNear(c.x + l.dir * 5, l.z, 2.2) then want = 0 end
  c.speed = c.speed + math.clamp(want - c.speed, -9 * dt, 3 * dt)
  c.x = c.x + l.dir * c.speed * dt
  if (l.dir > 0 and c.x > l.x1) or (l.dir < 0 and c.x < l.x0) then c.x = if l.dir > 0 then l.x0 else l.x1 end
end

function update()
  local dt = Time.deltaTime
  if dt <= 0 then return end
  if not go.IsAlive(player) then player = go.Find("Player") end
  local p = if player then player.transform.position else nil
  hornT = hornT - dt
  phaseT = phaseT + dt
  local was = phase
  if phase == "green" and phaseT > 18 then phase, phaseT = "amber", 0
  elseif phase == "amber" and phaseT > 3 then phase, phaseT = "red", 0
  elseif phase == "red" and phaseT > 11 then phase, phaseT = "green", 0 end
  if phase ~= was then showLights() end
  local night = tm ~= nil and (tm.getHourFloat() < 5.5 or tm.getHourFloat() > 23)
  for _, c in ipairs(cars) do
    local l = LANES[c.lane]
    if c.state == "drive" then
      drive(c, l, dt, p, if night then self.cruise * 1.1 else self.cruise)
      -- now and then a car on Main St pulls into a free parking space
      for si, s in ipairs(SLOTS) do
        if not slotUsed[si] and s.lane == c.lane and math.abs(c.x - s.x) < 0.6 and math.random() < 0.004 then
          slotUsed[si] = c; c.state = "parking"; c.timer = 0; c.slot = si
        end
      end
      c.obj.transform.position = Vector3(c.x, 0.04, l.z)
      c.obj.transform:SetEulerAngles(0, if l.dir > 0 then 90 else 270, 0)
    elseif c.state == "parking" or c.state == "leaving" then
      c.timer = c.timer + dt / 2.5
      local s = SLOTS[c.slot]
      local k = math.min(1, c.timer)
      local zFrom, zTo = l.z, s.z
      if c.state == "leaving" then zFrom, zTo = s.z, l.z end
      local x = c.x + l.dir * 4 * k
      c.obj.transform.position = Vector3(x, 0.04, zFrom + (zTo - zFrom) * (k * k * (3 - 2 * k)))
      if k >= 1 then
        c.x = x
        if c.state == "parking" then c.state = "parked"; c.timer = 30 + math.random() * 60
        else c.state = "drive"; slotUsed[c.slot] = nil; c.speed = 2 end
      end
    elseif c.state == "parked" then
      c.timer = c.timer - dt
      if c.timer <= 0 then c.state = "leaving"; c.timer = 0 end
    end
  end
  if bus then
    local leg = BUS_ROUTE[bus.leg]
    local l = LANES[leg.lane]
    if bus.state == "stopped" then
      bus.timer = bus.timer - dt
      if bus.timer <= 0 then bus.state = "drive"; busAt = 0 end
    else
      local d = (leg.stopX - bus.x) * l.dir
      local want = 7
      if bus.state == "drive" and d > 0 and d < 14 then want = math.max(0.5, d * 0.6) end
      if bus.state == "drive" and d > -0.5 and d <= 0.3 then
        bus.state = "stopped"; bus.timer = 7; busAt = bus.leg; bus.speed = 0
        if self.brakes then self.brakes.transform.position = bus.obj.transform.position; self.brakes:Play() end
      else
        local gap = math.min(stopLine(l, bus.x), blockedAhead(leg.lane, bus.x, l.dir, bus.obj, 30) - 8)
        if gap < 18 then want = math.min(want, math.max(0, gap) * 0.6) end
        if p and math.abs(p.z - l.z) < 2.4 and (p.x - bus.x) * l.dir > 0 and (p.x - bus.x) * l.dir < 12 then want = 0 end
        bus.speed = bus.speed + math.clamp(want - bus.speed, -6 * dt, 2 * dt)
        bus.x = bus.x + l.dir * bus.speed * dt
        if bus.state == "drive" and d < -1 then bus.state = "after" end
        if (l.dir > 0 and bus.x > l.x1) or (l.dir < 0 and bus.x < l.x0) then
          bus.leg = bus.leg % #BUS_ROUTE + 1
          local nl = LANES[BUS_ROUTE[bus.leg].lane]
          bus.x = if nl.dir > 0 then nl.x0 else nl.x1
          bus.state = "drive"
        end
      end
      local ll = LANES[BUS_ROUTE[bus.leg].lane]
      bus.obj.transform.position = Vector3(bus.x, 0.04, ll.z)
      bus.obj.transform:SetEulerAngles(0, if ll.dir > 0 then 90 else 270, 0)
    end
  end
end

function isBusAt(i) return busAt == i end
-- is a car (moving or stopped) within r of a point? Pedestrians wait at the crosswalk while one is
function carNear(x, z, r)
  for _, c in ipairs(cars) do
    if c.obj and go.IsAlive(c.obj) then local p = c.obj.transform.position; if (p.x - x) ^ 2 + (p.z - z) ^ 2 < r * r then return true end end
  end
  return false
end
function getCarCount() return #cars end
