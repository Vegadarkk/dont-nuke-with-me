-- LightCuller: point lights only cost frame time near Aaron. Street lamps stay under
-- DayNightCycle's control (on at night); this only switches off the ones far away.
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: City life: crowd, traffic, ambience
-- Inputs (inspector properties): radius (float), interval (float)
-- API (functions other scripts call): none
-- Events / hooks: none
-- Talks to: none
-- Config keys read: none
-- Session keys (SessionState): none
-- ──────────────────────────────────────────────────
properties = {
  radius = { type = float, default = 55.0 },
  interval = { type = float, default = 0.5 },
}

local street, interior = {}, {}
local player
local timer = 0

local function gather(tag, list)
  local n = go.GetGameObjectWithTagCount(tag)
  for i = 0, n - 1 do
    local o = go.GetGameObjectWithTagAt(tag, i)
    local l = o and o:GetComponent("Light")
    if l then table.insert(list, { light = l, pos = o.transform.position }) end
  end
end

function start()
  gather("StreetLight", street)
  gather("InteriorLight", interior)
end

function update()
  timer = timer - Time.deltaTime
  if timer > 0 then return end
  timer = self.interval
  if not go.IsAlive(player) then player = go.Find("Player"); if not player then return end end
  local p = player.transform.position
  local r2 = self.radius * self.radius
  for _, e in ipairs(street) do
    local dx, dz = e.pos.x - p.x, e.pos.z - p.z
    e.light.enabled = (dx * dx + dz * dz < r2) and e.light.intensity > 0.05
  end
  for _, e in ipairs(interior) do
    local dx, dz = e.pos.x - p.x, e.pos.z - p.z
    e.light.enabled = dx * dx + dz * dz < r2 * 0.6
  end
end
