-- BarterUI: trade surplus with survivors on the list panel. Each trader has stock, needs (item
-- categories it values double) and greed. Pick items on your side and theirs (click adds one,
-- Q/← removes one), switch sides with the second button, then propose: the deal goes through
-- when what you give is worth at least what you take x greed. Values = base price, more for what
-- they need and as the week's panic grows.
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Inventory & economy
-- Inputs (inspector properties): none
-- API (functions other scripts call): open
-- Events / hooks: none
-- Talks to: FactionManager, GameConfig, Hud, Inventory, ListPanel, Localization, ShelterSim, TensionManager
-- Config keys read: none
-- Session keys (SessionState): none
-- ──────────────────────────────────────────────────
local TRADERS = {
  harbor = { stock = { fustella = 6, water_pack = 3, batteries = 2, ammo = 2, flashlight = 1 }, needs = { meds = true, power = true, barter = true }, greed = 1.15 },
  -- shelter traders deal in stock units: water (20 L), food, fuel, hygiene (person-days), meds, inhaler doses
  refugee = { faction = "community", stock = { food = 6, hygiene = 8, fuel = 2 }, needs = { water = true, meds = true }, greed = 1.2, shelter = true },
  radio   = { faction = "community", stock = { water = 8, fuel = 4, meds = 3, inhaler = 4 }, needs = { food = true, power = true }, greed = 1.3, shelter = true },
  bikers  = { faction = "bikers", stock = { alcohol = 6, ethanol = 4, ammo = 3, smoke = 4 }, needs = { food = true, meds = true }, greed = 1.2, shelter = true },
  vet    = { stock = { first_aid = 2, painkillers = 4, n95 = 2, chlorine_tabs = 3 }, needs = { food = true, water = true }, greed = 1.25 },
}
local lp, loc, inv, cfg, ten
local sim = nil   -- set when trading from the shelter
local function fmult(t) local s = go.Find("GameSession_Live"); local f = s and s:GetComponent("FactionManager"); return if f then f.priceMult(t.faction or "community") else 1 end
local function refuses(t) local s = go.Find("GameSession_Live"); local f = s and s:GetComponent("FactionManager"); return f ~= nil and f.refusesTrade(t.faction or "community") end
local UNITVAL = { alcohol = 10, ethanol = 14, ammo = 12,  water = 6, food = 6, meds = 9, inhaler = 4, fuel = 7, hygiene = 2, power = 3 }
local who = ""
local side = "mine"
local give, take = {}, {}
local stock = {}
local stocks = {}   -- per trader, so trades are remembered
local msg = ""

local function L(k) return if loc then loc.t(k) else k end
-- After the strike a pack of cigarettes is the reference currency: every value is shown in packs. One pack is worth
-- packUnits on the shelter's stock scale (GameConfig tune("barter")) and its shop price on the item scale; cigarettes
-- themselves always go at face value, 1 pack, with any trader. Before the strike prices stay in dollars.
local tmB: any = nil
local packUnits = 5
local function struck()
  if sim ~= nil then return true end
  if tmB == nil then local s0 = go.Find("GameSession_Live"); tmB = s0 and s0:GetComponent("TimeManager") or false end
  return tmB ~= false and tmB.getStrikeMinutesLeft() <= 0
end
local function packValue() return if sim then packUnits else math.max(1, cfg.item("cigarettes", "price") or 9) end
local function isPack(id) return id == "cigarettes" or id == "smoke" end
local function name(id) if sim then return L("bt.res." .. id) end; local k = "item." .. id; if loc and loc.has(k) then return loc.t(k) end; return cfg.item(id) or id end
local function value(id)
  if isPack(id) and struck() then return packValue() end
  local t = TRADERS[who]
  local v = if sim then (UNITVAL[id] or 3) else (cfg.item(id, "price") or 1)
  if v <= 0 then v = 3 end
  if t and (t.needs[if sim then id else (cfg.item(id, "cat") or "")]) then v = v * 2 end
  if ten and not sim and cfg.isSurvival(id) then v = v * (1 + ten.getPanic() / 100) end
  return v
end
local function mine()
  local out = {}
  for e in string.gmatch(if sim then sim.tradeList() else inv.list("aaron"), "[^,]+") do local id, n = string.match(e, "([^:]+):(%d+)"); if id then table.insert(out, { id = id, n = tonumber(n) or 0 }) end end
  return out
end
local function theirs()
  local out = {}
  for id, n in pairs(stock) do if n > 0 then table.insert(out, { id = id, n = n }) end end
  table.sort(out, function(a, b) return a.id < b.id end)
  return out
end
local function total(sel) local t = 0; for id, n in pairs(sel) do t += value(id) * n end; return t end
-- a value as the player reads it: packs after the strike (one decimal), dollars before
local function priceText(v) return if struck() then string.format(L("bt.packs"), v / packValue()) else string.format("%d $", math.floor(v)) end
local function infoText()
  local want = total(take) * TRADERS[who].greed * fmult(TRADERS[who])
  if struck() then return string.format(L("bt.infoPacks"), math.floor(total(give) / packValue() * 10) / 10, math.ceil(want / packValue() * 10) / 10) end
  return string.format(L("bt.info"), math.floor(total(give)), math.floor(want))
