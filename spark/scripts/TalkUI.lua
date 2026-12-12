-- TalkUI: conversations. Show evidence one piece at a time to convince relatives and strangers;
-- watch the suspicion gauge (arrest at 100 = 24 h in a cell). Ray at the FreshWay checkout is
-- met only by helping him. Also keeps Ray at register 3 on days 2-6, 10:00-19:00.
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Persuasion, police & arrest
-- Inputs (inspector properties): none
-- API (functions other scripts call): open
-- Events / hooks: none
-- Talks to: ClueManager, EndingUI, Hud, Inventory, KarmaManager, ListPanel, Localization, MoneyManager,
--   PersuasionManager, SessionState, StealthManager, TimeManager
-- Config keys read: none
-- Session keys (SessionState): car.van, community.services, rx.refills
-- ──────────────────────────────────────────────────
local lp, pers, clues, loc, money, tm, karma, hud, state
local who = ""
local evs = {}
local reply = ""
local timer = 0
local susText = nil
local ray = nil
local RAY_SPOT = nil

local function L(k) return if loc then loc.t(k) else k end

local RUMORS = { { id = "convoy", day = 0 }, { id = "checkpoint", day = 2 }, { id = "gas", day = 5 }, { id = "ravens", day = 0 } }
local function rumorList()
  local out = {}
  local d = if tm then tm.getDaysElapsed() else 0
  for _, r in ipairs(RUMORS) do if d >= r.day then table.insert(out, r.id) end end
  return out
