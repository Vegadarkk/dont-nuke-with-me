-- ShelfView: a store shelf in close-up. Each product is a hotspot (hs_<itemId>) with a price tag
-- (child "Tag", WorldText) showing name, price and what is left. Clicking buys one into Aaron's bag.
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Inventory & economy
-- Inputs (inspector properties): ownerName (string), storeId (string)
-- API (functions other scripts call): none
-- Events / hooks: none
-- Talks to: GameConfig, Hud, InspectionView, Inventory, Localization, MoneyManager, StoreManager
-- Config keys read: none
-- Session keys (SessionState): none
-- ──────────────────────────────────────────────────
properties = {
  ownerName = { type = string, default = "shelf_freshway" },
  storeId = { type = string, default = "freshway" },
}
local view, stores, cfg, loc, hud, inv, money
local wasOpen = false
local function L(k) return if loc then loc.t(k) else k end
local function refreshTags()
  for i = 0, go.transform.childCount - 1 do
    local c = go.transform:GetChild(i)
    local item = string.match(c.name, "^hs_(.+)$")
    local tag = item and go.transform:Find("Tag_" .. item)
    local wt = tag and tag.gameObject:GetComponent("WorldText")
    if wt then
      local left = stores.stock(self.storeId, item)
      local looting = stores.isLooting(self.storeId)
      wt.text = L("item." .. item) .. "\n" .. (if looting then L("shelf.free") else string.format("%.2f $", stores.price(item, self.storeId))) .. "  ·  " .. (if left > 0 then string.format(L("shelf.left"), left) else L("shelf.empty"))
      wt.color = if left > 0 then Color(0.1, 0.1, 0.12, 1) else Color(0.6, 0.15, 0.15, 1)
    end
  end
end
function start()
  local s = go.Find("GameSession_Live")
  if not s then return end
  stores = s:GetComponent("StoreManager"); cfg = s:GetComponent("GameConfig"); loc = s:GetComponent("Localization"); inv = s:GetComponent("Inventory"); money = s:GetComponent("MoneyManager")
  local h = s.transform:Find("Session UI/HUD")
  hud = h and h.gameObject:GetComponent("Hud")
  view = h and h:Find("PanelController").gameObject:GetComponent("InspectionView")
end
function update()
  if not view then return end
  local mine = view.isOpen() and view.getOwner() == self.ownerName
  if mine and not wasOpen then refreshTags() end
  wasOpen = mine
  if not mine then return end
  local e = view.consumeEvent()
  while e ~= "" do
    local item = string.match(e, "^hit:(.+)$")
    if item then
      local r = stores.buy(self.storeId, item, 1, "aaron")
      if hud then hud.showSubtitle(if r == "ok" then string.format(L("shelf.took"), L("item." .. item)) else L("item." .. item) .. " : " .. L("shop.fail." .. r), 2.5) end
      refreshTags()
    end
    e = view.consumeEvent()
  end
end
