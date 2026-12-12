-- MikkoCall: quest chain step 3-4 in the Outing scene, only when the shelter is Mikko's valve vault.
-- At the antenna mast (open sky) a charged sat phone reaches Mikko: a short dialogue, then he
-- checks the group. Exactly the five (Aaron, Diana, Hannah, Claire, Devon), all alive: he promises
-- a helicopter from day 15. More or fewer people: "I can only take five" (no way to abandon anyone).
-- From day 15 Aaron lights a flare on the landing zone and holds it (attacker waves) for
-- defendSeconds; the helicopter lands and the PERFECT ending plays.
-- System: Mikko's bunker - quest chain (outing side)
-- Inputs (inspector properties): mast, lz (view points), heli (helicopter root, hidden), flare (flare visual)
-- API (functions other scripts call): groupOk, groupCount, promised, phase, timeLeft, debugSkipDefense
-- Events / hooks: InspectionView owners "out_mast", "out_lz"; ListPanel owner "mikko_call"
-- Talks to: Combat, EndingUI, GameConfig, Hud, InspectionView, Inventory, ListPanel, Localization,
--   SessionState, ShelterManager, TimeManager; reads Save slot "outing_shelter" (ShelterSim)
-- Config keys read: tune("mikko"): heliDay, seats, crew, defendSeconds, waveEvery, waveSize, lzRadius
-- Session keys (SessionState): satphone.charged, heli.promised, heli.refused, quest.signal, quest.heli
properties = {
  mast = { type = GameObject },
  lz = { type = GameObject },
  heli = { type = GameObject },
  flare = { type = GameObject },
}
local view, lp, hud, loc, state, inv, tm, combat, sm, ending, T
local node = ""
local rows = {}
local ph = "idle"          -- idle, defend, landing, done
local left, waveT, heliT, rotor = 0, 0, 0, nil
local lzPos
local lastOwner = ""
local near = nil
local function L(k) return if loc then loc.t(k) else k end
local function F(k, ...) return if loc then loc.f(k, ...) else k end
local function sub(t, d) if hud then hud.showSubtitle(t, d or 4) end end
local function cfg(k, d) return (T and T[k]) or d end
local function day() return math.max(0, math.floor((tm.getElapsedMinutes() - tm.strikeMin()) / 1440)) end
local function quest(id, v)
  local cur = state.get("quest." .. id)
  if cur == "done" or cur == v then return end
  state.set("quest." .. id, v)
  if hud then hud.showToast(F(if v == "done" then "quest.doneT" else "quest.new", L("quest." .. id))) end
end
local function members()
  local d = Save.Read("outing_shelter")
  return (d and d.members) or {}
end
function groupCount() return #members() end
function groupOk()
  local list = members()
  local crew = cfg("crew", { "Aaron", "Diana", "Hannah", "Claire Bennett", "Devon" })
  if #list ~= cfg("seats", 5) or #list ~= #crew then return false end
  local want = {}
  for _, n in ipairs(crew) do want[n] = true end
  for _, m in ipairs(list) do
    if not m.alive or not want[m.name] then return false end
    want[m.name] = nil
  end
  return next(want) == nil
end
function promised() return state ~= nil and state.get("heli.promised") == "1" end
function phase() return ph end
function timeLeft() return left end
function debugSkipDefense() if ph == "defend" then left = 0.1 end end
-- test only: the shelter group as Save "outing_shelter" (the five, plus extra people), a charged
-- sat phone and two flares, mast and landing zone shown
function debugSetup(extra)
  local list = {}
  for _, n in ipairs(cfg("crew", {})) do table.insert(list, { name = n, alive = true, health = 100, dose = 0 }) end
  for i = 1, extra or 0 do table.insert(list, { name = if i == 1 then "Ray" else "Refugee " .. i, alive = true, health = 100, dose = 0 }) end
  Save.Write("outing_shelter", { members = list })
  state.set("satphone.charged", "1"); state.set("heli.promised", nil); state.set("heli.refused", nil)
  if inv then inv.add("aaron", "sat_phone", 1); inv.add("aaron", "road_flare", 2) end
  if self.mast then self.mast:SetActive(true) end
  if self.lz then self.lz:SetActive(true) end
  return #list
