-- LockersView: the fire station locker room in close-up. Click a locker to search it once: the
-- captain's holds the office key; the others hold protein bars and small items.
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Clues & puzzles
-- Inputs (inspector properties): none
-- API (functions other scripts call): none
-- Events / hooks: none
-- Talks to: Hud, InspectionView, Inventory, Localization, SessionState, TimeManager
-- Config keys read: none
-- Session keys (SessionState): key.fireoffice, open.
-- ──────────────────────────────────────────────────
properties = { ownerName = { type = string, default = "fire_lockers" } }
local view, state, hud, loc, inv, tm
local function L(k) return if loc then loc.t(k) else k end
local function setup()
  local s = go.Find("GameSession_Live")
  if not s then return end
  state = s:GetComponent("SessionState"); loc = s:GetComponent("Localization"); inv = s:GetComponent("Inventory"); tm = s:GetComponent("TimeManager")
  local h = s.transform:Find("Session UI/HUD")
  hud = h and h.gameObject:GetComponent("Hud")
  view = h and h:Find("PanelController").gameObject:GetComponent("InspectionView")
end

local LOOT = { locker1 = { "protein_bars", 2 }, locker2 = { "flashlight", 1 }, locker3 = { "batteries", 1 }, locker4 = { "protein_bars", 1 } }
function start() setup() end
function update()
  if not view or view.getOwner() ~= self.ownerName then return end
  local e = view.consumeEvent()
  while e ~= "" do
    local id = string.sub(e, 5)
    if string.sub(e, 1, 4) == "hit:" and (LOOT[id] or id == "captain") then
      if state.get("open." .. id) then hud.showSubtitle(L("lk.empty"), 2)
      else
        state.set("open." .. id, true)
        if id == "captain" then state.set("key.fireoffice", true); hud.showSubtitle(L("lk.captain"), 4)
        else inv.add("aaron", LOOT[id][1], LOOT[id][2]); hud.showSubtitle(L("lk.found") .. " " .. L("item." .. LOOT[id][1]), 3) end
      end
    end
    e = view.consumeEvent()
  end
end
