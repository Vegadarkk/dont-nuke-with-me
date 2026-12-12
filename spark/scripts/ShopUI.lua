-- ShopUI: stores (cart, buy into Aaron's arms or the pickup's trunk, loot during the riot),
-- the bank (revolving credit), the pawn shop (pawn the pickup) and the inventory (I key):
-- carried / trunk / home storage, moved by car at the apartment.
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Inventory & economy
-- Inputs (inspector properties): none
-- API (functions other scripts call): openStore, openInventory, isOpen
-- Events / hooks: none
-- Talks to: BankManager, GameConfig, Hud, Inventory, ListPanel, Localization, MoneyManager, SessionState,
--   StoreManager, TimeManager
-- Config keys read: carPawnValue, carryVolume, carryWeight, trunkWeight
-- Session keys (SessionState): none
-- ──────────────────────────────────────────────────
local lp, cfg, stores, inv, bank, money, loc, hud, tm
local mode = ""
local storeId = ""
local items = {}
local cart = {}
local scroll = 0
local tab = "aaron"
local timer = 0
local msg = ""
local TABS = { "aaron", "trunk", "home" }
local HOME = Vector3(-37, 0, 11.75)

local function L(k) return if loc then loc.t(k) else k end
local function F(k, ...) return if loc then loc.f(k, ...) else k end
local function name(id) local k = "item." .. id; if loc and loc.has(k) then return loc.t(k) end; return cfg.item(id) or id end
local function fmt(v) return string.format("$%d", math.floor(v + 0.5)) end
local function kg(v) return string.format("%.1f kg", v) end

local function nearHome()
  if SceneManager.GetActiveScene().name ~= "Scene" then return false end
  local p = go.Find("Player")
  if not p then return false end
  local q = p.transform.position
  return (q.x - HOME.x) ^ 2 + (q.z - HOME.z) ^ 2 < 900
end

local function capLine()
  local s = L("shop.carried") .. string.format(" %.1f / %d kg, %d / %d L", inv.weight("aaron"), cfg.num("carryWeight"), math.floor(inv.volume("aaron")), cfg.num("carryVolume"))
  if inv.hasCar() then s = s .. "   ·   " .. F("shop.trunk", kg(inv.weight("trunk")), cfg.num("trunkWeight")) end
  local stS = go.Find("GameSession_Live"):GetComponent("SessionState")
  local arm = math.floor(tonumber(stS.get("armor") or 0) or 0)
  return s .. "   ·   " .. L("hud.cash") .. " " .. fmt(money.getBalance()) .. "   ·   " .. string.format(L("hud.armorStat"), arm)
end

local function cartTotals()
  local c, w, v = 0, 0, 0
  for id, n in pairs(cart) do c = c + stores.price(id, storeId) * n; w = w + (cfg.item(id, "w") or 0) * n; v = v + (cfg.item(id, "v") or 0) * n end
  return c, w, v
end

local function listOf(c)
  local out = {}
  for entry in string.gmatch(inv.list(c), "[^,]+") do
    local id, n = string.match(entry, "([^:]+):(%d+)")
    if id then table.insert(out, { id = id, n = tonumber(n) }) end
  end
  return out
end