end

function start()
  local s = go.Find("GameSession_Live")
  if not s then return end
  loc = s:GetComponent("Localization"); state = s:GetComponent("SessionState"); inv = s:GetComponent("Inventory")
  tm = s:GetComponent("TimeManager"); combat = s:GetComponent("Combat"); sm = s:GetComponent("ShelterManager")
  local c = s:GetComponent("GameConfig"); T = c and c.tune("mikko")
  local h = s.transform:Find("Session UI/HUD")
  hud = h and h.gameObject:GetComponent("Hud")
  local pc = h and h:Find("PanelController")
  view = pc and pc.gameObject:GetComponent("InspectionView")
  lp = pc and pc.gameObject:GetComponent("ListPanel")
  ending = pc and pc.gameObject:GetComponent("EndingUI")
  if self.heli then self.heli:SetActive(false); rotor = self.heli.transform:Find("Rotor") end
  if self.flare then self.flare:SetActive(false) end
  if self.lz then lzPos = self.lz.transform.position end
end

local function hasPhone() return inv ~= nil and (inv.count("aaron", "sat_phone") > 0 or inv.count("shelter", "sat_phone") > 0) end

local NODES = {
  intro = { "call.m.intro", { { "call.a.alive", "explain" } } },
  explain = { "call.m.explain", { { "call.a.why", "why" } } },
  why = { "call.m.why", { { "call.a.out", "offer" } } },
  offer = { "call.m.offer", { { "call.a.group", "check" } } },
  yes = { "call.m.yes", { { "call.a.ready", "end" } } },
  no = { "call.m.no", { { "call.a.understand", "end" } } },
}
local function show(id)
  if id == "check" then id = if groupOk() then "yes" else "no" end
  if id == "end" then
    lp.close()
    if node == "yes" then
      state.set("heli.promised", "1"); state.set("heli.refused", nil); quest("heli", "found")
      sub(F("quest.heli.found", tostring(cfg("heliDay", 15))), 7)
    elseif node == "no" then
      state.set("heli.refused", "1"); sub(L("quest.heli.refused"), 6)
    end
    node = ""
    return
  end
  node = id
  local n = NODES[id]
  local text = if id == "no" then F(n[1], tostring(groupCount())) elseif id == "yes" then F(n[1], tostring(cfg("heliDay", 15))) else L(n[1])
  table.insert(rows, "Mikko : " .. text)
  while #rows > 8 do table.remove(rows, 1) end
  for i, r in ipairs(rows) do lp.setRow(i, r, "") end
  lp.hideRowsFrom(#rows + 1)
  for i = 1, 4 do lp.setButton(i, if n[2][i] then L(n[2][i][1]) else "") end
  lp.setInfo(L("call.info"))
end

local function openCall()
  if not hasPhone() then sub(L("call.nophone"), 4); return end
  if state.get("satphone.charged") ~= "1" then sub(L("call.flat"), 5); return end
  rows = {}
  lp.open("mikko_call", L("call.title"))
  quest("signal", "done")
  show("intro")
end

local function startDefense()
  if not promised() then sub(L(if state.get("heli.refused") == "1" then "quest.heli.refused" else "lz.idle"), 5); return end
  if day() < cfg("heliDay", 15) then sub(F("lz.early", tostring(cfg("heliDay", 15)), tostring(day())), 6); return end
  if not inv or inv.count("aaron", "road_flare") < 1 then sub(L("lz.noflare"), 5); return end
  inv.remove("aaron", "road_flare", 1)
  if self.flare then self.flare:SetActive(true) end
  ph = "defend"; left = cfg("defendSeconds", 180); waveT = 5
  sub(L("lz.start"), 6)
end

local function wave()
  if not combat or not lzPos then return end
  for i = 1, cfg("waveSize", 2) do
    local a = math.random() * math.pi * 2
    local r = 20 + math.random() * 6
    combat.spawnFaction(if i % 2 == 0 then "pistol" else "melee", lzPos.x + math.cos(a) * r, lzPos.y, lzPos.z + math.sin(a) * r, 55, L("cb.looter"), "looters", true)
  end
end

local function finish()
  ph = "done"
  state.set("ending.kind", "perfect"); state.set("quest.heli", "done")
  local crew = cfg("crew", {})
  state.set("group.alive", table.concat(crew, ","))
  if hud then hud.hideObjective() end
  if ending then ending.show("perfect") end
end

function update()
  if not view or not state then return end
  -- the Outing scene has no InteractionManager: the mast and the landing zone answer E themselves
  local pl = go.Find("Player")
  local busy = (lp ~= nil and lp.isOpen()) or view.isOpen() or ph ~= "idle"
  local tgt = nil
  if pl and not busy then
    local pp = pl.transform.position
    if self.mast and (self.mast.transform.position - pp).magnitude < 2.6 then tgt = "mast"
    elseif self.lz and (self.lz.transform.position - pp).magnitude < 3.5 then tgt = "lz" end
  end
  if tgt ~= near then
    near = tgt
    if hud then if tgt == "mast" then hud.showPrompt(L("mast.prompt")) elseif tgt == "lz" then hud.showPrompt(L("lz.prompt")) else hud.hidePrompt() end end
  end
  if near and Input.GetKeyDown("e") then
    local vault = sm ~= nil and sm.getChosen() == "valve_vault"
    local which = near
    near = nil
    if hud then hud.hidePrompt() end
    if which == "mast" then if vault then openCall() else sub(L("mast.idle"), 4) end
    elseif not vault then sub(L("lz.idle"), 4) else startDefense() end
  end
  if lp and lp.getOwner() == "mikko_call" and node ~= "" then
    local e = lp.consumeEvent()
    while e ~= "" do
      local b = string.match(e, "^btn:(%d)$")
      local n = NODES[node]
      if b and n and n[2][tonumber(b)] then table.insert(rows, "Aaron : " .. L(n[2][tonumber(b)][1])); show(n[2][tonumber(b)][2]); break end
      if e == "close" then lp.close(); node = ""; break end
      e = lp.consumeEvent()
    end
  end
  local dt = Time.deltaTime
  if ph == "defend" then
    local p = go.Find("Player")
    local near = p ~= nil and lzPos ~= nil and (p.transform.position - lzPos).magnitude <= cfg("lzRadius", 14)
    if near then left -= dt end
    waveT -= dt
    if waveT <= 0 then waveT = cfg("waveEvery", 45); wave() end
    if hud then hud.showObjective(if near then F("lz.hold", string.format("%d:%02d", math.floor(math.max(0, left) / 60), math.floor(math.max(0, left)) % 60)) else L("lz.back")) end
    if left <= 0 then
      ph = "landing"; heliT = 0
      if self.heli and lzPos then self.heli:SetActive(true); self.heli.transform.position = lzPos + Vector3(0, 40, -30) end
      sub(L("lz.heli"), 8)
    end
  elseif ph == "landing" then
    heliT += dt
    local k = math.min(1, heliT / 10)
    k = k * k * (3 - 2 * k)
    if self.heli and lzPos then self.heli.transform.position = lzPos + Vector3(0, 40 * (1 - k) + 0.1, -30 * (1 - k) + 4) end
    if rotor then rotor.localEulerAngles = Vector3(0, (heliT * 900) % 360, 0) end
    if heliT >= 12 then finish() end
  elseif ph == "done" and rotor then
    rotor.localEulerAngles = Vector3(0, (Time.unscaledTime * 900) % 360, 0)
  end
end
