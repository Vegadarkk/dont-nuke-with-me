-- DevonPickup: on the night of Sept 20-21 an allied Devon comes with his pickup truck. If a
-- shelter is chosen and not yet sealed, he offers the ride: everything at home, on Aaron and in
-- the trunk goes into the shelter, Aaron is dropped at its door and the shelter is sealed before
-- the strike. Refused, he waits until 02:00 and leaves.
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Shelter choice & move-in
-- Inputs (inspector properties): none
-- API (functions other scripts call): ride, isOffered, isDone
-- Events / hooks: none
-- Talks to: ClueManager, Hud, Inventory, ListPanel, Localization, PersuasionManager, ShelterManager,
--   TimeManager
-- Config keys read: none
-- Session keys (SessionState): none
-- ──────────────────────────────────────────────────
local tm, pers, sm, cm, inv, loc, hud, lp
local offered, done = false, false

local function L(k) return if loc then loc.t(k) else k end
function start()
  tm = go:GetComponent("TimeManager"); pers = go:GetComponent("PersuasionManager"); sm = go:GetComponent("ShelterManager")
  cm = go:GetComponent("ClueManager"); inv = go:GetComponent("Inventory"); loc = go:GetComponent("Localization")
  local h = go.transform:Find("Session UI/HUD")
  hud = h and h.gameObject:GetComponent("Hud")
  local pc = h and h:Find("PanelController")
  lp = pc and pc.gameObject:GetComponent("ListPanel")
end
local function window()
  local d, h = tm.getDaysElapsed(), tm.getHourFloat()
  -- Sept 20 (day 6) from 23:00 to Sept 21 (day 7) 02:00
  return (d == 6 and h >= 23) or (d == 7 and h < 2)
end
local function devonAlly() return pers.attitude("devon") == "convinced" end
function ride()
  if done then return false end
  done = true
  if lp and lp.isOpen() then lp.close() end
  inv.setCarAvailable(true)      -- the pickup carries the trunk load too
  sm.moveSupplies()
  -- drop Aaron at the shelter door
  local chosen = sm.getChosen()
  local spot = nil
  local n = go.GetGameObjectWithTagCount("Untagged")
  local p = go.Find("Player")
  local target = go.Find("Shelter " .. chosen) or go.Find("Location " .. chosen)
  if target and p then
    local cc = p:GetComponent("CharacterController")
    if cc then cc.enabled = false end
    p.transform.position = target.transform.position + Vector3(0, 0.2, 0)
    if cc then cc.enabled = true end
  end
  sm.seal()
  cm.setFlag("devon_drove")
  if hud then hud.showToast(L("devon.drove")) end
  return true
end
function isOffered() return offered end
function isDone() return done end

function update()
  if not tm or done then return end
  if SceneManager.GetActiveScene().name ~= "Scene" then return end
  if offered and lp and lp.isOpen() and lp.getOwner() == "devon" then
    local e = lp.consumeEvent()
    if e == "btn:1" then ride() elseif e == "btn:2" or e == "btn:4" then lp.close(); if hud then hud.showSubtitle(L("devon.waits"), 3) end end
    return
  end
  if not window() then return end
  if not devonAlly() or sm.getChosen() == "" or sm.isSealed() then return end
  if not offered and lp and not lp.isOpen() then
    offered = true
    lp.open("devon", L("devon.title"))
    lp.setSubtitle(L("devon.sub"))
    lp.hideRowsFrom(1)
    lp.setInfo(string.format(L("devon.info"), L("sh.n." .. sm.getChosen())))
    lp.setButton(1, L("devon.go")); lp.setButton(2, L("devon.no")); lp.setButton(3, ""); lp.setButton(4, "")
  end
end