local function refresh()
  local sel = lp.getSelected()
  if mode == "store" then
    local loot = stores.isLooting(storeId)
    -- the stove rush after the gas cut: what is left of stoves and fuel, and how long before the shelves are bare
    lp.setSubtitle(if loot then L("shop.looting") elseif stores.rushActive(storeId) then F("shop.rush", stores.rushLeft(storeId), string.format("%.1f", stores.rushHoursLeft(storeId))) elseif stores.rushSoldOut(storeId) then L("shop.rushOver") else L("shop.hint"))
    if sel > #items then sel = #items; lp.setSelected(sel) end
    for i = 1, 10 do
      local id = items[i + scroll]
      if id then
        local st = stores.stock(storeId, id)
        local inCart = cart[id] or 0
        local right = (if loot then L("shop.free") else fmt(stores.price(id, storeId))) .. "  ·  " .. F("shop.stock", st) .. (if inCart > 0 then "  ·  x" .. inCart else "")
        lp.setRow(i, name(id) .. "  (" .. kg(cfg.item(id, "w")) .. ")", right)
      else lp.hideRowsFrom(i); break end
    end
    local c, w, v = cartTotals()
    lp.setInfo(F("shop.cart", fmt(c), kg(w), math.floor(v)) .. "\n" .. capLine() .. (if msg ~= "" then "\n" .. msg else ""))
    lp.setButton(1, if loot then L("shop.takeAaron") else L("shop.buyAaron"))
    lp.setButton(2, if inv.hasCar() then (if loot then L("shop.takeTrunk") else L("shop.buyTrunk")) else "")
    lp.setButton(3, L("shop.clear"))
    lp.setButton(4, L("shop.close"))
  elseif mode == "bank" then
    lp.setSubtitle(L("bank.sub"))
    local due = bank.creditDueInHours()
    lp.setRow(1, L("bank.credit"), if bank.canTakeCredit() then L("bank.available") elseif due >= 0 then F("bank.due", math.ceil(due)) else L("bank.repaid"))
    lp.setRow(2, L("bank.balance"), fmt(money.getBalance()))
    lp.hideRowsFrom(3)
    lp.setInfo(L("bank.info") .. (if msg ~= "" then "\n" .. msg else ""))
    lp.setButton(1, if bank.canTakeCredit() then L("bank.take") else "")
    lp.setButton(2, ""); lp.setButton(3, "")
    lp.setButton(4, L("shop.close"))
  elseif mode == "pawn" then
    lp.setSubtitle(L("pawn.sub"))
    lp.setRow(1, L("pawn.car"), if bank.isCarPawned() then L("pawn.done") else fmt(cfg.num("carPawnValue")))
    lp.hideRowsFrom(2)
    lp.setInfo(L("pawn.info") .. (if msg ~= "" then "\n" .. msg else ""))
    lp.setButton(1, if bank.isCarPawned() then "" else L("pawn.do"))
    lp.setButton(2, ""); lp.setButton(3, "")
    lp.setButton(4, L("shop.close"))
  elseif mode == "inv" then
    local list = listOf(tab)
    lp.setSubtitle(L("inv.tab." .. tab) .. (if tab ~= "aaron" and not nearHome() then "  ·  " .. L("inv.farHome") else ""))
    if #list == 0 then lp.setRow(1, L("inv.empty"), ""); lp.hideRowsFrom(2) end
    for i = 1, 10 do
      local e = list[i + scroll]
      if e then lp.setRow(i, name(e.id), "x" .. e.n .. "  ·  " .. kg((cfg.item(e.id, "w") or 0) * e.n))
      elseif #list > 0 then lp.hideRowsFrom(i); break end
    end
    lp.setInfo(capLine() .. (if msg ~= "" then "\n" .. msg else ""))
    local home = nearHome()
    if tab == "aaron" then
      lp.setButton(1, if inv.hasCar() and home then L("inv.toTrunk") else ""); lp.setButton(2, if home then L("inv.toHome") else "")
    elseif tab == "trunk" then
      lp.setButton(1, if home then L("inv.take") else ""); lp.setButton(2, if home then L("inv.toHome") else "")
    else
      lp.setButton(1, if home then L("inv.take") else ""); lp.setButton(2, if home and inv.hasCar() then L("inv.toTrunk") else "")
    end
    lp.setButton(3, L("inv.nextTab")); lp.setButton(4, L("shop.close"))
  end
end

local function open(m, title)
  mode = m; scroll = 0; cart = {}; msg = ""
  lp.open("shop", title)
  refresh()
end

function openStore(id, title)
  storeId = id
  items = {}
  for entry in string.gmatch(cfg.storeItems(id), "[^,]+") do table.insert(items, (string.match(entry, "([^:]+):"))) end
  if id == "bank" then open("bank", title)
  elseif id == "pawn_shop" then open("pawn", title)
  else
    open("store", title)
    -- a store in its stove rush: Aaron waits in the line first (game minutes), sometimes through an argument
    if stores.rushActive(id) and not stores.isLooting(id) then
      local w = stores.queueUp(id)
      if w > 0 then msg = F(if stores.lastArgued() then "shop.rush.argue" else "shop.rush.queue", w); refresh() end
    end
  end
end

function openInventory() tab = "aaron"; open("inv", L("inv.title")) end
function isOpen() return lp ~= nil and lp.getOwner() == "shop" end

