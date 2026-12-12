-- StoreManager: what each store has left. Survival goods run out as the week's panic grows
-- (shortage levels from TensionManager); prices creep up; on Sept 20 the FreshWay is looted
-- (take for free, bad karma). The pharmacy fills Diana's prescription 14 doses at a time and
-- restocks 3 days later.
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Inventory & economy
-- Inputs (inspector properties): none
-- API (functions other scripts call): refillsLeft, hasPrescription, stock, price, isLooting, buy, reset, isRushItem,
--   sellsRush, rushProgress, rushActive, rushSoldOut, rushHoursLeft, rushLeft, queueUp, lastArgued
-- Events / hooks: none
-- Talks to: GameConfig, Inventory, KarmaManager, MoneyManager, SessionState, StealthManager, TensionManager,
--   TimeManager
-- Config keys read: lootKarma, priceGougePerPanic, rxDosesPerFill, rxRefills, rxRestockDays, tune("gasRush")
-- Session keys (SessionState): rx.refills
-- ──────────────────────────────────────────────────
local cfg, ten, tm, money, inv, karma
local bought = {}      -- [store][item] = units bought (or looted)
local lastRxFill = -9999
local state
local function rxItem(id) return id == "inhaler" or id == "rescue_inhaler" end
-- refills left on Diana's prescription (a doctor visit renews it)
function refillsLeft() return tonumber(state and state.get("rx.refills") or cfg.num("rxRefills")) or 2 end
function hasPrescription() return inv.count("aaron", "prescription") + inv.count("home", "prescription") > 0 end

function awake()
  cfg = go:GetComponent("GameConfig"); ten = go:GetComponent("TensionManager"); tm = go:GetComponent("TimeManager")
  money = go:GetComponent("MoneyManager"); inv = go:GetComponent("Inventory"); karma = go:GetComponent("KarmaManager")
  state = go:GetComponent("SessionState")
end

local function base(storeId, id)
  for entry in string.gmatch(cfg.storeItems(storeId), "[^,]+") do
    local i, n = string.match(entry, "([^:]+):(%d+)")
    if i == id then return tonumber(n) end
  end
  return 0
end

-- ── the stove rush after the residential gas cut (GameConfig tune("gasRush")) ──
local RUSH: any = nil
local argued = false
local function rushCfg()
  if RUSH == nil then RUSH = (cfg and cfg.tune("gasRush")) or false end
  return RUSH
end
function isRushItem(id) local r = rushCfg(); return r ~= false and r.items[id] == true end
function sellsRush(storeId)
  for entry in string.gmatch(cfg.storeItems(storeId), "[^,]+") do
    if isRushItem((string.match(entry, "([^:]+):"))) then return true end
  end
  return false
