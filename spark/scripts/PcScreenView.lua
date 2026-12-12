-- PcScreenView: Mikko's PC seen in first-person close-up. The text is drawn on the monitor itself.
-- Type the password with the number keys (Backspace erases, Enter logs in); once unlocked,
-- click the screen or use the arrow keys to turn pages. Esc / right-click to step back.
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Clues & puzzles
-- Inputs (inspector properties): screenText (WorldText), glow (GameObject), ownerName (string),
--   powerFlag (string)
-- API (functions other scripts call): isUnlocked
-- Events / hooks: none
-- Talks to: ClueManager, InspectionView, Localization
-- Config keys read: none
-- Session keys (SessionState): none
-- ──────────────────────────────────────────────────
properties = {
  screenText = { type = WorldText },
  glow = { type = GameObject },              -- the lit screen, shown when the PC has power
  ownerName = { type = string, default = "pc" },
  powerFlag = { type = string, default = "mikko_monitor_powered" },
}
local view, clues, loc
local typed, unlocked, page, tries = "", false, 1, 0
local CODE = "210987"
local PAGES = { "pc.email", "pc.note", "pc.prep" }
local shown = ""

local function L(k) return if loc then loc.t(k) else k end
local function render()
  local s
  if not clues.getFlag(self.powerFlag) then s = L("pc.noPower")
  elseif not unlocked then
    s = L("pc.login") .. "\n\n" .. L("pc.user") .. " : mlindqvist\n" .. L("pc.pass") .. " : " .. string.rep("*", #typed) .. "_\n\n" .. (if tries > 0 then L("pc.wrong") else L("pc.hint"))
  else
    s = string.format("[%d/%d]  ", page, #PAGES) .. L(PAGES[page]) .. "\n\n" .. L("pc.pageHint")
  end
  if s ~= shown and self.screenText then shown = s; self.screenText.text = s end
end

function start()
  local s = go.Find("GameSession_Live")
  if not s then return end
  clues = s:GetComponent("ClueManager"); loc = s:GetComponent("Localization")
  view = s.transform:Find("Session UI/HUD/PanelController").gameObject:GetComponent("InspectionView")
  render()
end

function update()
  if not view or not clues then return end
  if self.glow then self.glow:SetActive(clues.getFlag(self.powerFlag)) end
  if view.getOwner() ~= self.ownerName then return end
  if clues.getFlag(self.powerFlag) then
    if not unlocked then
      for d = 0, 9 do
        if (Input.GetKeyDown(tostring(d)) or Input.GetKeyDown("Keypad" .. d)) and #typed < 12 then typed = typed .. d end
      end
      if Input.GetKeyDown("Backspace") and #typed > 0 then typed = string.sub(typed, 1, #typed - 1) end
      if Input.GetKeyDown("Return") or Input.GetKeyDown("KeypadEnter") then
        if typed == CODE then
          unlocked = true
          clues.add("mikko_email"); clues.add("bunker_location"); clues.add("bunker_prep")
        else tries += 1; typed = "" end
      end
    else
      if Input.GetKeyDown("RightArrow") and page < #PAGES then page += 1 end
      if Input.GetKeyDown("LeftArrow") and page > 1 then page -= 1 end
    end
  end
  local e = view.consumeEvent()
  while e ~= "" do
    if e == "hit:screen" and unlocked then page = page % #PAGES + 1 end
    e = view.consumeEvent()
  end
  render()
end
function isUnlocked() return unlocked end