function start()
  local s = go.Find("GameSession_Live")
  if s then
    cfg = s:GetComponent("GameConfig"); stores = s:GetComponent("StoreManager"); inv = s:GetComponent("Inventory")
    bank = s:GetComponent("BankManager"); money = s:GetComponent("MoneyManager"); loc = s:GetComponent("Localization")
    tm = s:GetComponent("TimeManager")
  end
  lp = go:GetComponent("ListPanel")
  hud = go.transform.parent.gameObject:GetComponent("Hud")
end

local function selectedItem()
  local sel = lp.getSelected() + scroll
  if mode == "store" then return items[sel] end
  if mode == "inv" then local l = listOf(tab); return l[sel] and l[sel].id end
  return nil
end

local function moveSel(d)
  local count = if mode == "store" then #items elseif mode == "inv" then #listOf(tab) else 2
  local sel = lp.getSelected() + d
  if sel < 1 then if scroll > 0 then scroll = scroll - 1 end; sel = 1 end
  if sel > 10 then if scroll + 10 < count then scroll = scroll + 1 end; sel = 10 end
  lp.setSelected(math.clamp(sel, 1, math.max(1, math.min(10, count))))
end

local function buyAll(container)
  local fails = {}
  for id, n in pairs(cart) do
    local r = stores.buy(storeId, id, n, container)
    if r ~= "ok" then table.insert(fails, name(id) .. ": " .. L("shop.fail." .. r)) else cart[id] = nil end
  end
  msg = if #fails == 0 then L("shop.ok") else table.concat(fails, " · ")
end

local function transfer(to)
  local id = selectedItem()
  if not id then return end
  if inv.move(tab, to, id, 1) then msg = L("inv.moved") .. " " .. name(id) else msg = L("shop.fail.space") end
end

local sceneNameT, sceneNameC = 0, ""
function update()
  if not lp then return end
  sceneNameT -= Time.unscaledDeltaTime
  if sceneNameT <= 0 then sceneNameT = 0.5; sceneNameC = SceneManager.GetActiveScene().name end   -- one scene-name read every 0.5 s
  local inMenu = sceneNameC == "MainMenu"
  local sceneI = sceneNameC
  -- the bag is for the city, the station and outings; in the shelter I gives potassium iodide
  if Input.GetKeyDown("i") and not inMenu and Time.timeScale > 0 and sceneI ~= "Shelter" and sceneI ~= "MainMenu" and sceneI ~= "Siege" then
    if isOpen() and mode == "inv" then lp.close() elseif not lp.isOpen() then openInventory() end
  end
  if not isOpen() then return end
  local e = lp.consumeEvent()
  while e ~= "" do
    if e == "close" or e == "btn:4" then lp.close(); return end
    if e == "up" then moveSel(-1) elseif e == "down" then moveSel(1) end
    if mode == "store" then
      local id = selectedItem()
      if string.sub(e, 1, 4) == "row:" then id = items[tonumber(string.sub(e, 5)) + scroll]; if id then cart[id] = math.min((cart[id] or 0) + 1, stores.stock(storeId, id)) end end
      if e == "inc" and id then cart[id] = math.min((cart[id] or 0) + 1, stores.stock(storeId, id)) end
      if e == "dec" and id and cart[id] then cart[id] = cart[id] - 1; if cart[id] <= 0 then cart[id] = nil end end
      if e == "btn:1" then buyAll("aaron") elseif e == "btn:2" and inv.hasCar() then buyAll("trunk") elseif e == "btn:3" then cart = {}; msg = "" end
    elseif mode == "bank" then
      if e == "btn:1" and bank.canTakeCredit() then bank.takeCredit(); msg = L("bank.taken") end
    elseif mode == "pawn" then
      if e == "btn:1" and not bank.isCarPawned() then bank.pawnCar(); msg = L("pawn.taken") end
    elseif mode == "inv" then
      local home = nearHome()
      if e == "btn:3" then
        local i = 1
        for k, t in ipairs(TABS) do if t == tab then i = k end end
        tab = TABS[i % #TABS + 1]; scroll = 0; lp.setSelected(1)
      elseif e == "btn:1" and home then transfer(if tab == "aaron" then "trunk" else "aaron")
      elseif e == "btn:2" and home then transfer(if tab == "home" then "trunk" else "home") end
    end
    refresh()
    e = lp.consumeEvent()
  end
  timer = timer - Time.deltaTime
  if timer <= 0 then timer = 0.5; refresh() end
end
