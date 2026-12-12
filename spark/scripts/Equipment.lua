-- Equipment: Aaron's look in two layers. Clothes are cosmetic and live in the wardrobe
-- (state "wardrobe.owned", "outfit.<slot>"); equipment is gear from the bag with a durability
-- (state "equip.<slot>", "dur.<item>") that wears with use and breaks at 0. visualSpec() gives the
-- parts to draw (equipment over clothes) to the stand-in (AaronLook) and the preview doll.
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Character look & gear
-- Inputs (inspector properties): none
-- API (functions other scripts call): owned, owns, giveCloth, outfit, setOutfit, cycleOutfit, findCloth, worn,
--   isWorn, durability, equip, unequip, toggle, wear, repair, hideEquip, isHidden, version, visualSpec
-- Events / hooks: none
-- Talks to: GameConfig, Hud, Inventory, Localization, SessionState
-- Config keys read: none
-- Session keys (SessionState): armor, dur., equip., look.hideEquip, look.v, outfit., wardrobe.owned
-- ──────────────────────────────────────────────────
local state, inv, cfg, loc, hud
local SLOTS = { "legs", "feet", "coat", "torso", "hands", "face", "head" }   -- torso: the bulletproof vest
local OUTFIT = { "head", "top", "bottom", "shoes", "hair", "beard", "hairColor" }
local EQUIP_COLOR = { waders = "0.2,0.27,0.18", oilskin = "0.95,0.78,0.12", work_gloves = "0.55,0.42,0.2", gas_mask = "0.3,0.32,0.33", helmet = "0.3,0.34,0.24", vest = "0.12,0.14,0.2", rubber_boots = "0.12,0.25,0.14" }
local function L(k) return if loc then loc.t(k) else k end
local function bump() state.set("look.v", (tonumber(state.get("look.v") or 0) or 0) + 1) end
function awake() state = go:GetComponent("SessionState"); inv = go:GetComponent("Inventory"); cfg = go:GetComponent("GameConfig"); loc = go:GetComponent("Localization") end
function start() local h = go.transform:Find("Session UI/HUD"); hud = h and h.gameObject:GetComponent("Hud") end

