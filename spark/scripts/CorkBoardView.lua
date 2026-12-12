-- CorkBoardView: Mikko's cork board in close-up. Click the notes; the yellow post-it holds his
-- PC password.
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Clues & puzzles
-- Inputs (inspector properties): none
-- API (functions other scripts call): none
-- Events / hooks: none
-- Talks to: ClueManager, Hud, InspectionView, Localization
-- Config keys read: none
-- Session keys (SessionState): none
-- ──────────────────────────────────────────────────
properties = { ownerName = { type = string, default = "corkboard" } }
local view, clues, hud, loc
local function L(k) return if loc then loc.t(k) else k end
function start()
  local s = go.Find("GameSession_Live")
  if not s then return end
  clues = s:GetComponent("ClueManager"); loc = s:GetComponent("Localization")
  local h = s.transform:Find("Session UI/HUD")
  hud = h and h.gameObject:GetComponent("Hud")
  view = h and h:Find("PanelController").gameObject:GetComponent("InspectionView")
end
function update()
  if not view or view.getOwner() ~= self.ownerName then return end
  local e = view.consumeEvent()
  while e ~= "" do
    if string.sub(e, 1, 4) == "hit:" then
      local id = string.sub(e, 5)
      if hud then hud.showSubtitle(L("cork." .. id), 4) end
      if id == "postit" then clues.add("pc_code") end
    end
    e = view.consumeEvent()
  end
end