end
local function inv() return go.Find("GameSession_Live"):GetComponent("Inventory") end
local function hasRx() return inv().count("aaron", "prescription") + inv().count("home", "prescription") > 0 end
local function refresh()
  if who == "garage" then
    local has = inv().hasCar()
    lp.setSubtitle(L(if has then "gar.hasCar" else "gar.sub"))
    lp.setRow(1, L("gar.rent"), ""); lp.setRow(2, L("gar.buy"), ""); lp.setRow(3, L("gar.wire"), L("gar.wireRisk"))
    lp.hideRowsFrom(4)
    lp.setInfo(reply ~= "" and reply or L("gar.intro"))
    lp.setButton(1, if has then "" else L("gar.do")); lp.setButton(2, ""); lp.setButton(3, ""); lp.setButton(4, L("talk.leave"))
    return
  end
  if who == "doctor" then
    lp.setSubtitle(L("doc.sub"))
    lp.setRow(1, L("doc.consult"), if hasRx() then L("doc.hasRx") else "")
    lp.hideRowsFrom(2)
    lp.setInfo(reply ~= "" and reply or L("doc.intro"))
    lp.setButton(1, L("doc.do")); lp.setButton(2, ""); lp.setButton(3, ""); lp.setButton(4, L("talk.leave"))
    return
  end
  if who == "bar_patrons" then
    lp.setSubtitle(L("bar.sub"))
    local list = rumorList()
    for i, id in ipairs(list) do lp.setRow(i, L("bar.q." .. id), if clues.has("rumor_" .. id) then L("talk.shown") else "") end
    lp.hideRowsFrom(#list + 1)
    lp.setInfo(reply ~= "" and reply or L("bar.intro"))
    lp.setButton(1, L("bar.listen")); lp.setButton(2, ""); lp.setButton(3, ""); lp.setButton(4, L("talk.leave"))
    return
  end
  if who == "ray" then
    lp.setSubtitle(L("ray.sub"))
    if clues.has("ray_met") then
      lp.setRow(1, L("ray.met"), ""); lp.hideRowsFrom(2)
      lp.setButton(1, ""); lp.setButton(2, "")
    else
      lp.setRow(1, L("ray.pay"), "$86"); lp.setRow(2, L("ray.carry"), "1 h"); lp.hideRowsFrom(3)
      lp.setButton(1, L("ray.btnPay")); lp.setButton(2, L("ray.btnCarry"))
    end
    lp.setInfo(reply ~= "" and reply or L("ray.intro"))
    lp.setButton(3, ""); lp.setButton(4, L("talk.leave"))
    return
  end
  local att = pers.attitude(who)
  lp.setSubtitle(L("talk.att." .. att) .. "   ·   " .. string.format(L("talk.pts"), pers.points(who), pers.need(who)))
  evs = {}
  for ev in string.gmatch(pers.evidenceList(), "[^,]+") do table.insert(evs, ev) end
  for i, ev in ipairs(evs) do
    local status = if pers.wasShown(who, ev) then L("talk.shown") elseif pers.hasEvidence(ev) then "" else L("talk.missing")
    lp.setRow(i, L("ev." .. ev), status)
  end
  lp.hideRowsFrom(#evs + 1)
  lp.setInfo(reply ~= "" and reply or (if who == "hannah" and pers.canPushFurther ~= nil and pers.canPushFurther(who) then L("talk.hannah.hint") else L("talk.intro." .. (if pers.isStranger(who) then "stranger" else "close"))))
  local done = (att == "convinced" and not (pers.canPushFurther ~= nil and pers.canPushFurther(who))) or att == "hostile"
  lp.setButton(1, if done then (if att == "convinced" then followLabel() else "") else L("talk.show"))
  lp.setButton(2, if att == "convinced" and not pers.favorUsed(who) then L("fav.ask") else ""); lp.setButton(3, if who == "hannah" and att ~= "hostile" and not hasRx() then L("rx.ask") else "")
  lp.setButton(4, L("talk.leave"))
end

-- convinced members: "Follow me" / "Wait here" (StrikeCompanions on Game Managers)
local compsRef = nil
local function comps() if compsRef == nil then local gm = go.Find("Game Managers"); compsRef = gm and gm:GetComponent("StrikeCompanions") or false end; return compsRef or nil end
function followLabel()
  local c = comps()
  if not c then return "" end
  return if c.isFollowing(who) then L("talk.wait") else L("talk.follow")
end
function followToggle()
  local c = comps()
  if not c or not pers or pers.attitude(who) ~= "convinced" or (pers.canPushFurther ~= nil and pers.canPushFurther(who)) then return false end
  local on = not c.isFollowing(who)
  c.setFollowing(who, on)
  reply = if on then L("talk.followReply") else L("talk.waitReply")
  return true
end
local function arrest()
  lp.close()
  pers.onArrested()
  -- a second arrest: held in custody through the strike
  if pers.getArrests() >= 2 then
    local pst = go.Find("Police Station"); local bk2 = pst and pst:GetComponent("PrecinctBooking")
    if bk2 then bk2.jail() end
    local en = go:GetComponent("EndingUI"); if en then en.show("jailed") end
    return
  end
  tm.skipMinutes(24 * 60)
  local cell = go.Find("Cell Bench") or go.Find("Police Station")
  local p = go.Find("Player")
  if cell and p then
    local cc = p:GetComponent("CharacterController")
    if cc then cc.enabled = false end
    p.transform.position = cell.transform.position + Vector3(0, 0.2, 0)
    if cc then cc.enabled = true end
  end
  if hud then hud.showToast(L("talk.arrested")) end
end

function open(id, title)
  who = id; reply = ""
  lp.open("talk", if id == "ray" then "Ray" elseif id == "doctor" then L("doc.title") elseif id == "garage" then L("gar.title") elseif id == "bar_patrons" then L("bar.title") elseif pers.isStranger(id) then L("talk.stranger") else title)
  lp.setSelected(1)
  refresh()
end

function start()
  local s = go.Find("GameSession_Live")
  if s then
    pers = s:GetComponent("PersuasionManager"); clues = s:GetComponent("ClueManager"); loc = s:GetComponent("Localization")
    money = s:GetComponent("MoneyManager"); tm = s:GetComponent("TimeManager"); karma = s:GetComponent("KarmaManager"); state = s:GetComponent("SessionState")
  end
  lp = go:GetComponent("ListPanel")
  hud = go.transform.parent.gameObject:GetComponent("Hud")
  local st = go.transform.parent:Find("SuspicionText")
  susText = st and st.gameObject:GetComponent("Text")
end

function update()
  if not lp or not pers then return end
  timer = timer - Time.deltaTime
  if timer <= 0 then
    timer = 0.5
    local s = pers.getSuspicion()
    if susText then susText.gameObject:SetActive(s > 0.5); susText.text = string.format(L("talk.suspicion"), math.floor(s)) end
    -- Ray waits at register 3 on days 2-6 between 10:00 and 19:00
    if not go.IsAlive(ray) then ray = go.Find("Ray"); if ray then RAY_SPOT = ray.transform.position end end
    if ray and RAY_SPOT and tm then
      local d, h = tm.getDaysElapsed(), tm.getHourFloat()
      local here = d >= 1 and d <= 5 and h >= 10 and h < 19 and not clues.has("ray_met")
      ray.transform.position = if here then RAY_SPOT else RAY_SPOT + Vector3(0, -50, 0)
    end
  end
  if lp.getOwner() ~= "talk" then return end
  local e = lp.consumeEvent()
  while e ~= "" do
    if e == "close" or e == "btn:4" then lp.close(); return end
    if e == "up" then lp.setSelected(math.max(1, lp.getSelected() - 1)) elseif e == "down" then lp.setSelected(math.min(if who == "ray" then 2 else #evs, lp.getSelected() + 1)) end
    if who == "garage" then
      if string.sub(e, 1, 4) == "row:" then lp.setSelected(tonumber(string.sub(e, 5)) or 1) end
      if e == "btn:1" and not inv().hasCar() then
        local sel = lp.getSelected()
        -- the old van: a way to move supplies and drive the final road without Aaron's own car
        if sel == 1 or sel == 2 then
          local cost = if sel == 1 then 400 else 1800
          if money.getBalance() < cost then reply = L("shop.fail.money") else money.spend(cost); inv().setCarAvailable(true); if state then state.set("car.van", true) end; reply = L(if sel == 1 then "gar.rented" else "gar.bought") end
        else
          local st = go.Find("GameSession_Live")
          local stealth = st:GetComponent("StealthManager")
          local p = go.Find("Player")
          if stealth and p then stealth.emitNoise(p.transform.position, 14, false) end
          karma.AddKarma(-5, "stole a van", false)
          if math.random() < 0.5 then inv().setCarAvailable(true); if state then state.set("car.van", true) end; reply = L("gar.wired")
          else pers.addSuspicion(20); reply = L("gar.wireFail") end
          tm.skipMinutes(20)
        end
      end
    elseif who == "doctor" then
      if e == "btn:1" or e == "row:1" then
        -- a consultation for Diana: 150 $, three hours in the ER waiting room, a renewed prescription
        if money.getBalance() < 150 then reply = L("shop.fail.money")
        else
          money.spend(150); tm.skipMinutes(180)
          if not hasRx() then inv().add("aaron", "prescription", 1) end
          if state then state.set("rx.refills", 2) end
          reply = L("doc.done")
        end
      end
    elseif who == "hannah" and e == "btn:3" and not hasRx() then
      inv().add("aaron", "prescription", 1); reply = L("rx.given")
    elseif who == "bar_patrons" then
      local sel = lp.getSelected()
      if string.sub(e, 1, 4) == "row:" then sel = tonumber(string.sub(e, 5)) or 1; lp.setSelected(sel) end
      if e == "btn:1" or string.sub(e, 1, 4) == "row:" then
        local id = rumorList()[sel]
        if id then clues.add("rumor_" .. id); reply = L("bar.a." .. id) end
      end
    elseif who == "ray" and not clues.has("ray_met") then
      if e == "btn:1" or (e == "row:1") then
        if money.getBalance() >= 86 then money.spend(86); clues.add("ray_met"); karma.AddKarma(5, "helped Ray", true); if state then state.set("community.services", (tonumber(state.get("community.services") or 0) or 0) + 1) end; reply = L("ray.thanks") else reply = L("shop.fail.money") end
      elseif e == "btn:2" or e == "row:2" then
        tm.skipMinutes(60); clues.add("ray_met"); karma.AddKarma(4, "helped Ray carry", true); reply = L("ray.thanks")
      end
    elseif who ~= "ray" then
      local sel = lp.getSelected()
      if string.sub(e, 1, 4) == "row:" then sel = tonumber(string.sub(e, 5)); lp.setSelected(sel) end
      if e == "btn:2" and pers.useFavor(who) then
        local s = go.Find("GameSession_Live")
        local inv = s:GetComponent("Inventory")
        local cm = s:GetComponent("ClueManager")
        if who == "hannah" then inv.add("home", "inhaler", 14); inv.add("home", "first_aid", 1); inv.add("home", "rescue_inhaler", 1); cm.setFlag("ki_advice")
        elseif who == "claire" then cm.setFlag("rad_meter"); cm.setFlag("wind_forecast")
        elseif who == "devon" then inv.addTrunkBonus(300); inv.setCarAvailable(true); cm.setFlag("devon_pickup")
        elseif who == "bikers" then inv.add("home", "gasoline", 2); inv.add("home", "pistol", 1); inv.add("home", "ammo", 2); cm.setFlag("bikers_allies")
        else pers.addSuspicion(-20); inv.add("home", "water_jug", 1) end
        reply = L("fav." .. (if pers.isStranger(who) then "stranger" else who))
      end
      if e == "btn:1" and followToggle() then refresh()
    elseif e == "btn:1" then
        local ev = evs[sel]
        if ev then
          local r = pers.present(who, ev)
          reply = L("talk.r." .. r .. (if (r == "shown") and pers.isStranger(who) then ".s" else ""))
      if who == "hannah" and r == "convinced" then reply = reply .. "  " .. L("talk.hannah.hint") end
          if pers.getSuspicion() >= 100 then arrest(); return end
        end
      end
    end
    refresh()
    e = lp.consumeEvent()
  end
end