-- clothes
function owned() return state.get("wardrobe.owned") or cfg.clothDefaultOwned() end
function owns(id) return string.find("," .. owned() .. ",", "," .. id .. ",", 1, true) ~= nil end
function giveCloth(id) if id ~= "" and not owns(id) then state.set("wardrobe.owned", owned() .. "," .. id); return true end; return false end
function outfit(slot) return state.get("outfit." .. slot) or cfg.clothDefault(slot) end
function setOutfit(slot, id) if owns(id) and cfg.clothSlot(id) == slot then state.set("outfit." .. slot, id); bump(); return true end; return false end
function cycleOutfit(slot)
  local ids = {}
  for id in string.gmatch(cfg.clothIds(slot), "[^,]+") do if owns(id) then table.insert(ids, id) end end
  local cur = outfit(slot)
  for i, id in ipairs(ids) do if id == cur then setOutfit(slot, ids[i % #ids + 1]); return outfit(slot) end end
  if #ids > 0 then setOutfit(slot, ids[1]) end
  return outfit(slot)
end
-- a random piece of clothing Aaron does not own yet (outing finds)
function findCloth()
  local pool = {}
  for _, slot in ipairs({ "head", "top", "bottom", "shoes" }) do for id in string.gmatch(cfg.clothIds(slot), "[^,]+") do if not owns(id) then table.insert(pool, id) end end end
  if #pool == 0 then return "" end
  local id = pool[math.random(1, #pool)]
  giveCloth(id)
  return id
end

-- equipment
function worn(slot) return state.get("equip." .. slot) or "" end
function isWorn(id) for _, s in ipairs(SLOTS) do if state.get("equip." .. s) == id then return true end end; return false end
function durability(id) return tonumber(state.get("dur." .. id) or 100) or 100 end
-- the armor bar (session "armor") is the worn vest's condition, 0 with no vest on
local function syncArmor()
  local a = if state.get("equip.torso") == "vest" then durability("vest") else 0
  if state.get("armor") ~= a then state.set("armor", a) end
end
function vestOn() return state.get("equip.torso") == "vest" end
function equip(id)
  local slot = cfg.equipSlot(id)
  if slot == "" or inv.count("aaron", id) <= 0 then return false end
  state.set("equip." .. slot, id)
  if state.get("dur." .. id) == nil then state.set("dur." .. id, 100) end
  bump(); syncArmor(); return true
end
function unequip(id) local slot = cfg.equipSlot(id); if slot ~= "" and state.get("equip." .. slot) == id then state.set("equip." .. slot, nil); bump(); syncArmor() end end
function toggle(id) if isWorn(id) then unequip(id); return false end; return equip(id) end
-- use wears worn gear down; at 0 it breaks and is gone
function wear(id, amount)
  if not isWorn(id) then return end
  local d = durability(id) - amount
  if d <= 0 then
    unequip(id); inv.remove("aaron", id, 1); state.set("dur." .. id, nil)
    if hud then hud.showSubtitle(string.format(L("eq.broke"), L("item." .. id)), 3) end
  else state.set("dur." .. id, d) end
  syncArmor()
end
function repair(id)
  if not cfg.repairable(id) or durability(id) >= 100 then return false end
  if not inv.remove("aaron", "repair_kit", 1) then return false end
  state.set("dur." .. id, math.min(100, durability(id) + 50))
  return true
end
function update()
  -- gear that left the bag (dropped, moved to a stash) is no longer worn
  for _, s in ipairs(SLOTS) do local id = state.get("equip." .. s); if id and inv.count("aaron", id) <= 0 then state.set("equip." .. s, nil); bump() end end
  syncArmor()
end
function hideEquip(on) state.set("look.hideEquip", on); bump() end
function isHidden() return state.get("look.hideEquip") == true end
function version() return tonumber(state.get("look.v") or 0) or 0 end

-- the parts to draw, equipment over clothes: "Part=variant:r,g,b;..."
function visualSpec()
  local out = {}
  local function add(n, v, col) table.insert(out, n .. "=" .. v .. ":" .. col) end
  local hide = isHidden()
  local function eq(slot) if hide then return "" end; return worn(slot) end
  local hc = cfg.clothColor(outfit("hairColor"))
  local helmet = eq("head") == "helmet"
  if not helmet and outfit("head") ~= "beanie" then add("Hair", outfit("hair"), hc) end
  if outfit("beard") ~= "shaved" and eq("face") ~= "gas_mask" then add("Beard", outfit("beard"), hc) end
  if helmet then add("Helmet", "-", EQUIP_COLOR.helmet)
  elseif outfit("head") == "cap" then add("Cap", "-", cfg.clothColor("cap")); add("Brim", "-", cfg.clothColor("cap"))
  elseif outfit("head") == "beanie" then add("Beanie", "-", cfg.clothColor("beanie")) end
  if eq("face") == "gas_mask" then add("Mask", "-", EQUIP_COLOR.gas_mask) end
  if eq("coat") == "oilskin" then add("Oilskin", "-", EQUIP_COLOR.oilskin); add("OilHood", "-", EQUIP_COLOR.oilskin)
  else
    local top = outfit("top")
    add("Top", top, cfg.clothColor(top))
    if top == "hoodie" then add("Hood", "-", cfg.clothColor(top)) elseif top == "canvas_jacket" then add("Collar", "-", "0.32,0.2,0.1") end
  end
  if eq("torso") == "vest" then add("Vest", "-", EQUIP_COLOR.vest) end   -- the worn vest: a dark shape over the top
  if eq("legs") == "waders" then add("Waders", "-", EQUIP_COLOR.waders)
  else
    add("Bottom", outfit("bottom"), cfg.clothColor(outfit("bottom")))
    local shoeCol = if eq("feet") == "rubber_boots" then EQUIP_COLOR.rubber_boots else cfg.clothColor(outfit("shoes"))
    add("ShoeL", "-", shoeCol); add("ShoeR", "-", shoeCol)
  end
  if eq("hands") == "work_gloves" then add("GloveL", "-", EQUIP_COLOR.work_gloves); add("GloveR", "-", EQUIP_COLOR.work_gloves) end
  return table.concat(out, ";")
end
