-- FloorCutaway: a multi-storey building seen from the isometric camera. Floors above the one Aaron
-- stands on stop drawing (renderers, texts and lights off; colliders stay), so he is never hidden.
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Player control & cameras
-- Inputs (inspector properties): level1 (GameObject), level2 (GameObject), floorHeight (Float), baseY (Float)
-- API (functions other scripts call): getFloor
-- Events / hooks: none
-- Talks to: none
-- Config keys read: none
-- Session keys (SessionState): none
-- ──────────────────────────────────────────────────
properties = {
  level1 = { type = GameObject },
  level2 = { type = GameObject },
  floorHeight = { type = Float, default = 3.5 },
  baseY = { type = Float, default = 0 },
}
local levels = {}
local player
local current = -1
local timer = 0

local function collect(t, list)
  local o = t.gameObject
  local mr = o:GetComponent("MeshRenderer")
  if mr then table.insert(list, { r = mr }) end
  local lt = o:GetComponent("Light")
  if lt then table.insert(list, { r = lt }) end
  if o:GetComponent("WorldText") and not mr then table.insert(list, { o = o }) end
  for i = 0, t.childCount - 1 do collect(t:GetChild(i), list) end
end
local function show(list, on)
  for _, e in ipairs(list) do if e.o then e.o:SetActive(on) else e.r.enabled = on end end
end

function start()
  for k, g in ipairs({ self.level1, self.level2 }) do
    local list = {}
    if g then collect(g.transform, list) end
    levels[k] = list
  end
end

function update()
  timer = timer - Time.deltaTime
  if timer > 0 then return end
  timer = 0.2
  if not go.IsAlive(player) then player = go.Find("Player"); if not player then return end end
  local f = math.floor((player.transform.position.y - self.baseY + 0.8) / self.floorHeight)
  if f == current then return end
  current = f
  for k, list in ipairs(levels) do show(list, k <= f) end
end
function getFloor() return current end
