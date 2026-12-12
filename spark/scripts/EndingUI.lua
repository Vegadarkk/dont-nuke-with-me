-- EndingUI: end screens (death outside, death in the shelter, arrival at the triage center) with
-- a debrief that compares the player's choices with real preparedness advice.
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Endings & debrief
-- Inputs (inspector properties): none
-- API (functions other scripts call): show
-- Events / hooks: none
-- Talks to: Debrief, ListPanel, Localization, SceneLoader, SessionBootstrap
-- Config keys read: none
-- Session keys (SessionState): none
-- ──────────────────────────────────────────────────
local lp, loc, endSt
local kind = ""
local page = "epi"

local refill = nil
local function L(k) return if loc then loc.t(k) else k end

function show(k)
  kind = k
  lp.open("end", L("end." .. k))
  local s = go.Find("GameSession_Live")
  local deb = s and s:GetComponent("Debrief")
  lp.setSubtitle(if deb then deb.summary() else "")
  page = "epi"
  local function fill()
    local lines = if deb then (if page == "epi" then deb.epilogue(kind) else deb.lines()) else ""
    local i = 1
    for line in string.gmatch(lines, "[^|]+") do if i <= 10 then lp.setRow(i, line, ""); i = i + 1 end end
    lp.hideRowsFrom(i)
    lp.setButton(2, L(if page == "epi" then "end.toAdvice" else "end.toEpilogue"))
  end
  refill = fill
  fill()
  lp.setInfo(L("end.d." .. k))
  lp.setButton(1, L("end.menu"))
  Time.timeScale = 0
end

function start()
  local s = go.Find("GameSession_Live")
  loc = s and s:GetComponent("Localization")
  lp = go:GetComponent("ListPanel")
end

function update()
  if not lp or lp.getOwner() ~= "end" then return end
  local e = lp.consumeEvent()
  if e == "btn:2" and refill then page = if page == "epi" then "advice" else "epi"; refill(); return end
  if e == "btn:1" then
    lp.close()
    Time.timeScale = 1
    local s = go.Find("GameSession_Live")
    local boot = s and s:GetComponent("SessionBootstrap")
    if boot then boot.resetRun() end
    local loader = s and s:GetComponent("SceneLoader")
    if loader then loader.load("MainMenu") end
  end
end
