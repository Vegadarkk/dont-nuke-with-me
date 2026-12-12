-- CarView: Aaron's old car in close-up. Trunk (owner car_trunk): move everything from the bag
-- into the trunk or back, with a readable load panel (weight/volume). Hood (owner car_hood): the
-- oil dipstick and the battery tester; engine oil and a new battery from the gas station fix them.
-- Low oil or a weak battery means the car breaks down on the final road.
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Inventory & economy
-- Inputs (inspector properties): trunkPanel (GameObject), hoodPanel (GameObject)
-- API (functions other scripts call): none
-- Events / hooks: none
-- Talks to: BankManager, Hud, InspectionView, Inventory, Localization, SessionState
-- Config keys read: none
-- Session keys (SessionState): car.battery, car.oil
-- ──────────────────────────────────────────────────
properties = {
  trunkPanel = { type = GameObject },   -- WorldText showing what is in the trunk
  hoodPanel = { type = GameObject },    -- WorldText with oil level and battery voltage
}
local view, inv, state, loc, hud
local function L(k) return if loc then loc.t(k) else k end
local function oilOk() return state.get("car.oil") == "ok" end
local function battOk() return state.get("car.battery") == "ok" end
local function refresh()
  local o = view and view.getOwner() or ""
  local cardTitle, cardBody = "", ""
  if self.trunkPanel then
    local wt = self.trunkPanel:GetComponent("WorldText")
    local lines = {}
    for e in string.gmatch(inv.list("trunk"), "[^,]+") do local id, n = string.match(e, "([^:]+):(%d+)"); if id then table.insert(lines, n .. " × " .. L("item." .. id)) end end
    local txt = string.format(L("car.trunkHead"), inv.weight("trunk"), inv.maxWeight("trunk"), inv.volume("trunk"), inv.maxVolume("trunk")) .. "\n" .. (if #lines > 0 then table.concat(lines, "\n") else L("car.trunkEmpty"))
    if wt then wt.text = txt end
    if o == "car_trunk" then
      local short = {}
      for i = 1, math.min(3, #lines) do table.insert(short, lines[i]) end
      if #lines > 3 then table.insert(short, "…") end
      cardTitle, cardBody = L("car.trunk"), string.format(L("car.trunkHead"), inv.weight("trunk"), inv.maxWeight("trunk"), inv.volume("trunk"), inv.maxVolume("trunk")) .. "\n" .. (if #short > 0 then table.concat(short, "  ·  ") else L("car.trunkEmpty")) .. "\n" .. L("car.trunkHelp")
    end
  end
  if self.hoodPanel then
    local wt = self.hoodPanel:GetComponent("WorldText")
    local txt = L(if oilOk() then "car.oilOk" else "car.oilLow") .. "\n" .. L(if battOk() then "car.battOk" else "car.battWeak")
    if wt then wt.text = txt end
    if o == "car_hood" then cardTitle, cardBody = L("car.hood"), txt end
  end
  if cardTitle ~= "" and hud then hud.showCard(cardTitle, cardBody) end
end
function start()
  local s = go.Find("GameSession_Live")
  if not s then return end
  inv = s:GetComponent("Inventory"); state = s:GetComponent("SessionState"); loc = s:GetComponent("Localization")
  local h = s.transform:Find("Session UI/HUD")
  hud = h and h.gameObject:GetComponent("Hud")
  view = h and h:Find("PanelController").gameObject:GetComponent("InspectionView")
  if state.get("car.oil") == nil then state.set("car.oil", "low") end
  if state.get("car.battery") == nil then state.set("car.battery", "weak") end
end
local wasOpen = false
local pawnT = 0
function update()
  if not view then return end
  -- a pawned car is gone from the curb
  pawnT -= Time.deltaTime
  if pawnT <= 0 then
    pawnT = 1
    local bank = go.Find("GameSession_Live"):GetComponent("BankManager")
    local gone = bank and bank.isCarPawned()
    local root = go.transform.parent
    for _, n in ipairs({ "Body", "Cabin" }) do local t = root:Find(n); if t then t.gameObject:SetActive(not gone) end end
  end
  local o = view.getOwner()
  local mine = view.isOpen() and (o == "car_trunk" or o == "car_hood")
  if mine and not wasOpen then inv.useTrunk("aaron_car", 0, 0); refresh() end   -- this close-up is Aaron's own trunk
  if wasOpen and not mine and hud then hud.hideCard() end
  wasOpen = mine
  if not mine then return end
  local e = view.consumeEvent()
  while e ~= "" do
    local msg = nil
    if not inv.hasCar() then msg = L("car.none")
    elseif e == "hit:load" then
      local moved = 0
      for entry in string.gmatch(inv.list("aaron"), "[^,]+") do local id, n = string.match(entry, "([^:]+):(%d+)"); if id and inv.move("aaron", "trunk", id, tonumber(n)) then moved += tonumber(n) end end
      msg = if moved > 0 then string.format(L("car.loaded"), moved) else L("car.nothing")
    elseif e == "hit:unload" then
      local moved = 0
      for entry in string.gmatch(inv.list("trunk"), "[^,]+") do local id, n = string.match(entry, "([^:]+):(%d+)"); if id and inv.move("trunk", "aaron", id, tonumber(n)) then moved += tonumber(n) end end
      msg = if moved > 0 then string.format(L("car.unloaded"), moved) else L("car.full")
    elseif e == "hit:oil" then
      if oilOk() then msg = L("car.oilOk") elseif inv.remove("aaron", "engine_oil", 1) or inv.remove("trunk", "engine_oil", 1) then state.set("car.oil", "ok"); msg = L("car.oilDone") else msg = L("car.oilNeed") end
    elseif e == "hit:battery" then
      if battOk() then msg = L("car.battOk") elseif inv.remove("aaron", "car_battery", 1) or inv.remove("trunk", "car_battery", 1) then state.set("car.battery", "ok"); msg = L("car.battDone") else msg = L("car.battNeed") end
    end
    if msg and hud then hud.showSubtitle(msg, 3) end
    refresh()
    e = view.consumeEvent()
  end
end
