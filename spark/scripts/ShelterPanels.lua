-- ShelterPanels: close-ups of the shelter's water valve (V) and generator (G). The valve sets the
-- daily water ration (4 / 3 / 2 L per person), the generator switch saves diesel at the cost of
-- light, radio and the air pump. Readouts are shown on the panels and in a HUD card.
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Shelter simulation
-- Inputs (inspector properties): none
-- API (functions other scripts call): none
-- Events / hooks: none
-- Talks to: Hud, InspectionView, ListPanel, Localization, ShelterSim
-- Config keys read: none
-- Session keys (SessionState): none
-- ──────────────────────────────────────────────────
local view, sim, loc, hud, lp
local valveTxt, genTxt
local wasOpen = false
local function L(k) return if loc then loc.t(k) else k end
local function readouts()
  local v = string.format(L("pnl.valve"), sim.getRation(), sim.pool_("water"), sim.waterDays())
  local g = string.format(L(if sim.isGenOn() then "pnl.genOn" else "pnl.genOff"), sim.pool_("gen"), sim.genDays())
  if valveTxt then valveTxt.text = v end
  if genTxt then genTxt.text = g end
  return v, g
end
local function card()
  local v, g = readouts()
  local o = view.getOwner()
  if hud then hud.showCard(L(if o == "pnl_valve" then "pnl.valveTitle" else "pnl.genTitle"), (if o == "pnl_valve" then L("pnl.valveHelp") else L("pnl.genHelp"))) end
end
function start()
  local s = go.Find("GameSession_Live")
  if not s then return end
  loc = s:GetComponent("Localization")
  local h = s.transform:Find("Session UI/HUD")
  hud = h and h.gameObject:GetComponent("Hud")
  local pc = h and h:Find("PanelController")
  view = pc and pc.gameObject:GetComponent("InspectionView")
  lp = pc and pc.gameObject:GetComponent("ListPanel")
  local c = go.Find("Shelter Controller")
  sim = c and c:GetComponent("ShelterSim")
  local vt = go.transform:Find("Valve Panel/Readout"); valveTxt = vt and vt.gameObject:GetComponent("WorldText")
  local gt = go.transform:Find("Generator Panel/Readout"); genTxt = gt and gt.gameObject:GetComponent("WorldText")
end
local function openPanel(owner, poseName)
  local pose = go.transform:Find(poseName)
  if not pose or not view then return end
  local p, e = pose.position, pose.eulerAngles
  view.open(owner, p.x, p.y, p.z, e.x, e.y, e.z)
end
function update()
  if not sim or not view then return end
  local o = view.getOwner()
  local mine = view.isOpen() and (o == "pnl_valve" or o == "pnl_gen")
  if mine and not wasOpen then card() end
  if wasOpen and not mine and hud then hud.hideCard() end
  wasOpen = mine
  if mine then
    local e = view.consumeEvent()
    while e ~= "" do
      if e == "hit:valve" then sim.cycleRation(); card()
      elseif e == "hit:gen" then sim.toggleGen(); card() end
      e = view.consumeEvent()
    end
    return
  end
  if view.isOpen() or (lp and lp.isOpen()) then return end
  if Input.GetKeyDown("v") then openPanel("pnl_valve", "Valve Panel/Cam Pose")
  elseif Input.GetKeyDown("g") then openPanel("pnl_gen", "Generator Panel/Cam Pose") end
end