end
-- nil before the gas cut and for back rooms; else 0 (the store's rush has not started) .. 1 (its shelves are bare)
function rushProgress(storeId)
  local r = rushCfg()
  if not r or not ten or not ten.isGasCut() or string.sub(storeId, -5) == "_back" then return nil end
  local w = r.stores[storeId]
  if not w then return 1 end   -- a small shop is emptied at once
  return math.clamp((ten.hoursIntoCutDay() - w.from) / w.hours, 0, 1)
end
function rushActive(storeId)
  local pr = rushProgress(storeId)
  local r = rushCfg()
  local w = r and r.stores[storeId]
  return pr ~= nil and pr < 1 and w ~= nil and ten.hoursIntoCutDay() >= w.from and sellsRush(storeId)
end
function rushSoldOut(storeId) local pr = rushProgress(storeId); return pr ~= nil and pr >= 1 and sellsRush(storeId) end
function rushHoursLeft(storeId)
  local pr = rushProgress(storeId)
  local r = rushCfg()
  local w = r and r.stores[storeId]
  if pr == nil or not w then return 0 end
  return (1 - pr) * w.hours
end

function stock(storeId, id)
  local b = base(storeId, id)
  local lvl = if ten then ten.getShortageLevel() else 0
  -- rush items keep full shelves until the gas cut, then empty with the store's rush (back rooms: the old rule)
  local rush = isRushItem(id) and string.sub(storeId, -5) ~= "_back"
  if cfg.isSurvival(id) and not rush then b = math.floor(b * cfg.avail(lvl)) end
  -- days 6-7 (Sept 20-21): the pharmacy shelves are bare
  if storeId == "pharmacy" and tm.getDaysElapsed() >= 5 then return 0 end
  if storeId == "pharmacy" and id == "inhaler" then
    -- one fill of 14 doses, then a restock 3 days later
    local days = (tm.getElapsedMinutes() - lastRxFill) / 1440
    if days < cfg.num("rxRestockDays") then return 0 end
    return cfg.num("rxDosesPerFill")
  end
  local s = b - ((bought[storeId] and bought[storeId][id]) or 0)
  if rush then local pr = rushProgress(storeId); if pr then s = math.floor(math.max(0, s) * (1 - pr)) end end
  if ten and ten.isLooting() and (storeId == "freshway" or storeId == "supermarket") then s = math.floor(s * 0.35) end
  return math.max(0, s)
end

-- units of rush items left on a store's shelves
function rushLeft(storeId)
  local n = 0
  for entry in string.gmatch(cfg.storeItems(storeId), "[^,]+") do
    local i = string.match(entry, "([^:]+):")
    if isRushItem(i) then n += stock(storeId, i) end
  end
  return n
end
-- Aaron joins the line of a store in its rush: game minutes spent (0 = no rush), more when an argument breaks out
function queueUp(storeId)
  argued = false
  if not rushActive(storeId) then return 0 end
  local r = rushCfg()
  local wait = r.queueMinutes
  if math.random() < r.argueChance then argued = true; wait += r.argueMinutes end
  tm.skipMinutes(wait)
  return wait
end
function lastArgued() return argued end

-- storeId is optional: with it, rush items cost more from the gas cut on (x priceStart, up to x priceEnd as the store empties)
function price(id, storeId)
  local p = cfg.item(id, "price") or 0
  local panic = if ten then ten.getPanic() else 0
  local m = 1
  if storeId and isRushItem(id) then
    local pr = rushProgress(storeId)
    if pr then local r = rushCfg(); m = r.priceStart + (r.priceEnd - r.priceStart) * pr end
  end
  return math.floor(p * (1 + panic * cfg.num("priceGougePerPanic")) * m * 100 + 0.5) / 100
end

function isLooting(storeId)
  if string.sub(storeId, -5) == "_back" then return true end   -- a back room broken into
  return ten ~= nil and ten.isLooting() and (storeId == "freshway" or storeId == "supermarket" or storeId == "smoke_shop")
end

-- buys (or loots) n units into container; returns "ok", "stock", "money", "space"
function buy(storeId, id, n, container)
  -- the locksmith will not sell a pick gun once the city panics
  if storeId == "locksmith" and tm.getDaysElapsed() >= ((cfg.tune("locks") or {}).sellUntilDay or 5) then return "refused" end
  if storeId == "pharmacy" and tm.getDaysElapsed() >= 5 then return "empty" end
  -- prescription medicine: the pharmacist wants the paper, and refills are limited
  if storeId == "pharmacy" and rxItem(id) then
    if not hasPrescription() then return "rx" end
    if id == "inhaler" and refillsLeft() <= 0 then return "refills" end
  end
  if stock(storeId, id) < n then return "stock" end
  if not inv.canFit(container, id, n) then return "space" end
  local loot = isLooting(storeId)
  local cost = price(id, storeId) * n
  if not loot then
    if money.getBalance() < cost then return "money" end
    money.spend(cost)
  elseif karma then
    karma.AddKarma(cfg.num("lootKarma") * n, "looted " .. id, false)
    local stealth = go:GetComponent("StealthManager")
    local p = go.Find("Player")
    if stealth and p then stealth.emitNoise(p.transform.position, 6 + 2 * n, false) end
  end
  bought[storeId] = bought[storeId] or {}
  bought[storeId][id] = (bought[storeId][id] or 0) + n
  if storeId == "pharmacy" and id == "inhaler" then lastRxFill = tm.getElapsedMinutes(); if state then state.set("rx.refills", refillsLeft() - 1) end end
  inv.add(container, id, n)
  if id == "pickgun" and state then state.set("tool.pickgun", true) end   -- the tool works from the bag
  return "ok"
end
function reset() bought = {}; lastRxFill = -9999 end
