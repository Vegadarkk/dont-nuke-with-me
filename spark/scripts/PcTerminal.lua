-- PcTerminal: Mikko's locked PC. Type the password with the number keys (Enter to log in,
-- Backspace to erase). Unlocked, it shows his last email (the classified order) and the note he
-- left for whoever got in: the forgotten Cold War valve vault and what to prepare.
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Clues & puzzles
-- Inputs (inspector properties): none
-- API (functions other scripts call): open, isUnlocked
-- Events / hooks: none
-- Talks to: ClueManager, ListPanel, Localization
-- Config keys read: none
-- Session keys (SessionState): none
-- ──────────────────────────────────────────────────
local lp, loc, clues, hud
local typed = ""
local unlocked = false
local page = 1
local tries = 0
local CODE = "210987"
local PAGES = { "pc.email", "pc.note", "pc.prep" }

local function L(k) return if loc then loc.t(k) else k end
local function refresh()
  if not unlocked then
    lp.setSubtitle(L("pc.login"))
    lp.setRow(1, L("pc.user"), "mlindqvist")
    lp.setRow(2, L("pc.pass"), string.rep("*", #typed) .. "_")
    lp.hideRowsFrom(3)
    lp.setInfo(if tries > 0 then L("pc.wrong") else L("pc.hint"))
    lp.setButton(1, L("pc.enter")); lp.setButton(2, ""); lp.setButton(3, "")
  else
    lp.setSubtitle(string.format("%d / %d", page, #PAGES))
    lp.hideRowsFrom(1)
    lp.setInfo(L(PAGES[page]))
    lp.setButton(1, if page < #PAGES then L("pc.next") else ""); lp.setButton(2, if page > 1 then L("pc.prev") else ""); lp.setButton(3, "")
  end
  lp.setButton(4, L("shop.close"))
end

function open()
  typed = ""
  page = 1
  lp.open("pc", L("pc.title"))
  refresh()
end
function isUnlocked() return unlocked end

function start()
  local s = go.Find("GameSession_Live")
  if s then loc = s:GetComponent("Localization"); clues = s:GetComponent("ClueManager") end
  lp = go:GetComponent("ListPanel")
end

function update()
  if not lp or lp.getOwner() ~= "pc" then return end
  if not unlocked then
    for d = 0, 9 do
      if (Input.GetKeyDown(tostring(d)) or Input.GetKeyDown("Keypad" .. d)) and #typed < 12 then typed = typed .. d; refresh() end
    end
    if Input.GetKeyDown("Backspace") and #typed > 0 then typed = string.sub(typed, 1, #typed - 1); refresh() end
  end
  local e = lp.consumeEvent()
  while e ~= "" do
    if e == "close" or e == "btn:4" then lp.close(); return end
    if not unlocked and e == "btn:1" then
      if typed == CODE then
        unlocked = true
        clues.add("mikko_email"); clues.add("bunker_location"); clues.add("bunker_prep")
      else tries += 1; typed = "" end
    elseif unlocked then
      if (e == "btn:1" or e == "inc") and page < #PAGES then page += 1 end
      if (e == "btn:2" or e == "dec") and page > 1 then page -= 1 end
    end
    refresh()
    e = lp.consumeEvent()
  end
end
