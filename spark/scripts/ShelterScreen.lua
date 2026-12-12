-- ShelterScreen: what the player sees and does in the shelter. Dashboard on the left; keys:
-- T group & tasks, O outing, K crafting, Space speed (x1 / x10 / x60), L leave for the triage
-- center (from day 14). Events (refugees, looters, a death) open a choice and pause time.
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Shelter simulation
-- Inputs (inspector properties): dashboard (Text), hints (Text), people (GameObject)
-- API (functions other scripts call): asthmaActive
-- Events / hooks: none
-- Talks to: BarterUI, ClueManager, EndingUI, FalloutWind, Hud, ListPanel, Localization, RoadTrip, SceneLoader,
--   SessionState, ShelterSim, TimeManager
-- Config keys read: none
-- Session keys (SessionState): journey.leaveDay, outing.diana
-- ──────────────────────────────────────────────────
properties = {
  dashboard = { type = Text },
  hints = { type = Text },
  people = { type = GameObject },    -- children: figures shown for living members
}
local sim, lp, loc, ending, loader, state, hud
local speeds = { 1, 10, 60 }
local speedIdx = 2
local modal = ""
local eventArg = ""
local timer = 0
local SPOT_LIST = { "houses", "store", "pharmacy", "creek", "cache" }
local TRAPS = { "spike_pit", "nail_board", "spring_pole", "can_alarm", "barricade" }
local RECIPES = { "kap", "kap_filter", "vent", "hydro", "toilet", "shield", "kfm", "heater", "filter", "radio_power", "rain" }
-- the list panel has 10 rows: the pump row shows "build" until it exists, then "replace filter"
local function recipeList()
  local o = {}
  for _, rc in ipairs(RECIPES) do
    local kap = sim and sim.hasFlag("kap")
    if not ((rc == "kap" and kap) or (rc == "kap_filter" and not kap)) then table.insert(o, rc) end
  end
  return o
end

local function L(k) return if loc then loc.t(k) else k end
local function setSpeed() Time.timeScale = if modal ~= "" then 0 else speeds[speedIdx] end

local function openModal(m, title)
  modal = m
  lp.open(m, title)
  setSpeed()
end
local function closeModal() lp.close(); modal = ""; setSpeed() end

local function showMembers()
  for i = 1, math.min(10, sim.memberCount()) do
    local p = string.split(sim.memberLine(i), "|")
    local alive = p[7] == "true"
    lp.setRow(i, p[1] .. (if sim.memberVest(p[1]) > 0 then "  · " .. L("vest.tag") else "") .. (if p[4] ~= "" then "  (" .. L("ill." .. p[4]) .. ")" else "") .. (if p[8] and p[8] ~= "" and p[8] ~= "none" then "  · " .. L("skill." .. p[8]) else ""),
      if alive then string.format("%s %s · %s %s · %s mSv · %s", L("sim.hp"), p[2], L("sim.mo"), p[3], p[6], L("task." .. p[5])) else L("sim.dead"))
  end
  lp.hideRowsFrom(math.min(10, sim.memberCount()) + 1)
end

