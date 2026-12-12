-- CutawayBuilding: keeps Aaron visible. When he is inside, the roof, the camera-side walls
-- (FrontWalls) and the floors above him stop drawing; when the building stands between the
-- camera and Aaron (CutawayController reports it), everything above ground level stops drawing.
-- Only renderers are switched, so walls keep their colliders.
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Player control & cameras
-- Inputs (inspector properties): sizeX (float), sizeY (float), sizeZ (float), centerX (float),
--   centerY (float), centerZ (float), levelHeight (float), enterable (bool), streamOutdoor (bool)
-- API (functions other scripts call): getCenter, getRadius, setOccluding, tick, streamsOutdoor,
--   isPlayerInside
-- Events / hooks: none
-- Talks to: none
-- Config keys read: none
-- Session keys (SessionState): none
-- ──────────────────────────────────────────────────
properties = {
  sizeX = { type = float, default = 12.0 },
  sizeY = { type = float, default = 12.0 },
  sizeZ = { type = float, default = 12.0 },
  centerX = { type = float, default = 0.0 },
  centerY = { type = float, default = 6.0 },
  centerZ = { type = float, default = 6.0 },
  levelHeight = { type = float, default = 4.0 },
  enterable = { type = bool, default = true },
  streamOutdoor = { type = bool, default = true },  -- hide the outdoor city while Aaron is inside
}

local player
local roofR, frontR = {}, {}
local levels = {}
local upperR = {}
local state = ""
local occludedUntil = 0
local timer = 0

local function collect(t, list)
  local o = t.gameObject
  local mr = o:GetComponent("MeshRenderer")
  if mr and mr.enabled then table.insert(list, mr) end   -- merged-away originals stay off
  local wt = o:GetComponent("WorldText")
  if wt and not mr then table.insert(list, { textObj = o, transform = t }) end
  for i = 0, t.childCount - 1 do collect(t:GetChild(i), list) end
end

local function show(list, on)
  for _, r in ipairs(list) do
    if r.textObj then r.textObj:SetActive(on) else r.enabled = on end
  end
end

function start()
  player = go.Find("Player")
  local t = go.transform
  local r = t:Find("Roof"); if r then collect(r, roofR) end
  local f = t:Find("FrontWalls"); if f then collect(f, frontR) end
  for k = 1, 4 do
    local l = t:Find("Level" .. k)
    if l then local list = {}; collect(l, list); table.insert(levels, { k = k, list = list }) end
  end
  local all = {}
  collect(t, all)
  local baseY = t.position.y
  for _, rr in ipairs(all) do
    if rr.transform.position.y - baseY > 1.2 then table.insert(upperR, rr) end
  end
end

function getCenter()
  return go.transform:TransformPoint(Vector3(self.centerX, self.centerY, self.centerZ))
end

function getRadius()
  return math.max(self.sizeX, self.sizeZ) * 0.5
end

function setOccluding()
  occludedUntil = Time.time + 0.35
end

local function apply(key, ly)
  show(upperR, true)
  show(roofR, true); show(frontR, true)
  for _, lv in ipairs(levels) do show(lv.list, true) end
  if key == "normal" then return end
  if key == "occluded" then
    show(upperR, false)
    return
  end
  show(roofR, false); show(frontR, false)
  for _, lv in ipairs(levels) do show(lv.list, ly + 1.2 >= lv.k * self.levelHeight) end
end

-- CutawayController calls this about ten times a second for nearby buildings
function tick()
  if not go.IsAlive(player) then player = go.Find("Player"); if not player then return end end
  local lp = go.transform:InverseTransformPoint(player.transform.position)
  local inside = self.enterable
    and math.abs(lp.x - self.centerX) < self.sizeX * 0.5
    and math.abs(lp.z - self.centerZ) < self.sizeZ * 0.5
    and lp.y > self.centerY - self.sizeY * 0.5 and lp.y < self.centerY + self.sizeY * 0.5
  local key
  if inside then
    key = "in" .. tostring(math.floor((lp.y + 1.2) / self.levelHeight))
  elseif Time.time < occludedUntil then
    key = "occluded"
  else
    key = "normal"
  end
  if key ~= state then
    state = key
    apply(key, lp.y)
  end
  return state
end

-- is a world point inside this building's box (used to keep NPCs/props that stand inside it)
function contains(p)
  local lp = go.transform:InverseTransformPoint(p)
  return math.abs(lp.x - self.centerX) < self.sizeX * 0.5 and math.abs(lp.z - self.centerZ) < self.sizeZ * 0.5
end
function streamsOutdoor() return self.enterable and self.streamOutdoor end

function isPlayerInside() return string.sub(state, 1, 2) == "in" end
