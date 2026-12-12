-- HospitalPower: the hospital's basement backup generator. Mains power feeds the whole hospital until the strike; from
-- the strike on the diesel set carries only the emergency circuit: the ER lights (lights named "Ceiling Light
-- (Emergency)"), the elevators and the medicine fridge. It burns burnLph litres per game hour; the panel in the
-- generator room shows the litres and hours left. E on the generator opens a menu: pour a diesel jerrycan in, or siphon
-- one out for the shelter. Empty tank: the hospital is dark like the rest of the grid, the elevators are out and the
-- fridge warms up (contents lost after spoilHours without power). The tank is settled from the game clock, so it also
-- drains while Aaron is on another map.
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Strike & fallout
-- Inputs (inspector properties): interior (GameObject), panelText (GameObject)
-- API (functions other scripts call): isOn, onGenerator, litres, hoursLeft, statusText, fridgeState, fridgeText,
--   refuel, siphon, openMenu, isMenuOpen, litLights, emergencyLights, totalLights, panelLine, debugSetLitres
-- Events / hooks: none
-- Talks to: GameConfig, Hud, Inventory, KarmaManager, ListPanel, Localization, SessionState, TimeManager
-- Config keys read: tune("hospital")
-- Session keys (SessionState): hosp.fridge.spoiled, hosp.fridge.warm, hosp.gen.l, hosp.gen.refueled,
--   hosp.gen.siphoned, hosp.gen.t
-- ──────────────────────────────────────────────────
properties = {
  interior = { type = GameObject },    -- "Interior - Hospital"
  panelText = { type = GameObject },   -- the WorldText of the generator-room panel
}

-- defaults, replaced by GameConfig tune("hospital")
local CFG: any = { tankLitres = 400, startLitres = 360, burnLph = 5, jerryLitres = 20, lowHours = 12, spoilHours = 12, siphonKarma = -4, refuelKarma = 2 }
local tm, state, inv, loc, karma, hud, lp
local lights = {}       -- { light, orig, emergency }: orig = authored intensity
local panel = nil
local timer = 0
local shown = ""        -- light state applied last: "mains" | "gen" | "dark"
local lastPanel = ""
local menu = false
local menuInfo = ""

local function L(k) return if loc then loc.t(k) else k end
local function F(k, a, b) return if loc then loc.f(k, a, b) else k end
local function struck() return tm ~= nil and tm.getStrikeMinutesLeft() <= 0 end
local function r1(x) return math.floor(x * 10 + 0.5) / 10 end

-- brings the tank and the fridge up to the current game minute; returns the litres left
local function settle()
  if not state then return CFG.startLitres end
  local l = tonumber(state.get("hosp.gen.l")) or CFG.startLitres
  if not struck() then return l end
  local now = tm.getElapsedMinutes()
  local from = math.max(tonumber(state.get("hosp.gen.t")) or 0, tm.strikeMin())
  local dt = now - from
  if dt <= 0 then return l end
  local runMin = math.min(dt, l / CFG.burnLph * 60)
  l = l - CFG.burnLph * runMin / 60
  if l < 0.001 then l = 0 end
  local dark = dt - runMin
  if dark > 0.0001 then
    local w = (tonumber(state.get("hosp.fridge.warm")) or 0) + dark
    state.set("hosp.fridge.warm", w)
    if w >= CFG.spoilHours * 60 then state.set("hosp.fridge.spoiled", true) end
  end
  state.set("hosp.gen.l", l); state.set("hosp.gen.t", now)
  return l
end

local function refreshPanel(mode, l)
  if not panel then return end
  local txt, col
  if mode == "mains" then
    txt = F("ho.panel.standby", math.floor(l + 0.5), r1(l / CFG.burnLph)); col = Color(0.8, 0.9, 1, 1)
  elseif mode == "gen" then
    txt = F("ho.panel.running", math.floor(l + 0.5), r1(l / CFG.burnLph))
    col = if l / CFG.burnLph <= CFG.lowHours then Color(1, 0.75, 0.2, 1) else Color(0.45, 1, 0.55, 1)
  else
    txt = L("ho.panel.empty"); col = Color(1, 0.35, 0.3, 1)
  end
  if txt ~= lastPanel then lastPanel = txt; panel.text = txt; panel.color = col end
end

local function apply()
  local l = settle()
  local mode = if not struck() then "mains" elseif l > 0 then "gen" else "dark"
  if mode ~= shown then
    shown = mode
    for _, e in ipairs(lights) do
      e.light.intensity = if mode == "mains" or (mode == "gen" and e.emergency) then e.orig else 0
    end
  end
  refreshPanel(mode, l)
end

-- every "Ceiling Light..." under the interior (asleep or not); "(Emergency)" in the name = on the generator's circuit
local function gather(root)
  local stack = { root.transform }
  while #stack > 0 do
    local t = table.remove(stack)
    for i = 0, t.childCount - 1 do
      local c = t:GetChild(i)
      local nm = c.name
      if string.sub(nm, 1, 13) == "Ceiling Light" then
        local l = c.gameObject:GetComponent("Light")
        if l then table.insert(lights, { light = l, orig = l.intensity, emergency = string.find(nm, "(Emergency)", 1, true) ~= nil }) end
      elseif c.childCount > 0 then
        table.insert(stack, c)
      end
    end
  end
end

function start()
  local s = go.Find("GameSession_Live")
  if s then
    tm = s:GetComponent("TimeManager"); state = s:GetComponent("SessionState"); inv = s:GetComponent("Inventory")
    loc = s:GetComponent("Localization"); karma = s:GetComponent("KarmaManager")
    local cfg = s:GetComponent("GameConfig")
    local t = cfg and cfg.tune("hospital")
    if t then for k, v in pairs(t) do CFG[k] = v end end
    local h = s.transform:Find("Session UI/HUD")
    hud = h and h.gameObject:GetComponent("Hud")
    local pcT = h and h:Find("PanelController")
    lp = pcT and pcT.gameObject:GetComponent("ListPanel")
  end
  local root = self.interior
  if not go.IsAlive(root) then root = go.Find("Interior - Hospital", true) end
  if root then gather(root) end
  if go.IsAlive(self.panelText) then panel = self.panelText:GetComponent("WorldText") end
  if tm then apply() end
end

-- the hospital has power: mains before the strike, the generator after it while there is diesel
function isOn() return not struck() or settle() > 0 end
function onGenerator() return struck() and settle() > 0 end
function litres() return settle() end
function hoursLeft() return settle() / CFG.burnLph end
function statusText()
  local l = settle()
  if not struck() then return F("ho.gen.standby", math.floor(l + 0.5), r1(l / CFG.burnLph)) end
  if l <= 0 then return L("ho.gen.empty") end
  return F("ho.gen.running", math.floor(l + 0.5), r1(l / CFG.burnLph))
end

-- the medicine fridge: "cold" while powered, "warm" without power, "spoiled" for good after spoilHours without power
function fridgeState()
  local l = settle()
  if state and state.has("hosp.fridge.spoiled") then return "spoiled" end
  return if not struck() or l > 0 then "cold" else "warm"
end
function fridgeText()
  local st = fridgeState()
  if st == "warm" then return F("ho.fridge.warm", r1((tonumber(state.get("hosp.fridge.warm")) or 0) / 60), CFG.spoilHours) end
  return L("ho.fridge." .. st)
end

local function setLitres(l)
  state.set("hosp.gen.l", l)
  if struck() then state.set("hosp.gen.t", tm.getElapsedMinutes()) end
  apply()
end

-- pours one diesel jerrycan from Aaron's bag into the tank: "ok" | "none" (no jerrycan) | "full"
function refuel()
  if not (state and inv) then return "none" end
  if inv.count("aaron", "diesel") < 1 then return "none" end
  local l = settle()
  if l + CFG.jerryLitres > CFG.tankLitres + 0.001 then return "full" end
  inv.remove("aaron", "diesel", 1)
  state.add("hosp.gen.refueled", 1)
  setLitres(l + CFG.jerryLitres)
  if karma and CFG.refuelKarma ~= 0 then karma.AddKarma(CFG.refuelKarma, "refuelled the hospital generator", false) end
  return "ok"
end

-- siphons one jerrycan of diesel out of the tank into Aaron's bag: "ok" | "low" (tank) | "heavy" (bag)
function siphon()
  if not (state and inv) then return "low" end
  local l = settle()
  if l < CFG.jerryLitres then return "low" end
  if not inv.canFit("aaron", "diesel", 1) then return "heavy" end
  inv.add("aaron", "diesel", 1)
  state.add("hosp.gen.siphoned", 1)
  setLitres(l - CFG.jerryLitres)
  if karma and CFG.siphonKarma ~= 0 then karma.AddKarma(CFG.siphonKarma, "siphoned the hospital generator", false) end
  return "ok"
end

local function fillMenu()
  lp.setSubtitle(statusText())
  lp.setRow(1, F("ho.gen.pour", CFG.jerryLitres), F("ho.gen.have", if inv then inv.count("aaron", "diesel") else 0))
  lp.setRow(2, F("ho.gen.siphon", CFG.jerryLitres), "")
  lp.hideRowsFrom(3)
  lp.setInfo(if menuInfo ~= "" then menuInfo else L("ho.gen.info"))
  lp.setButton(1, L("ho.gen.choose")); lp.setButton(4, L("ho.gen.leave"))
end

function openMenu()
  if not lp then return false end
  menu = true; menuInfo = ""
  lp.open("hospgen", L("i.generator"))
  lp.setSelected(1)
  fillMenu()
  return true
end
function isMenuOpen() return menu end

local function choose()
  local r
  if lp.getSelected() == 1 then r = refuel(); menuInfo = F("ho.gen.r." .. r, CFG.jerryLitres)
  else r = siphon(); menuInfo = F("ho.gen.s." .. r, CFG.jerryLitres) end
  if r == "ok" and hud then hud.showToast(menuInfo) end
  fillMenu()
end

-- tests
function litLights() local n = 0; for _, e in ipairs(lights) do if e.light.intensity > 0.01 then n += 1 end end; return n end
function emergencyLights() local n = 0; for _, e in ipairs(lights) do if e.emergency then n += 1 end end; return n end
function totalLights() return #lights end
function panelLine() return lastPanel end
function debugSetLitres(l) if state then setLitres(l) end end

function update()
  if menu then
    if not lp or lp.getOwner() ~= "hospgen" then
      menu = false
    else
      local e = lp.consumeEvent()
      if string.sub(e, 1, 4) == "row:" then lp.setSelected(math.clamp(tonumber(string.sub(e, 5)) or 1, 1, 2))
      elseif e == "up" then lp.setSelected(1)
      elseif e == "down" then lp.setSelected(2)
      elseif e == "btn:1" then choose()
      elseif e == "btn:4" or e == "close" then lp.close(); menu = false end
    end
  end
  timer -= Time.unscaledDeltaTime
  if timer > 0 then return end
  timer = 1
  if tm then apply() end
end
