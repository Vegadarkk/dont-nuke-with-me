-- Phone: Aaron's phone, held at the bottom right. Tab (or the gamepad's Back button) slides it
-- up; the game keeps running behind it. Apps: Contacts, Messages, Bank, News, Weather, Notes
-- and Map (the full-screen map, also on M). State (battery, offline map) is PhoneManager's.
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: HUD, phone & status
-- Inputs (inspector properties): slideSeconds (float), shownY (float), hiddenY (float)
-- API (functions other scripts call): isShown
-- Events / hooks: none
-- Talks to: ClueManager, FalloutWind, Hud, Localization, MapSystem, MoneyManager, NewsManager, PhoneManager,
--   SessionState, SettingsManager, ShelterSim, TimeManager, WeatherManager
-- Config keys read: none
-- Session keys (SessionState): cans, tool.crowbar, tool.pickgun
-- ──────────────────────────────────────────────────
properties = {
  slideSeconds = { type = float, default = 0.28 },
  shownY = { type = float, default = 30.0 },
  hiddenY = { type = float, default = -800.0 },
}
local function strikeMin() local s0 = go.Find("GameSession_Live"); local t0 = s0 and s0:GetComponent("TimeManager"); return if t0 then t0.strikeMin() else 10075 end

local pm, tm, loc, money, clues, news, weather, state, settings
local map
local rt
local home, page, dead, titleT, bodyT, bigT, actionGo, actionT, clockT, battT, battIcon, netIcon, bigTime, bigDate, hintT
local shown = false
local anim = 1
local fromY, toY = -800, -800
local app = nil
local refresh = 0
local pad = nil
local seenLoc = -1

local MSGS = {
  {1, 3.6, "msg.1"}, {1, 11, "msg.2"}, {2, 9, "msg.3"}, {3, 23, "msg.4"},
  {4, 13, "msg.5"}, {5, 18, "msg.6"}, {6, 21, "msg.7"}, {7, 4, "msg.8"},
}
local WX_ICON = { clear = "sun", overcast = "cloud", fog = "cloud-fog", drizzle = "cloud-rain", rain = "cloud-rain", wind = "wind" }

local function L(k) return if loc then loc.t(k) else k end
local function find(p) local t = go.transform:Find(p); return t and t.gameObject end
local function text(p) local o = find(p); return o and o:GetComponent("Text") end

local function compass(deg)
  local dirs = { "N", "NE", "E", "SE", "S", "SW", "W", "NW" }
  local i = math.floor(((deg % 360) + 22.5) / 45) % 8 + 1
  local d = dirs[i]
  if loc and loc.getLanguage() == "fr" then d = string.gsub(string.gsub(d, "W", "O"), "E", "E") end
  return d
end

local function temp(c)
  if loc and loc.getLanguage() == "en" then return tostring(math.floor(c * 9 / 5 + 32 + 0.5)) .. "°F" end
  return tostring(c) .. "°C"
end

local function fmtMoney(v)
  local s = tostring(math.floor(math.abs(v)))
  local out = ""
  local fr = loc and loc.getLanguage() == "fr"
  while #s > 3 do out = (if fr then " " else ",") .. string.sub(s, -3) .. out; s = string.sub(s, 1, -4) end
  out = s .. out
  return if fr then out .. " $" else "$" .. out
end

local function clock()
  if not tm then return "" end
  return string.format("%02d:%02d", tm.getHour(), tm.getMinute())
end

