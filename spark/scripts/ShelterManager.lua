-- ShelterManager: the five shelter options, their requirements and protection, the group that
-- goes in (Aaron + everyone convinced, + Ray in his bunker) and the move of supplies inside.
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Shelter choice & move-in
-- Inputs (inspector properties): none
-- API (functions other scripts call): list, cap, pf, isCold, hasRay, requirement, available, canDig, dig,
--   isDug, forceDug, forceSealed, choose, getChosen, groupSize, admitted, moveSupplies, seal, isSealed,
--   sealLate, reset
-- Events / hooks: none
-- Talks to: ClueManager, Inventory, PersuasionManager, TimeManager
-- Config keys read: none
-- Session keys (SessionState): none
-- ──────────────────────────────────────────────────
local SHELTERS = {
  ray_bunker    = { cap = 6,  pf = 1000, needs = "clue:ray_met", ray = true },
  basement      = { cap = 8,  pf = 40,   needs = "person:hannah" },   -- Hannah's house
  garden_bunker = { cap = 6,  pf = 200,  needs = "dug" },
  cave          = { cap = 10, pf = 400,  needs = "car", cold = true },
  valve_vault   = { cap = 12, pf = 1000, needs = "clue:bunker_location" },
}
local ORDER = { "ray_bunker", "basement", "garden_bunker", "cave", "valve_vault" }
local chosen = ""
local sealed = false
local dug = false
local clues, pers, inv, tm

function awake()
  clues = go:GetComponent("ClueManager"); pers = go:GetComponent("PersuasionManager"); inv = go:GetComponent("Inventory"); tm = go:GetComponent("TimeManager")
end
function list() return table.concat(ORDER, ",") end
function cap(id) return SHELTERS[id] and SHELTERS[id].cap or 0 end
function pf(id)
  local base = SHELTERS[id] and SHELTERS[id].pf or 1
  if id == "basement" then
    local st0, cfg0 = go:GetComponent("SessionState"), go:GetComponent("GameConfig")
    local n = 0
    for i = 1, 3 do if st0 and st0.get("hh.well." .. i) == "1" then n += 1 end end
    base += n * ((cfg0 and cfg0.num("wellSealPF")) or 10)
  end
  return base
end
function isCold(id) return SHELTERS[id] ~= nil and SHELTERS[id].cold == true end
function hasRay(id) return SHELTERS[id] ~= nil and SHELTERS[id].ray == true end
function requirement(id) return SHELTERS[id] and SHELTERS[id].needs or "" end
function available(id)
  local n = requirement(id)
  if n == "dug" then return dug end
  if n == "car" then return inv.hasCar() end
  local kind, what = string.match(n, "([^:]+):(.+)")
  if kind == "clue" then return clues.has(what) end
  if kind == "person" then return pers.attitude(what) == "convinced" end
  return true
end
function canDig()
  return inv.count("home", "shovel") + inv.count("aaron", "shovel") + inv.count("trunk", "shovel") > 0
    and inv.count("home", "lumber") + inv.count("trunk", "lumber") >= 3
    and inv.count("home", "plastic_tape") + inv.count("trunk", "plastic_tape") + inv.count("aaron", "plastic_tape") > 0
end
function dig()
  if dug or not canDig() then return false end
  for i = 1, 3 do if not inv.remove("home", "lumber", 1) then inv.remove("trunk", "lumber", 1) end end
  tm.skipMinutes(16 * 60)
  dug = true
  return true
end
function isDug() return dug end
function forceDug() dug = true end
function forceSealed() sealed = true end
function choose(id) if available(id) then chosen = id; return true end; return false end
function getChosen() return chosen end
function groupSize()
  local n = 1 + pers.convincedPeople()
  if chosen ~= "" and hasRay(chosen) then n = n + 1 end
  return n
end
function admitted() return math.min(groupSize(), cap(chosen)) end
-- carried items, the trunk (if there is still a car) and the apartment storage go inside
function moveSupplies()
  for _, c in ipairs({ "aaron", "trunk", "home" }) do
    if c ~= "trunk" or inv.hasCar() then
      for entry in string.gmatch(inv.list(c), "[^,]+") do
        local id, n = string.match(entry, "([^:]+):(%d+)")
        if id then inv.remove(c, id, tonumber(n)); inv.add("shelter", id, tonumber(n)) end
      end
    end
  end
  if chosen == "ray_bunker" then
    -- Ray's own stock
    inv.add("shelter", "water_jug", 6); inv.add("shelter", "canned_case", 6); inv.add("shelter", "rice_bag", 1)
  end
end
function seal() if chosen == "" then return false end; moveSupplies(); sealed = true; return true end
function isSealed() return sealed end
-- reaching a shelter after the strike (from the sewers): only Aaron's bag comes in
function sealLate(id)
  if not choose(id) then return false end
  local inv = go:GetComponent("Inventory")
  for entry in string.gmatch(inv.list("aaron"), "[^,]+") do
    local it, n = string.match(entry, "([^:]+):(%d+)")
    if it then inv.move("aaron", "shelter", it, tonumber(n)) end
  end
  sealed = true
  return true
end
function reset() chosen = ""; sealed = false; dug = false end
