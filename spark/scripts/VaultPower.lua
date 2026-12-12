-- VaultPower: quest chain step 1, "Backup power", in Mikko's Valve Vault 9. The sealed inner room
-- is dead until the Cold War switchboard is repaired in its close-up (InspectionView owner
-- "vault_switch"), following the wiring diagram taped inside the panel door:
--   1) with a source running (diesel generator or solar array) the panel is live: open the main
--      disconnect and check it with the voltage tester before touching anything (else: shock);
--      with no source running there is no current and no risk, but a source must run at the end;
--   2) drag the loose wires to their terminals: black and red to the brass L1 / L2, white to the
--      silver N bar, green to the green G bar;
--   3) click each fuse holder to fit a cartridge fuse of the rating on the diagram (F1 30 A,
--      F2 20 A, F3 15 A): too small blows, too big overheats and sparks;
--   4) close the main switch: lights + inner door if all is right, sparks and a hint if not.
-- Also runs the generator ("vault_gen"), solar ("vault_solar") and sat-phone charger
-- ("vault_charger") close-ups.
-- System: Mikko's bunker (Valve Vault 9) - quest chain
-- Inputs (inspector properties): board (panel root), lights (lights shown with power), sparks (burst),
--   room (object carrying MikkoRoom)
-- API (functions other scripts call): isPowered, sourceOn, isGenOn, isSolarOn, wireAt, fuseIn,
--   isMainClosed, wasTested
-- Events / hooks: InspectionView events hit:main, hit:tester, hit:f1..3, hit:diagram, hit:gen,
--   hit:solar, hit:charge; raw mouse drag on "wire_*" colliders
-- Talks to: Combat, GameConfig, Hud, InspectionView, Inventory, Localization, MikkoRoom, SessionState
-- Config keys read: tune("mikko"): shockDamage, fuseNeed
-- Session keys (SessionState): vault.gen, vault.solar, mikko.power, sw.wire.*, sw.fuse.*, sw.main,
--   satphone.charged, quest.power, quest.safe
properties = {
  board = { type = GameObject },
  lights = { type = GameObject },
  sparks = { type = GameObject },
  room = { type = GameObject },
}
local view, hud, loc, state, inv, combat, camC, T, mikko
local WIRES = { "black", "red", "white", "green" }
local TERMS = { "L1", "L2", "N", "G" }
local CYCLE = { 30, 20, 15, 60, 0 }   -- fuse ratings tried in turn when clicking a holder; 0 = empty
local wireEnd, wireBody, wireRoot, termPos = {}, {}, {}, {}
local wireAt = {}
local fuses = { 0, 0, 0 }
local fuseLabel = {}
local mainClosed = true
local tested, testedSig = false, ""
local dragging = nil
local boardX = 0
local mainHandle, lamp
local sparkT = 0
local lastOwner = ""
local openedAt = 0
local function L(k) return if loc then loc.t(k) else k end
local function F(k, ...) return if loc then loc.f(k, ...) else k end
local function sub(text, d) if hud then hud.showSubtitle(text, d or 4) end end
local function need(i) return (T and T.fuseNeed and T.fuseNeed[i]) or ({ 30, 20, 15 })[i] end

function isGenOn() return state ~= nil and state.get("vault.gen") == "1" end
function isSolarOn() return state ~= nil and state.get("vault.solar") == "1" end
function sourceOn() return isGenOn() or isSolarOn() end
function isPowered() return state ~= nil and state.get("mikko.power") == "1" end
function wireAtOf(w) return wireAt[w] or "" end
function fuseIn(i) return fuses[i] or 0 end
function isMainClosed() return mainClosed end
function wasTested() return tested end
local function sig() return (if isGenOn() then "g" else "") .. (if isSolarOn() then "s" else "") end

local function quest(id, v)
  if not state then return end
  local cur = state.get("quest." .. id)
  if cur == "done" or cur == v then return end
  state.set("quest." .. id, v)
  if hud then hud.showToast(F(if v == "done" then "quest.doneT" else "quest.new", L("quest." .. id))) end
end

local function save()
  if not state then return end
  for _, w in ipairs(WIRES) do state.set("sw.wire." .. w, wireAt[w] or "") end
  for i = 1, 3 do state.set("sw.fuse." .. i, fuses[i]) end
  state.set("sw.main", if mainClosed then "closed" else "open")
end

local function refresh()
  if mainHandle then mainHandle.localEulerAngles = Vector3(0, 0, if mainClosed then 0 else 70) end
  for i = 1, 3 do
    local f = fuseLabel[i]
    local wt = f and f.gameObject:GetComponent("WorldText")
    if wt then wt.text = "F" .. i .. "  " .. (if fuses[i] > 0 then fuses[i] .. " A" else "-") end
  end
  local on = isPowered() and sourceOn() and mainClosed
  if lamp then lamp.gameObject:SetActive(on) end
  if self.lights then self.lights:SetActive(isPowered()) end
end

local function burst()
  if self.sparks then self.sparks:SetActive(true) end
  sparkT = 0.7
