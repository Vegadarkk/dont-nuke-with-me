-- NpcWallAudit: debug check for the "NPC inside a facade" bug. While enabled it samples every street NPC
-- (CrowdPersuasion walkers and police, CrowdManager agents) four times a second and tests a body capsule
-- (0.6-1.5 m above the feet, radius 0.3 m) against colliders that belong to a building (anything under an
-- object with CutawayBuilding). Each overlap is logged once per NPC/collider pair and counted.
properties = {
  enabledAtStart = { type = bool, default = false },
}
local on = false
local t = 0
local samples, overlapSamples = 0, 0
local pairs_ = {}
local pairCount = 0
local lastReport = ""
local function buildingOf(tr)
  local p = tr
  for _ = 1, 10 do
    if not p then return nil end
    local g = p.gameObject
    if not g then return nil end
    if g:GetComponent("CutawayBuilding") then return g.name end
    p = p.parent
  end
  return nil
end
function start() on = self.enabledAtStart end
function setOn(v) on = v; if v then samples, overlapSamples, pairCount, pairs_ = 0, 0, 0, {} end end
function isOn() return on end
function getSamples() return samples end
function getOverlapSamples() return overlapSamples end
function getPairCount() return pairCount end
function getReport() return lastReport end
local function npcs()
  local list = {}
  local s = go.Find("GameSession_Live")
  local cp = go:GetComponent("CrowdPersuasion") or (s and s:GetComponent("CrowdPersuasion"))
  if cp then for _, o in ipairs(cp.npcObjects()) do table.insert(list, o) end end
  local cm = go:GetComponent("CrowdManager") or (s and s:GetComponent("CrowdManager"))
  if cm and cm.enabled then for i = 1, cm.getCount() do local o = cm.agentObj(i); if o and go.IsAlive(o) and o.activeInHierarchy then table.insert(list, o) end end end
  return list
end
function update()
  if not on then return end
  t -= Time.deltaTime
  if t > 0 then return end
  t = 0.25
  for _, o in ipairs(npcs()) do
    local p = o.transform.position
    samples += 1
    local hits = Physics.OverlapCapsule(p + Vector3(0, 0.6, 0), p + Vector3(0, 1.5, 0), 0.3)
    local bad = false
    for _, c in ipairs(hits) do
      if c and c.transform and not c.isTrigger and c.gameObject ~= o and not c.transform:IsChildOf(o.transform) then
        local b = buildingOf(c.transform)
        if b then
          bad = true
          local key = o.name .. "|" .. c.gameObject.name .. "|" .. b
          if not pairs_[key] then
            pairs_[key] = true; pairCount += 1
            lastReport = string.format("%s inside %s / %s at %.1f, %.1f", o.name, b, c.gameObject.name, p.x, p.z)
            Debug.LogWarning("NPC wall audit: " .. lastReport)
          end
        end
      end
    end
    if bad then overlapSamples += 1 end
  end
end
