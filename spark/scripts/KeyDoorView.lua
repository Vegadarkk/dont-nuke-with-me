-- KeyDoorView: a locked door in close-up that opens with a key flag, and gives another (the office
-- upstairs holds the fire engine's key).
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Clues & puzzles
-- Inputs (inspector properties): ownerName (string), needFlag (string), giveFlag (string), textKey (string)
-- API (functions other scripts call): none
-- Events / hooks: none
-- Talks to: Hud, InspectionView, Inventory, Localization, SessionState, TimeManager
-- Config keys read: none
-- Session keys (SessionState): none
-- ──────────────────────────────────────────────────
properties = {
  ownerName = { type = string, default = "fire_office" },
  needFlag = { type = string, default = "key.fireoffice" },
  giveFlag = { type = string, default = "key.firetruck" },
  textKey = { type = string, default = "office" },
}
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

function start() setup() end
function update()
  if not view or view.getOwner() ~= self.ownerName then return end
  local e = view.consumeEvent()
  while e ~= "" do
    if e == "hit:door" then
      if state.get(self.giveFlag) then hud.showSubtitle(L("kd." .. self.textKey .. ".done"), 3)
      elseif state.get(self.needFlag) then state.set(self.giveFlag, true); hud.showSubtitle(L("kd." .. self.textKey .. ".open"), 5)
      else hud.showSubtitle(L("kd." .. self.textKey .. ".locked"), 3) end
    end
    e = view.consumeEvent()
  end
end