local function contentFor(a)
  local big, body, action = "", "", ""
  if a == "Map" then
    -- in the shelter: where the traps are and what state they are in
    local o = go.Find("Shelter Controller")
    local sim = o and o:GetComponent("ShelterSim")
    if sim then
      local function st(t) return L("trap.st." .. sim.trapState(t)) end
      big = L("phone.trapMap")
      local ss = go.Find("GameSession_Live"):GetComponent("SessionState")
      local DEF = { nail_board = 1, spike_pit = 2, spring_pole = 3, can_alarm = 6, barricade = 1 }
      local lines = {}
      for _, t in ipairs({ "spike_pit", "nail_board", "spring_pole", "can_alarm", "barricade" }) do
        table.insert(lines, L("trap." .. t) .. " — " .. L("trap.spot." .. (tonumber(ss.get("trap.spot." .. t) or DEF[t]) or 1)) .. " (" .. st(t) .. ")")
      end
      body = L("phone.trapHead") .. "\n\n" .. table.concat(lines, "\n") .. "\n\n" .. L(if sim.isGroupTold() then "trap.told" else "trap.notTold")
    else body = L("phone.noMap") end
    return big, body, action
  end
  if a == "Contacts" then
    body = L("phone.contacts")
    action = L("phone.callUnavailable")
  elseif a == "Messages" then
    local day = if tm then tm.getDaysElapsed() + 1 else 1
    local h = if tm then tm.getHourFloat() else 0
    local lines = {}
    for i = #MSGS, 1, -1 do
      local m = MSGS[i]
      if #lines < 4 and (m[1] < day or (m[1] == day and m[2] <= h)) then
        local hh = math.floor(m[2]); local mi = math.floor((m[2] - hh) * 60)
        table.insert(lines, string.format("%02d/09 %02d:%02d", 13 + m[1], hh, mi) .. "\n" .. L(m[3]))
      end
    end
    body = if #lines > 0 then table.concat(lines, "\n\n") else L("phone.noMessages")
  elseif a == "Bank" then
    big = if money then fmtMoney(money.getBalance()) else ""
    body = L("phone.bank")
    if not pm.networkUp() then body = body .. "\n\n" .. L("phone.noNetwork") end
  elseif a == "News" then
    if pm.networkUp() then body = if news then news.getHistory(4) else "" else body = L("phone.noNetwork") end
  elseif a == "Weather" then
    if weather and tm then
      local d0 = tm.getDaysElapsed()
      local now = weather.getState()
      big = L("wx." .. now) .. "  " .. temp(weather.getForecastHigh(math.min(7, d0)))
      local lines = { loc.f("phone.wind", compass(weather.getWindDir()), math.floor(weather.getWindSpeed() + 0.5)), "" }
      for d = d0, math.min(d0 + 6, 7) do
        local wd = L("wd." .. tostring((d) % 7))
        table.insert(lines, string.format("%s %d  %s  %s/%s  %d%%", wd, 14 + d, L("wx." .. weather.getForecastState(d)),
          temp(weather.getForecastHigh(d)), temp(weather.getForecastLow(d)), weather.getForecastRainChance(d)))
      end
      body = table.concat(lines, "\n")
      -- after the strike: Claire's fallout wind outlook (or "unknown" without her)
      local fw = go.Find("GameSession_Live"):GetComponent("FalloutWind")
      if fw and (tm.getElapsedMinutes() >= strikeMin() or fw.hasForecast()) then body = fw.forecastText() .. "\n\n" .. body end
    end
  elseif a == "Notes" then
    local lines = { L("note.shift") }
    for _, cid in ipairs({ "scada", "work_order", "pipeline_map", "cig_note", "pc_code", "mikko_email", "bunker_location", "bunker_prep", "ray_met" }) do
      if clues and clues.has(cid) then table.insert(lines, L(if cid == "bunker_location" then "note.bunker" else "note." .. cid)) end
    end
    if state and state.has("tool.crowbar") then table.insert(lines, L("note.crowbar")) end
    if state and state.has("tool.pickgun") then table.insert(lines, L("note.pickgun")) end
    if state and state.getNum("cans") > 0 then table.insert(lines, loc.f("note.cans", state.getNum("cans"))) end
    body = table.concat(lines, "\n\n")
  end
  return big, body, action
end

local function showPage(a)
  app = a
  if home then home:SetActive(a == nil) end
  if page then page:SetActive(a ~= nil) end
  if a then
    titleT.text = L("app." .. a)
    local big, body, action = contentFor(a)
    bigT.text = big
    bodyT.text = body
    if actionGo then actionGo:SetActive(action ~= ""); actionT.text = action end
    local br = bodyT.gameObject:GetComponent("RectTransform")
    br.offsetMax = Vector2(-24, if big ~= "" then -150 else -80)
  end
end

local function refreshStatus()
  local b = pm.getBattery()
  clockT.text = clock()
  battT.text = tostring(math.floor(b + 0.5)) .. "%"
  local ic = if pm.isCharging() then "battery-charging" elseif b > 75 then "battery-full" elseif b > 45 then "battery-high" elseif b > 20 then "battery-medium" elseif b > 5 then "battery-low" else "battery-empty"
  battIcon.icon = ic
  battIcon.color = if b <= 15 and not pm.isCharging() then Color(0.95, 0.35, 0.3, 1) else Color(0.96, 0.95, 0.93, 1)
  netIcon.icon = if pm.networkUp() then "wifi-high" else "wifi-slash"
  if dead then dead:SetActive(b <= 0) end
  if bigTime then bigTime.text = clock() end
  if bigDate and tm and loc then bigDate.text = loc.f("fmt.date", L("wd." .. tm.getWeekday()), tm.getDayOfMonth(), L("mon." .. tm.getMonth())) end
  if hintT then
    local stP = go.Find("GameSession_Live"):GetComponent("SessionState")
    hintT.text = string.format(L("phone.status"), math.floor(tonumber(stP.get("health") or 100) or 100), math.floor(tonumber(stP.get("armor") or 0) or 0)) .. "\n" .. L("phone.hint")
  end