local asthmaWho, asthmaT = "", 0
local function refreshModal()
  if modal == "sh_members" then
    lp.setSubtitle(L("sim.tasksHint")); showMembers(); lp.setInfo(L("sim.tasksInfo") .. "\n" .. L("vest.hint")); lp.setButton(4, L("shop.close"))
  elseif modal == "sh_out" then
    local cm2 = go.Find("GameSession_Live"):GetComponent("ClueManager")
    lp.setSubtitle(if cm2.getFlag("rad_meter") then string.format(L("sim.rateOut"), sim.doseRateOutside()) else L("sim.dash.noMeter"))
    local nSpots = if sim.hasFlag("cache") and not sim.hasFlag("cacheDone") then 5 else 4
    for i = 1, nSpots do local s = SPOT_LIST[i]; lp.setRow(i, L("sim.spot." .. s), L("sim.spotd." .. s)) end
    lp.hideRowsFrom(nSpots + 1)
    local fwO = go.Find("GameSession_Live"):GetComponent("FalloutWind")
    lp.setInfo(L("sim.outInfo") .. (if fwO then "\n" .. fwO.outingLine() else ""))
    lp.setButton(1, L("sim.go2")); lp.setButton(2, L("sim.go4")); lp.setButton(4, L("shop.close"))
  elseif modal == "sh_craft" then
    lp.setSubtitle("")
    local rl = recipeList()
    for i, rc in ipairs(rl) do lp.setRow(i, L("sim.r." .. rc), if rc == "hydro" then sim.hydroLine() elseif sim.craftDone(rc) then L("sim.done") else L("sim.need." .. rc)) end
    lp.hideRowsFrom(#rl + 1)
    lp.setInfo(L("sim.craftInfo")); lp.setButton(1, L("sim.craft")); lp.setButton(4, L("shop.close"))
  elseif modal == "sh_traps" then
    local needSel = ""
    local function spotOf(t) local st = go.Find("GameSession_Live"):GetComponent("SessionState"); return tonumber(st.get("trap.spot." .. t) or ({ nail_board = 1, spike_pit = 2, spring_pole = 3, can_alarm = 6, barricade = 1 })[t] or 1) or 1 end
    lp.setSubtitle(L(if sim.isGroupTold() then "trap.told" else "trap.notTold"))
    for i, t in ipairs(TRAPS) do
      local ids = {}
      for it in string.gmatch(sim.trapNeeds(t), "[^,]+") do table.insert(ids, L("item." .. it)) end
      local need = table.concat(ids, ", ")
      lp.setRow(i, L("trap." .. t), L("trap.st." .. sim.trapState(t)) .. "  ·  " .. L("trap.spot." .. spotOf(t)))
      if i == lp.getSelected() then needSel = need end
    end
    lp.hideRowsFrom(#TRAPS + 1)
    lp.setInfo((if needSel ~= "" then L("trap.needs") .. needSel .. "\n" else "") .. L("trap.info"))
    lp.setButton(1, L("trap.do")); lp.setButton(2, L(if sim.isGroupTold() then "trap.untell" else "trap.tell")); lp.setButton(3, L("trap.move")); lp.setButton(4, L("shop.close"))
  elseif modal == "sh_leave" then
    lp.setSubtitle(string.format(L("sim.rateOut"), sim.doseRateOutside()))
    lp.hideRowsFrom(1)
    local fwL = go.Find("GameSession_Live"):GetComponent("FalloutWind")
    lp.setInfo(L("sim.leaveInfo") .. (if fwL then "\n" .. fwL.forecastText() else ""))
    lp.setButton(1, L("sim.leaveNow")); lp.setButton(4, L("sim.stay"))
  elseif modal == "ev_refugees" then
    lp.setSubtitle(""); lp.hideRowsFrom(1); lp.setInfo(L("sim.ev.refugees"))
    lp.setButton(1, L("sim.accept")); lp.setButton(2, L("sim.refuse"))
  elseif modal == "ev_radio" then
    local tmR = go.Find("GameSession_Live"):GetComponent("TimeManager")
    local hr = tmR.getHourFloat()
    -- an EAS message: event code, the machine-generated sentence (also the crawl), then the spoken message
    local CODES = { eas = "SPW", stay = "SPW", water = "CDW", ki_end = "CEM", corridor = "CEM", move = "EVI", triage = "CEM", wind = "CDW" }
    local code = CODES[eventArg] or "CEM"
    local locR = go.Find("GameSession_Live"):GetComponent("Localization")
    local en = locR and locR.getLanguage() == "en"
    local function clock(h)
      local hh, mm = math.floor(h) % 24, math.floor((h % 1) * 60)
      if en then return string.format("%02d:%02d %s", (hh % 12 == 0) and 12 or hh % 12, mm, if hh < 12 then "AM" else "PM") end
      return string.format("%02d H %02d", hh, mm)
    end
    local evName = L("eas.ev." .. code)
    -- English decoders say "AN" before a vowel ("AN IMMEDIATE EVACUATION")
    local evIn = if en and string.find(evName, "^[AEIOU]") then "N " .. evName else " " .. evName
    local machine = string.format(L("eas.machine"), if en then evIn else evName, clock(hr), clock(hr + 6))
    local meta = string.format(L("eas.meta"), evName, code, 14 + tmR.getDaysElapsed())
    lp.openText("ev_radio", "eas", L("bc.eas"), meta, machine .. "\n\n" .. L("eas.body." .. eventArg), machine)
  elseif modal == "ev_asthma" then
    lp.setSubtitle(asthmaWho); lp.hideRowsFrom(1)
    lp.setInfo(string.format(L("asth.info"), math.ceil(asthmaT)))
    lp.setButton(1, string.format(L("asth.rescue"), sim.rescueLeft())); lp.setButton(2, L("asth.calm")); lp.setButton(3, ""); lp.setButton(4, "")
  elseif modal == "ev_looters" then
    lp.setSubtitle(""); lp.hideRowsFrom(1)
    if eventArg == "ask" then
      lp.setInfo(L("sim.ev.looters.ask"))
      lp.setButton(1, L("sim.def.barricade")); lp.setButton(2, L("sim.def.negotiate")); lp.setButton(3, L("sg.defendLive")); lp.setButton(4, L("sim.def.hide"))
    else
      lp.setInfo(L("sim.ev.looters." .. eventArg)); lp.setButton(1, "OK"); lp.setButton(2, ""); lp.setButton(3, ""); lp.setButton(4, "")
    end
  elseif modal == "ev_death" then
    lp.setSubtitle(eventArg)
    local opts = string.split(sim.bodyOptions(), ",")
    for i, o in ipairs(opts) do lp.setRow(i, L("sim.body.o." .. o), if sim.canBody(o) then L("sim.body.d." .. o) else L("sim.body.no." .. o)) end
    lp.hideRowsFrom(#opts + 1)
    lp.setInfo(L("sim.ev.death")); lp.setButton(1, L("sim.body.choose")); lp.setButton(2, ""); lp.setButton(3, ""); lp.setButton(4, "")
  elseif modal == "ev_diana" then
    lp.setSubtitle(eventArg); lp.hideRowsFrom(1); lp.setInfo(L("sim.diana.ask"))
    lp.setButton(1, L("sim.diana.tell")); lp.setButton(2, L("sim.diana.hide")); lp.setButton(3, ""); lp.setButton(4, "")
  end
end

local function leave()
  closeModal()
  modal = "leaving"
  Time.timeScale = 1
  if state then state.set("journey.leaveDay", sim.getDay()) end
  sim.saveState()
  local rt = go.Find("GameSession_Live"):GetComponent("RoadTrip")
  local w, f = sim.tripWater(), sim.tripFood()
  if rt then rt.begin(sim.getDay(), w, f) elseif loader then loader.load("Road1_SouthTacoma") end
end

function start()
  local s = go.Find("GameSession_Live")
  if s then
    loc = s:GetComponent("Localization"); loader = s:GetComponent("SceneLoader"); state = s:GetComponent("SessionState")
    local pc = s.transform:Find("Session UI/HUD/PanelController")
    lp = pc and pc.gameObject:GetComponent("ListPanel")
    ending = pc and pc.gameObject:GetComponent("EndingUI")
    local h = s.transform:Find("Session UI/HUD")
    hud = h and h.gameObject:GetComponent("Hud")
    if hud then hud.setMinimapVisible(false); hud.hideObjective() end
  end
  sim = go:GetComponent("ShelterSim")
  setSpeed()
end

local nameLabels = nil
local function dashboard()
  -- test-mode stand-ins carry each member's name
  if not nameLabels then
    nameLabels = {}
    local people = go.Find("People")
    if people then for i = 1, 8 do local m = people.transform:Find("Member " .. i); local lb = m and m:Find("StandIn/Label"); nameLabels[i] = lb and lb.gameObject:GetComponent("WorldText") end end
  end
  for i = 1, 8 do
    local wt = nameLabels[i]
    if wt then local line = sim.memberLine(i); local nm = if line and line ~= "" then string.match(line, "^([^|]+)") else nil; if nm then wt.text = nm end end
  end
  local lines = {}
  table.insert(lines, string.format(L("sim.dash.day"), sim.getDay(), sim.maxDays(), speeds[speedIdx]))
  table.insert(lines, string.format(L("sim.dash.group"), sim.aliveCount(), sim.memberCount()))
  local fw = go.Find("GameSession_Live"):GetComponent("FalloutWind")
  if fw then table.insert(lines, fw.forecastText()) end
  -- KI guidance: the radio alert (with a radio or power) or Hannah's advice says when
  local cmK = go.Find("GameSession_Live"):GetComponent("ClueManager")
  local told = sim.kiOrdered() or (cmK and cmK.getFlag("ki_advice"))
  if sim.kiAlertActive() and told then table.insert(lines, string.format(L("ki.dash"), sim.kiTablets())) end
  table.insert(lines, string.format(L("sim.dash.water"), sim.pool_("water"), sim.daysOf("water")))
  table.insert(lines, string.format(L("sim.dash.food"), sim.daysOf("food"), sim.pool_("foodRaw")))
  table.insert(lines, string.format(L("sim.dash.fuel"), sim.pool_("fuel"), sim.pool_("gen"), sim.pool_("power")))
  table.insert(lines, string.format(L("sim.dash.cook"), L("sim.cook." .. sim.cookSource())))
  table.insert(lines, string.format(L("sim.dash.hyg"), sim.daysOf("hygiene"), sim.pool_("meds"), sim.pool_("inhaler")))
  table.insert(lines, string.format(L("sim.dash.filter"), sim.pool_("filter"), sim.pool_("dirty")))
  table.insert(lines, string.format(L("sim.dash.air"), math.floor(sim.getAir()), L(if sim.hasFlag("kap") and sim.getKapFilter() > 20 then "sim.dash.pumpOn" else "sim.dash.pumpOff")))
  if sim.hydroStage() ~= "none" then table.insert(lines, L("sim.r.hydro") .. " : " .. sim.hydroLine()) end
  local s = go.Find("GameSession_Live")
  local cm = s and s:GetComponent("ClueManager")
  if cm and cm.getFlag("rad_meter") then table.insert(lines, string.format(L("sim.dash.rad"), sim.doseRateOutside(), sim.doseRateInside(), sim.getPF()))
  else table.insert(lines, L("sim.dash.noMeter")) end
  table.insert(lines, string.format(L("trap.dash"), sim.armedCount()))
  table.insert(lines, "")
  for i = 1, 6 do local l = sim.logLine(i); if l ~= "" then table.insert(lines, l) end end
  self.dashboard.text = table.concat(lines, "\n")
  if hud then hud.setMinimapVisible(false) end
  self.hints.text = L(if sim.getDay() >= 14 then "sim.hints2" else "sim.hints") .. "  ·  " .. L("trap.key")
  if self.people then
    local t = self.people.transform
    for i = 0, t.childCount - 1 do
      local p = string.split(sim.memberLine(i + 1), "|")
      t:GetChild(i).gameObject:SetActive(p[7] == "true")
    end
  end
end

function asthmaActive() return modal == "ev_asthma" and asthmaT > 0 end
function update()
  -- the full-width EAS alert covers the dashboard: hide the dashboard panel while it is open
  if self.dashboard and lp then
    local panelD = self.dashboard.transform.parent.gameObject
    local hideD = lp.isOpen() and lp.getOwner() == "ev_radio"
    if panelD.activeSelf == hideD then panelD:SetActive(not hideD) end
  end
  if not sim or not lp then return end
  -- once the group has left, or outside the shelter scene, this screen does nothing
  if modal == "leaving" or SceneManager.GetActiveScene().name ~= "Shelter" then return end
  timer = timer - Time.unscaledDeltaTime
  if timer <= 0 then timer = 0.3; if self.dashboard then dashboard() end end
  if modal == "" then
    if sim.aliveCount() == 0 then if ending then ending.show("dead_shelter") end; modal = "end"; return end
    if sim.getDay() >= sim.maxDays() then leave(); return end
    local ev = sim.nextEvent()
    if ev == "refugees" then openModal("ev_refugees", L("sim.t.refugees")); refreshModal(); return
    elseif ev == "looters" then eventArg = "ask"; openModal("ev_looters", L("sim.t.looters")); refreshModal(); return
    elseif string.sub(ev, 1, 6) == "radio:" then
      eventArg = string.sub(ev, 7)
      openModal("ev_radio", L("bc.title")); refreshModal(); return
    elseif string.sub(ev, 1, 7) == "asthma:" then
      asthmaWho = string.sub(ev, 8); asthmaT = 15
      openModal("ev_asthma", L("asth.title")); refreshModal(); return
    elseif string.sub(ev, 1, 7) == "trader:" then
      local pcT = go.Find("GameSession_Live").transform:Find("Session UI/HUD/PanelController")
      local bt = pcT and pcT.gameObject:GetComponent("BarterUI")
      if bt then modal = "barter"; setSpeed(); bt.open(string.sub(ev, 8), L("bt.t." .. string.sub(ev, 8))) end
      return
    elseif string.sub(ev, 1, 6) == "death:" then eventArg = string.sub(ev, 7); openModal("ev_death", L("sim.t.death")); refreshModal(); return end
    if lp.isOpen() then return end
    if Input.GetKeyDown("Space") then speedIdx = speedIdx % #speeds + 1; setSpeed() end
    if Input.GetKeyDown("t") then openModal("sh_members", L("sim.t.members")); refreshModal() end
    if Input.GetKeyDown("o") then openModal("sh_out", L("sim.t.outing")); refreshModal() end
    if Input.GetKeyDown("k") then openModal("sh_craft", L("sim.t.craft")); refreshModal() end
    if Input.GetKeyDown("j") then openModal("sh_traps", L("trap.title")); refreshModal() end
    -- I: potassium iodide for the children (today)
    if Input.GetKeyDown("i") then local r = sim.giveKI(); if hud then hud.showSubtitle(L("ki.r." .. r), 3) end end
    -- D: Diana comes along on the next outing (or stays)
    if Input.GetKeyDown("d") and state then local on = not (state.get("outing.diana") == true); state.set("outing.diana", on); if hud then hud.showSubtitle(L(if on then "out.dianaOn" else "out.dianaOff"), 2.5) end end
    -- A: Aaron goes out himself through the airlock (playable outing)
    if Input.GetKeyDown("a") and sim then sim.goOutside(); if loader then loader.load("Outing") end end
    if Input.GetKeyDown("l") and sim.getDay() >= 14 then openModal("sh_leave", L("sim.t.leave")); refreshModal() end
    return
  end
  if modal == "end" then return end
  if modal == "barter" then if not lp.isOpen() then modal = ""; setSpeed() end; return end
  if modal == "ev_asthma" then
    -- the clock runs in real time: act or she suffers a severe attack
    asthmaT -= Time.unscaledDeltaTime
    local e = lp.consumeEvent()
    if e == "btn:1" or e == "btn:2" or asthmaT <= 0 then
      sim.treatAsthma(asthmaWho, if e == "btn:1" then "rescue" elseif e == "btn:2" then "calm" else "none")
      closeModal(); return
    end
    refreshModal(); return
  end
  local e = lp.consumeEvent()
  -- V in the members list: give a bulletproof vest (stockroom, or a spare one in Aaron's bag) to the selected person
  if modal == "sh_members" and Input.GetKeyDown("v") then
    local r = sim.giveVest(lp.getSelected())
    if hud then hud.showSubtitle(L("vest.give." .. r), 3) end
    refreshModal()
  end
  while e ~= "" do
    local sel = lp.getSelected()
    if string.sub(e, 1, 4) == "row:" then sel = tonumber(string.sub(e, 5)) end
    if e == "up" then lp.setSelected(math.max(1, sel - 1)) elseif e == "down" then lp.setSelected(math.min(10, sel + 1)) end
    if modal == "sh_members" then
      if string.sub(e, 1, 4) == "row:" then sim.cycleTask(sel) end
      if e == "btn:4" or e == "close" then closeModal(); return end
    elseif modal == "sh_out" then
      if e == "btn:1" or e == "btn:2" then
        local spot = SPOT_LIST[sel] or "houses"
        sim.outing(1, spot, if e == "btn:1" then 2 else 4)
        closeModal(); return
      end
      if e == "btn:4" or e == "close" then closeModal(); return end
    elseif modal == "sh_craft" then
      if e == "btn:1" then local ok = sim.craft(recipeList()[sel] or "filter"); if not ok then lp.setInfo(L("sim.cantCraft")) else closeModal(); return end end
      if e == "btn:4" or e == "close" then closeModal(); return end
    elseif modal == "sh_traps" then
      if e == "btn:1" then local res = sim.setTrap(TRAPS[sel] or "can_alarm"); if res ~= "ok" and hud then hud.showSubtitle(L("trap.r." .. res), 3) end end
      if e == "btn:2" then sim.setGroupTold(not sim.isGroupTold()) end
      if e == "btn:3" then
        -- move the selected trap to the next spot around the entrance
        local st = go.Find("GameSession_Live"):GetComponent("SessionState")
        local t = TRAPS[sel] or "can_alarm"
        local cur = tonumber(st.get("trap.spot." .. t) or ({ nail_board = 1, spike_pit = 2, spring_pole = 3, can_alarm = 6, barricade = 1 })[t] or 1) or 1
        st.set("trap.spot." .. t, cur % 6 + 1)
      end
      if e == "btn:4" or e == "close" then closeModal(); return end
    elseif modal == "sh_leave" then
      if e == "btn:1" then leave(); return end
      if e == "btn:4" or e == "close" then closeModal(); return end
    elseif modal == "ev_radio" then
      if e == "btn:1" or e == "close" then closeModal(); return end
    elseif modal == "ev_refugees" then
      if e == "btn:1" or e == "btn:2" then sim.acceptRefugees(e == "btn:1"); closeModal(); return end
    elseif modal == "ev_looters" then
      if eventArg == "ask" and e == "btn:3" then sim.goSiege(); closeModal(); if loader then loader.load("Siege") end; return
      elseif eventArg == "ask" and string.sub(e, 1, 4) == "btn:" then
        eventArg = if sim.defend(({ ["btn:1"] = "barricade", ["btn:2"] = "negotiate", ["btn:3"] = "fight", ["btn:4"] = "hide" })[e] or "hide") == "ok" then "repelled" else "robbed"
      elseif e == "btn:1" then closeModal(); return end
    elseif modal == "ev_death" then
      if e == "btn:1" then
        local opts = string.split(sim.bodyOptions(), ",")
        if not sim.handleBody(opts[sel] or "bury") then if hud then hud.showSubtitle(L("sim.body.cant"), 3) end
        elseif sim.dianaPresent(eventArg) then openModal("ev_diana", L("sim.t.diana")); refreshModal(); return
        else closeModal(); return end
      end
    elseif modal == "ev_diana" then
      if e == "btn:1" or e == "btn:2" then sim.tellDiana(e == "btn:1"); closeModal(); return end
    end
    refreshModal()
    e = lp.consumeEvent()
  end
end