end

local function layWires()
  for _, w in ipairs(WIRES) do
    local e, body, r = wireEnd[w], wireBody[w], wireRoot[w]
    if e and body and r then
      local a, b = r.position, e.position
      local d = b - a
      local len = d.magnitude
      body.position = (a + b) * 0.5
      if len > 0.001 then body.rotation = Quaternion.LookRotation(d) end
      body.localScale = Vector3(0.012, 0.012, math.max(0.01, len))
    end
  end
end

function start()
  local s = go.Find("GameSession_Live")
  if not s then return end
  loc = s:GetComponent("Localization"); state = s:GetComponent("SessionState"); inv = s:GetComponent("Inventory")
  combat = s:GetComponent("Combat")
  local cfg = s:GetComponent("GameConfig"); T = cfg and cfg.tune("mikko")
  local h = s.transform:Find("Session UI/HUD")
  hud = h and h.gameObject:GetComponent("Hud")
  view = h and h:Find("PanelController").gameObject:GetComponent("InspectionView")
  mikko = self.room and self.room:GetComponent("MikkoRoom")
  local b = self.board and self.board.transform
  if b then
    for _, w in ipairs(WIRES) do
      wireEnd[w] = b:Find("wire_" .. w); wireBody[w] = b:Find("Wire Body " .. w); wireRoot[w] = b:Find("Wire Root " .. w)
    end
    for _, t in ipairs(TERMS) do local o = b:Find("term_" .. t); if o then termPos[t] = o.position end end
    for i = 1, 3 do fuseLabel[i] = b:Find("Fuse Label " .. i) end
    mainHandle = b:Find("Main Handle"); lamp = b:Find("Power Lamp")
    local pb = b:Find("Panel Board"); if pb then boardX = pb.position.x + 0.03 end
  end
  if state then
    for _, w in ipairs(WIRES) do
      local t = state.get("sw.wire." .. w)
      if t and t ~= "" and termPos[t] then wireAt[w] = t; if wireEnd[w] then wireEnd[w].position = termPos[t] + Vector3(0.02, 0, 0) end end
    end
    for i = 1, 3 do fuses[i] = tonumber(state.get("sw.fuse." .. i) or 0) or 0 end
    if state.get("sw.main") == "open" then mainClosed = false end
  end
  if self.sparks then self.sparks:SetActive(false) end
  refresh(); layWires()
end

local function safeToTouch()
  if not sourceOn() then return true end
  return (not mainClosed) and tested and testedSig == sig()
end

local function shock()
  if combat then combat.hurtAaron((T and T.shockDamage) or 20, false, "shock") end
  sub(L(if mainClosed then "sw.shock.live" else "sw.shock.untested"), 5)
  burst()
end

local function owned(r) return if inv then inv.count("aaron", "fuse_" .. r .. "a") else 0 end
local function placedElsewhere(r, i) local n = 0; for j = 1, 3 do if j ~= i and fuses[j] == r then n += 1 end end; return n end

