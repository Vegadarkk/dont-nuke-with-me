-- PadlockView: a combination padlock in close-up. Type the 4 digits with the number keys, Enter to
-- try. Opened, the stockroom behind it can be emptied (opens the store screen in loot mode).
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Clues & puzzles
-- Inputs (inspector properties): ownerName (string), codeKey (string), storeId (string), title (string)
-- API (functions other scripts call): none
-- Events / hooks: none
-- Talks to: Hud, InspectionView, Localization, SessionState, ShopUI
-- Config keys read: none
-- Session keys (SessionState): open.
-- ──────────────────────────────────────────────────
properties = {
  ownerName = { type = string, default = "pharm_padlock" },
  codeKey = { type = string, default = "code.pharmacy" },
  storeId = { type = string, default = "pharmacy_back" },
  title = { type = string, default = "i.stockroom" },
}
local view, state, hud, loc, shop
local typed = ""
local pending = false   -- a timed pick or force is running (InteractionManager.startLock)
local function im() local gm = go.Find("Game Managers"); return gm and gm:GetComponent("InteractionManager") end
local function L(k) return if loc then loc.t(k) else k end
local function code()
  local c = state.get(self.codeKey)
  if not c then c = tostring(math.random(1000, 9999)); state.set(self.codeKey, c) end
  return tostring(c)
end
function start()
  local s = go.Find("GameSession_Live")
  if not s then return end
  state = s:GetComponent("SessionState"); loc = s:GetComponent("Localization")
  local h = s.transform:Find("Session UI/HUD")
  hud = h and h.gameObject:GetComponent("Hud")
  local pc = h and h:Find("PanelController").gameObject
  view = pc and pc:GetComponent("InspectionView")
  shop = pc and pc:GetComponent("ShopUI")
end
local function unlocked() return state.get("open." .. self.ownerName) == true end
function update()
  if pending then
    local m = im(); local r = m and m.lockResult(self.ownerName) or "interrupted"
    if r == "picked" or r == "forced" then pending = false; state.set("open." .. self.ownerName, true); hud.showSubtitle(L("pad.open"), 3)
    elseif r ~= "running" then pending = false end
  end
  if not view or view.getOwner() ~= self.ownerName then typed = ""; return end
  if not unlocked() then
    local changed = false
    for d = 0, 9 do if (Input.GetKeyDown(tostring(d)) or Input.GetKeyDown("Keypad" .. d)) and #typed < 4 then typed = typed .. d; changed = true end end
    if Input.GetKeyDown("Backspace") and #typed > 0 then typed = string.sub(typed, 1, #typed - 1); changed = true end
    if changed then hud.showSubtitle(L("pad.dial") .. " " .. typed .. string.rep("_", 4 - #typed), 3) end
    if Input.GetKeyDown("Return") then
      if typed == code() then state.set("open." .. self.ownerName, true); hud.showSubtitle(L("pad.open"), 3)
      else hud.showSubtitle(L("pad.wrong"), 2); typed = "" end
    end
  end
  local e = view.consumeEvent()
  while e ~= "" do
    if e == "hit:padlock" then
      if unlocked() then view.close(); if shop then shop.openStore(self.storeId, L(self.title)) end
      else
        -- no code: the pick gun opens the padlock slowly and silently, the crowbar pries the hasp fast and loud
        local kind = if state.get("tool.pickgun") then "pick" elseif state.get("tool.crowbar") then "force" else nil
        local m = im()
        local p = go.transform.position
        if kind and m and m.startLock(kind, self.ownerName, p.x, p.y, p.z) then pending = true; view.close()
        else hud.showSubtitle(L("pad.hint"), 3) end
      end
    end
    e = view.consumeEvent()
  end
end