end

local function setShown(b)
  if b == shown then return end
  if b and pm.getBattery() <= 0 then
    local h = go.transform.parent.gameObject:GetComponent("Hud")
    if h then h.showToast(L("phone.dead")) end
  end
  shown = b
  pm.setOpen(b)
  fromY = rt.anchoredPosition.y
  toY = if b then self.shownY else self.hiddenY
  anim = 0
  if b then showPage(nil); refreshStatus() end
end

local function tap(path, fn)
  local o = find(path)
  local s = o and o:GetComponent("Shape")
  if s then s:OnPointerDown(fn) end
end

function start()
  local s = go.Find("GameSession_Live")
  if s then
    pm = s:GetComponent("PhoneManager"); tm = s:GetComponent("TimeManager"); loc = s:GetComponent("Localization")
    money = s:GetComponent("MoneyManager"); clues = s:GetComponent("ClueManager"); news = s:GetComponent("NewsManager")
    weather = s:GetComponent("WeatherManager"); state = s:GetComponent("SessionState"); settings = s:GetComponent("SettingsManager")
  end
  local mc = go.transform.parent:Find("MapController")
  map = mc and mc.gameObject:GetComponent("MapSystem")
  rt = go:GetComponent("RectTransform")
  home, page, dead = find("Screen/Home"), find("Screen/Page"), find("Screen/Dead")
  titleT, bodyT, bigT = text("Screen/Page/Title"), text("Screen/Page/Body"), text("Screen/Page/Big")
  actionGo = find("Screen/Page/Action"); actionT = text("Screen/Page/Action/Label")
  clockT, battT = text("Screen/StatusBar/Clock"), text("Screen/StatusBar/BatteryPct")
  battIcon = find("Screen/StatusBar/Battery"):GetComponent("Icon")
  netIcon = find("Screen/StatusBar/Net"):GetComponent("Icon")
  bigTime, bigDate, hintT = text("Screen/Home/BigTime"), text("Screen/Home/BigDate"), text("Screen/Home/Hint")
  rt.anchoredPosition = Vector2(rt.anchoredPosition.x, self.hiddenY)
  for _, a in ipairs({ "Contacts", "Messages", "Bank", "News", "Weather", "Notes", "Map" }) do
    local name = a
    tap("Screen/Home/App" .. a, function()
      if name == "Map" and SceneManager.GetActiveScene().name ~= "Shelter" then
        setShown(false)
        if map and SceneManager.GetActiveScene().name ~= "Shelter" then map.open() else showPage("Map") end
      else
        showPage(name)
      end
    end)
  end
  tap("Screen/Page/Back", function() showPage(nil) end)
  if dead then dead:SetActive(false) end
  showPage(nil)
  pad = Gamepad.get(1)
end

function update()
  if not pm then return end
  local dt = Time.unscaledDeltaTime
  if not pad then pad = Gamepad.get(1) end
  local inMenu = SceneManager.GetActiveScene().name == "MainMenu"
  local paused = Time.timeScale == 0
  local mapOpen = map ~= nil and map.isOpen ~= nil and map.isOpen()
  local toggle = Input.GetKeyDown("Tab") or (pad ~= nil and pad:wasPressed("select"))
  if toggle and not inMenu and not paused and not mapOpen then setShown(not shown) end
  if shown and (inMenu or (Input.GetKeyDown("Escape") and not mapOpen) or (pad and pad:wasPressed("east"))) then
    if app and not inMenu and not Input.GetKeyDown("Escape") then showPage(nil) else setShown(false) end
  end
  if shown and pm.getBattery() <= 0 and dead then dead:SetActive(true) end
  if anim < 1 then
    anim = math.min(1, anim + dt / self.slideSeconds)
    local k = 1 - (1 - anim) ^ 3
    rt.anchoredPosition = Vector2(rt.anchoredPosition.x, fromY + (toY - fromY) * k)
  end
  if shown then
    refresh = refresh - dt
    if refresh <= 0 or (loc and loc.getVersion() ~= seenLoc) then
      refresh = 0.5
      if loc then seenLoc = loc.getVersion() end
      refreshStatus()
      if app then
        local big, body = contentFor(app)
        bigT.text = big
        bodyT.text = body
        titleT.text = L("app." .. app)
      else
        for _, a in ipairs({ "Contacts", "Messages", "Bank", "News", "Weather", "Notes", "Map" }) do
          local lt = find("Screen/Home/App" .. a .. "/Label")
          if lt then lt:GetComponent("Text").text = L("app." .. a) end
        end
      end
    end
  end
end

function isShown() return shown end
