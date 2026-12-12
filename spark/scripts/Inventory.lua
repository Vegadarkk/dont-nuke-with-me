-- Inventory: items held in containers: "aaron" (carried, weight/volume limited), "trunk"
-- (Aaron's pickup), "home" (apartment storage) and "shelter". Uses GameConfig for sizes.
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Inventory & economy
-- Inputs (inspector properties): none
-- API (functions other scripts call): count, weight, volume, maxWeight, maxVolume, canFit, add, remove, move,
--   list, total, setCarAvailable, addTrunkBonus, hasCar, reset
-- Events / hooks: none
-- Talks to: GameConfig
-- Config keys read: carryVolume, carryWeight, trunkVolume, trunkWeight
-- Session keys (SessionState): none
-- ──────────────────────────────────────────────────
local cfg
local C = { aaron = {}, trunk = {}, home = {}, shelter = {} }
local carAvailable = true
local trunkBonus = 0
-- "trunk" is the trunk of the vehicle Aaron uses now; the others are kept per vehicle id
local activeTrunk, trunkW, trunkV = "aaron_car", 0, 0
local storedTrunks = {}

function awake() cfg = go:GetComponent("GameConfig") end

local function limits(c)
  if c == "aaron" then return cfg.num("carryWeight"), cfg.num("carryVolume") end
  if c == "trunk" then
    if trunkW > 0 then return trunkW, trunkV end
    return cfg.num("trunkWeight") + trunkBonus, cfg.num("trunkVolume") + trunkBonus
  end
  return 100000, 100000
end

function count(c, id) return (C[c] and C[c][id]) or 0 end
function weight(c)
  local w = 0
  for id, n in pairs(C[c] or {}) do w = w + (cfg.item(id, "w") or 0) * n end
  return w
end
function volume(c)
  local v = 0
  for id, n in pairs(C[c] or {}) do v = v + (cfg.item(id, "v") or 0) * n end
  return v
end
function maxWeight(c) local w = limits(c); return w end
function maxVolume(c) local _, v = limits(c); return v end
function canFit(c, id, n)
  if c == "trunk" and not carAvailable and activeTrunk == "aaron_car" then return false end
  local mw, mv = limits(c)
  return weight(c) + (cfg.item(id, "w") or 0) * n <= mw + 0.001 and volume(c) + (cfg.item(id, "v") or 0) * n <= mv + 0.001
end
function add(c, id, n)
  if not C[c] then return false end
  C[c][id] = (C[c][id] or 0) + n
  if C[c][id] <= 0 then C[c][id] = nil end
  return true
end
function remove(c, id, n)
  local have = count(c, id)
  if have < n then return false end
  add(c, id, -n)
  return true
end
function move(from, to, id, n)
  if count(from, id) < n or not canFit(to, id, n) then return false end
  add(from, id, -n); add(to, id, n)
  return true
end
-- comma-separated "id:count" list of a container, sorted by id
function list(c)
  local out = {}
  for id, n in pairs(C[c] or {}) do table.insert(out, id .. ":" .. n) end
  table.sort(out)
  return table.concat(out, ",")
end
function total(field)
  local t = 0
  for _, c in pairs(C) do for id, n in pairs(c) do t = t + (cfg.item(id, field) or 0) * n end end
  return t
end
function setCarAvailable(b) carAvailable = b end
function addTrunkBonus(v) trunkBonus = trunkBonus + v end
function hasCar() return carAvailable end
-- switch "trunk" to vehicle id (w, v = its trunk kg / L; 0 = the config trunk of Aaron's car)
function useTrunk(id, w, v)
  if id ~= activeTrunk then
    storedTrunks[activeTrunk] = C.trunk
    C.trunk = storedTrunks[id] or {}
    storedTrunks[id] = nil
    activeTrunk = id
  end
  trunkW, trunkV = w or 0, v or 0
end
function getActiveTrunk() return activeTrunk end
function reset() C = { aaron = {}, trunk = {}, home = {}, shelter = {} }; carAvailable = true; activeTrunk, trunkW, trunkV = "aaron_car", 0, 0; storedTrunks = {} end