end
function rowPrice(id) return priceText(value(id)) end
function rowPacks(id) return value(id) / packValue() end
function infoLine() return infoText() end
function pricesInPacks() return struck() end

local function refresh()
  local list = if side == "mine" then mine() else theirs()
  local sel = if side == "mine" then give else take
  lp.setSubtitle(L(if side == "mine" then "bt.mine" else "bt.theirs") .. (if struck() then "  ·  " .. L("bt.ref") else ""))
  for i = 1, 10 do
    local e = list[i]
    if e then lp.setRow(i, name(e.id) .. "  (x" .. e.n .. ")", priceText(value(e.id)) .. (if (sel[e.id] or 0) > 0 then "  ·  " .. L("bt.sel") .. " " .. sel[e.id] else ""))
    else lp.hideRowsFrom(i); break end
  end
  if #list == 0 then lp.setRow(1, L("inv.empty"), ""); lp.hideRowsFrom(2) end
  lp.setInfo(infoText() .. (if msg ~= "" then "\n" .. msg else ""))
  lp.setButton(1, L("bt.deal")); lp.setButton(2, L(if side == "mine" then "bt.toTheirs" else "bt.toMine")); lp.setButton(3, L("shop.clear")); lp.setButton(4, L("shop.close"))
end

function open(traderId, title)
  if not TRADERS[traderId] then return end
  if refuses(TRADERS[traderId]) then local s = go.Find("GameSession_Live"); local h = s and s.transform:Find("Session UI/HUD"); local hd = h and h.gameObject:GetComponent("Hud"); if hd then hd.showSubtitle(L("fac.refuse"), 3) end; return end
  sim = nil
  if TRADERS[traderId].shelter then local o = go.Find("Shelter Controller"); sim = o and o:GetComponent("ShelterSim") end
  who = traderId; side = "mine"; give, take = {}, {}; msg = ""
  if not stocks[traderId] then
    stocks[traderId] = {}
    for id, n in pairs(TRADERS[traderId].stock) do stocks[traderId][id] = n end
  end
  stock = stocks[traderId]
  lp.open("barter", title)
  refresh()
end

function start()
  local s = go.Find("GameSession_Live")
  if s then loc = s:GetComponent("Localization"); inv = s:GetComponent("Inventory"); cfg = s:GetComponent("GameConfig"); ten = s:GetComponent("TensionManager") end
  lp = go:GetComponent("ListPanel")
  local tb = cfg and cfg.tune("barter")
  if tb and tb.packUnits then packUnits = tb.packUnits end
end

-- concludes the trade on the table: "pick" (nothing asked for) | "no" (not enough offered) | "fake" (cheated) | "ok"
function deal()
  if next(take) == nil then msg = L("bt.pick"); return "pick" end
  if total(give) < total(take) * TRADERS[who].greed * fmult(TRADERS[who]) then msg = L("bt.no"); return "no" end
  for id, n in pairs(give) do if sim then sim.tradeApply(id, -n) else inv.remove("aaron", id, n) end; stock[id] = (stock[id] or 0) + n end
  local fake = sim ~= nil and sim.trust(TRADERS[who].faction) < 0.3 and math.random() < 0.25
  if sim and total(give) > total(take) * 1.5 then sim.addService(1) end
  for id, n in pairs(take) do if sim then if not fake then sim.tradeApply(id, n) end else inv.add("aaron", id, n) end; stock[id] = (stock[id] or 0) - n end
  give, take = {}, {}
  if fake then msg = L("bt.fake"); return "fake" end
  msg = L("bt.ok")
  -- a deal with the radio contact keeps those survivors supplied: they count as lives saved in the debrief
  if who == "radio" then local s0 = go.Find("GameSession_Live"); local st0 = s0 and s0:GetComponent("SessionState"); if st0 then st0.set("saved.radio", true) end end
  return "ok"
end
-- tests: put n units on the table ("give" = from Aaron's side, "take" = from the trader's)
function debugPick(sideName, id, n) if sideName == "give" then give[id] = n else take[id] = n end end

function update()
  if not lp or lp.getOwner() ~= "barter" then return end
  local e = lp.consumeEvent()
  while e ~= "" do
    if e == "close" or e == "btn:4" then lp.close(); return end
    local list = if side == "mine" then mine() else theirs()
    local sel = if side == "mine" then give else take
    local idx = lp.getSelected()
    if string.sub(e, 1, 4) == "row:" then idx = tonumber(string.sub(e, 5)) or 1 end
    if e == "up" then lp.setSelected(math.max(1, idx - 1)) elseif e == "down" then lp.setSelected(math.min(math.max(1, #list), idx + 1)) end
    local it = list[idx]
    if (string.sub(e, 1, 4) == "row:" or e == "inc") and it then sel[it.id] = math.min((sel[it.id] or 0) + 1, it.n) end
    if e == "dec" and it and (sel[it.id] or 0) > 0 then sel[it.id] -= 1 end
    if e == "btn:2" then side = if side == "mine" then "theirs" else "mine"; lp.setSelected(1) end
    if e == "btn:3" then give, take = {}, {}; msg = "" end
    if e == "btn:1" then if deal() == "fake" then refresh(); return end end
    refresh()
    e = lp.consumeEvent()
  end
end