local function cycleFuse(i)
  local any = false
  for _, r in ipairs(CYCLE) do if r > 0 and owned(r) > 0 then any = true end end
  if not any and fuses[i] == 0 then sub(L("sw.nofuse"), 5); return end
  local idx = 5
  for k, r in ipairs(CYCLE) do if r == fuses[i] then idx = k end end
  for step = 1, #CYCLE do
    local r = CYCLE[(idx + step - 1) % #CYCLE + 1]
    if r == 0 or owned(r) - placedElsewhere(r, i) > 0 then
      fuses[i] = r
      sub(if r > 0 then F("sw.fuse.in", tostring(r), tostring(i)) else F("sw.fuse.out", tostring(i)), 3)
      break
    end
  end
  save(); refresh()
end

local function test()
  if sourceOn() and mainClosed then tested = false; sub(L("sw.test.live"), 5)
  else tested = true; testedSig = sig(); sub(L(if sourceOn() then "sw.test.dead" else "sw.test.nosource"), 5) end
end

local function closeMain()
  mainClosed = true
  save(); refresh()
  if not sourceOn() then sub(L("sw.nosource"), 6); return end
  local b, r = wireAt.black, wireAt.red
  local bad = nil
  if b ~= "L1" and b ~= "L2" then bad = "black"
  elseif (r ~= "L1" and r ~= "L2") or r == b then bad = "red"
  elseif wireAt.white ~= "N" then bad = "white"
  elseif wireAt.green ~= "G" then bad = "green" end
  if bad then burst(); sub(L("sw.bad." .. bad), 7); return end
  for i = 1, 3 do
    local n = need(i)
    if fuses[i] == 0 then sub(F("sw.fuse.empty", tostring(i), tostring(n)), 6); return end
    if fuses[i] < n then
      local was = fuses[i]
      if inv then inv.remove("aaron", "fuse_" .. was .. "a", 1) end
      fuses[i] = 0; save(); refresh(); burst()
      sub(F("sw.fuse.blow", tostring(was), tostring(i), tostring(n)), 7); return
    end
    if fuses[i] > n then burst(); sub(F("sw.fuse.hot", tostring(i), tostring(fuses[i]), tostring(n)), 7); return end
  end
  -- everything right: the fuses stay in the panel
  for i = 1, 3 do if inv then inv.remove("aaron", "fuse_" .. fuses[i] .. "a", 1) end end
  state.set("mikko.power", "1")
  quest("power", "done"); quest("safe", "found")
  if mikko then mikko.setPowered(true) end
  refresh()
  sub(L("sw.ok"), 7)
end

local function mouseHit()
  if not camC then local c = go.Find("Camera"); camC = c and c:GetComponent("Camera") end
  if not camC then return nil end
  local m = Input.mousePosition
  return camC:ScreenPointRaycast(m.x, m.y, 8)
end

local function switchboard(dt)
  if Time.unscaledTime - openedAt < 0.75 then return end
  local e = view.consumeEvent()
  while e ~= "" do
    local blocked = isPowered() and not (e == "hit:diagram")
    if blocked then sub(L("sw.done"), 3)
    elseif e == "hit:main" then
      if mainClosed then mainClosed = false; save(); refresh(); sub(L("sw.main.open"), 4) else closeMain() end
    elseif e == "hit:tester" then test()
    elseif e == "hit:diagram" then if hud then hud.showCard(L("sw.diagram.t"), L("sw.diagram.b")) end
    else
      local i = string.match(e, "^hit:f(%d)$")
      if i then if safeToTouch() then cycleFuse(tonumber(i)) else shock() end end
    end
    e = view.consumeEvent()
  end
  if isPowered() then return end
  if not dragging and Input.GetMouseButtonDown(0) then
    local h = mouseHit()
    local n = h and h.collider and h.collider.gameObject.name or ""
    local w = string.match(n, "^wire_(%a+)$")
    if w and wireEnd[w] then
      if safeToTouch() then
        dragging = w
        local c = wireEnd[w].gameObject:GetComponent("BoxCollider"); if c then c.enabled = false end
      else shock() end
    end
  elseif dragging then
    local h = mouseHit()
    if h then
      local p = h.point
      wireEnd[dragging].position = Vector3(boardX, math.clamp(p.y, -3.75, -2.5), math.clamp(p.z, 758.0, 759.4))
    end
    if not Input.GetMouseButton(0) then
      local w = dragging
      dragging = nil
      local c = wireEnd[w].gameObject:GetComponent("BoxCollider"); if c then c.enabled = true end
      local p = wireEnd[w].position
      local best, bd = nil, 0.09
      for t, tp in pairs(termPos) do
        local d = math.sqrt((tp.y - p.y) ^ 2 + (tp.z - p.z) ^ 2)
        if d < bd then best, bd = t, d end
      end
      wireAt[w] = best
      if best then wireEnd[w].position = termPos[best] + Vector3(0.02, 0, 0) end
      save()
      sub(if best then F("sw.wire.on", L("sw.c." .. w), best) else F("sw.wire.loose", L("sw.c." .. w)), 2)
    end
  end
end

local function simple(owner)
  local e = view.consumeEvent()
  while e ~= "" do
    if e == "hit:gen" then
      state.set("vault.gen", if isGenOn() then "0" else "1"); sub(L(if isGenOn() then "vg.on" else "vg.off"), 5); refresh()
    elseif e == "hit:solar" then
      state.set("vault.solar", if isSolarOn() then "0" else "1"); sub(L(if isSolarOn() then "vs.on" else "vs.off"), 5); refresh()
    elseif e == "hit:charge" then
      if not inv or inv.count("aaron", "sat_phone") < 1 then sub(L("vc.nophone"), 4)
      elseif not (isPowered() and sourceOn()) then sub(L("vc.nopower"), 5)
      else state.set("satphone.charged", "1"); sub(L("vc.ok"), 6) end
    end
    e = view.consumeEvent()
  end
end

function update()
  if sparkT > 0 then sparkT -= Time.unscaledDeltaTime; if sparkT <= 0 and self.sparks then self.sparks:SetActive(false) end end
  if not view then return end
  local owner = view.getOwner()
  if owner ~= lastOwner then
    lastOwner = owner
    openedAt = Time.unscaledTime
    if owner == "vault_switch" then
      if not isPowered() then quest("power", "found"); sub(L(if sourceOn() then "sw.intro.live" else "sw.intro"), 7) end
      refresh()
    elseif owner == "vault_gen" then sub(L(if isGenOn() then "vg.status.on" else "vg.status.off"), 5)
    elseif owner == "vault_solar" then sub(L(if isSolarOn() then "vs.status.on" else "vs.status.off"), 5)
    elseif owner == "vault_charger" then sub(L("vc.status"), 5) end
    if owner ~= "vault_switch" and dragging then dragging = nil end
  end
  if owner == "vault_switch" then switchboard(Time.unscaledDeltaTime); layWires()
  elseif owner == "vault_gen" or owner == "vault_solar" or owner == "vault_charger" then simple(owner) end
end
