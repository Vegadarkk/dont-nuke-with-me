-- Hud: top bar (date, time, money, strike countdown), interaction prompt, location card
-- and toast. It only displays: the managers on the Game Session own the values.
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: HUD, phone & status
-- Inputs (inspector properties): cardDuration (float), toastDuration (float)
-- API (functions other scripts call): showPrompt, hidePrompt, showCard, hideCard, isCardOpen, showSubtitle,
--   showObjective, hideObjective, setMinimapVisible, showWEA, hideWEA, isWEAShown, tickWEA, showShock,
--   hideShock, showToast
-- Events / hooks: onSceneChanged
-- Talks to: Localization, MoneyManager, NewsManager, PhoneManager, SessionState, SettingsManager, TimeManager
-- Config keys read: none
-- Session keys (SessionState): armor, health, sewer.inMin, shelter.day, stamina, trip.dose
-- ──────────────────────────────────────────────────
properties = {
  cardDuration = { type = float, default = 6.0 },
  toastDuration = { type = float, default = 5.0 },
}

local tm, mm, loc, settings
local topBar, controlsGo, controlsT
local dateT, timeT, moneyT, strikeT
local strikeCap = nil
local promptGo, promptLabel, keyGo
local cardGo, cardTitle, cardBody, cardHint
local toastGo, toastLabel
local subGo, subLabel, subTimer = nil, nil, 0
local minimapGo, healthBar, staminaBar, healthFill, staminaFill
local miniWanted, miniPower = true, true   -- the minimap shows when a screen wants it and the phone has charge
local armorBar, armorFill
local cells = {}           -- top bar cells, sized to their text
local lastLayoutKey = ""
local state, news, phone
local controlsAge, staminaFullFor = 0, 0
local objGo, objLabel, objCaption = nil, nil, nil
local lastDate, lastTime, lastMoney, lastStrike = "", "", -1, -1
local cardTimer, toastTimer, promptAge, cardAge, toastAge, moneyFlash = 0, 0, 0, 0, 0, 0
local lastChangeCount = 0
local seenLoc, seenSettings = -1, -1
local WHITE = Color(0.96, 0.95, 0.93, 1)
local AMBER = Color(0.94, 0.66, 0.19, 1)
local GREEN = Color(0.48, 0.86, 0.56, 1)
local RED = Color(0.96, 0.45, 0.4, 1)

local function find(path)
  local t = go.transform:Find(path)
  if not t then Debug.LogWarning("Hud: missing " .. path) end
  return t
end
local function textAt(path)
  local t = find(path)
  return t and t.gameObject:GetComponent("Text")
end
local function objAt(path)
  local t = find(path)
  return t and t.gameObject
end

function start()
  local root = go.Find("GameSession_Live")
  if not root then Debug.LogWarning("Hud: no live Game Session"); return end
  tm = root:GetComponent("TimeManager")
  mm = root:GetComponent("MoneyManager")
  loc = root:GetComponent("Localization")
  settings = root:GetComponent("SettingsManager")
  topBar = objAt("TopBar")
  controlsGo = objAt("Controls")
  controlsT = textAt("Controls")
  dateT = textAt("TopBar/DateCell/Value")
  timeT = textAt("TopBar/TimeCell/Value")
  moneyT = textAt("TopBar/MoneyCell/Value")
  strikeT = textAt("TopBar/StrikeCell/Value")
  strikeCap = textAt("TopBar/StrikeCell/Caption")
  promptGo = objAt("Prompt")
  promptLabel = textAt("Prompt/Label")
  keyGo = objAt("Prompt/Key")
  cardGo = objAt("Card")
  cardTitle = textAt("Card/Title")
  cardBody = textAt("Card/Body")
  cardHint = textAt("Card/Hint")
  toastGo = objAt("Toast")
  toastLabel = textAt("Toast/Label")
  subGo = objAt("Subtitle")
  subLabel = textAt("Subtitle/Label")
  minimapGo = objAt("Minimap")
  healthBar = objAt("HealthBar")
  staminaBar = objAt("StaminaBar")
  healthFill = healthBar and healthBar.transform:Find("Fill").gameObject:GetComponent("Shape")
  staminaFill = staminaBar and staminaBar.transform:Find("Fill").gameObject:GetComponent("Shape")
  armorBar = objAt("ArmorBar")
  armorFill = armorBar and armorBar.transform:Find("Fill").gameObject:GetComponent("Shape")
  for _, n in ipairs({ "DateCell", "TimeCell", "MoneyCell", "StrikeCell" }) do
    local c = find("TopBar/" .. n)
    if c then table.insert(cells, { rt = c.gameObject:GetComponent("RectTransform"), cap = c:Find("Caption").gameObject:GetComponent("Text"), val = c:Find("Value").gameObject:GetComponent("Text") }) end
  end
  state = root:GetComponent("SessionState")
  news = root:GetComponent("NewsManager")
  phone = root:GetComponent("PhoneManager")
  if subGo then subGo:SetActive(false) end
  objGo = objAt("Objective"); objLabel = textAt("Objective/Label"); objCaption = textAt("Objective/Caption")
  if objGo then objGo:SetActive(false) end
  if promptGo then promptGo:SetActive(false) end
  if cardGo then cardGo:SetActive(false) end
  if toastGo then toastGo:SetActive(false) end
  onSceneChanged(SceneManager.GetActiveScene().name)
end

local function L(key) return if loc then loc.t(key) else key end

local function formatMoney(v)
  local s = tostring(math.floor(math.abs(v)))
  local out = ""
  while #s > 3 do
    out = (if loc and loc.getLanguage() == "fr" then " " else ",") .. string.sub(s, -3) .. out
    s = string.sub(s, 1, -4)
  end
  out = s .. out
  if loc and loc.getLanguage() == "fr" then return out .. " $" end
  return "$" .. out
end

local function timeText()
  local h, mi = tm.getHour(), tm.getMinute()
  if loc and loc.getLanguage() == "fr" then return string.format("%02d:%02d", h, mi) end
  local suffix = if h < 12 then "AM" else "PM"
  local h12 = h % 12
  if h12 == 0 then h12 = 12 end
  return string.format("%02d:%02d %s", h12, mi, suffix)
end

local function easeOutBack(t)
  local c1, c3 = 1.70158, 2.70158
  return 1 + c3 * (t - 1) ^ 3 + c1 * (t - 1) ^ 2
end

local function pop(obj, age, from)
  local a = math.min(1, age / 0.24)
  local s = from + (1 - from) * easeOutBack(a)
  obj.transform.localScale = Vector3(s, s, 1)
end

function update()
  local dt = Time.unscaledDeltaTime
  easTick(dt)
  retinaTick(dt)
  if Time.timeScale == 0 then dt = 0 end
  local force = false
  if loc and loc.getVersion() ~= seenLoc then seenLoc = loc.getVersion(); force = true end
  if settings and settings.getVersion() ~= seenSettings then seenSettings = settings.getVersion(); force = true end
  local scene = SceneManager.GetActiveScene().name
  if Input.GetKeyDown("h") and scene ~= "MainMenu" and controlsGo then
    controlsGo:SetActive(not controlsGo.activeSelf); controlsAge = -1000   -- shown by H: stays until H again
    force = true
  end
  local isRoad = string.sub(scene, 1, 4) == "Road"
  if force and controlsT and loc and settings then
    local ctx = if isRoad then "road" elseif scene == "Shelter" then "shelter" else "city"
    controlsT.text = loc.f("hud.ctl." .. ctx, if settings.isAzerty() then "ZQSD" else "WASD")
  end
  if scene == "Sewers" and strikeCap then
    strikeCap.text = L("hud.sewerCap")
    local inMin = tonumber(state and state.get("sewer.inMin") or 0) or 0
    local v = string.format(L("hud.sewerDay"), if tm then math.floor((tm.getElapsedMinutes() - inMin) / 1440) else 0)
    if strikeT and strikeT.text ~= v then strikeT.text = v end
    lastStrike = -99
  elseif scene == "Shelter" or isRoad or scene == "Outing" or scene == "Siege" then
    if strikeCap then strikeCap.text = L(if not isRoad then "hud.shelterCap" else "hud.roadCap") end
    local v = if not isRoad then string.format(L("hud.shelterDay"), tonumber(state and state.get("shelter.day") or 0) or 0, 60)
      else string.format("%d mSv", math.floor(tonumber(state and state.get("trip.dose") or 0) or 0))
    if strikeT and strikeT.text ~= v then strikeT.text = v end
    lastStrike = -99
  elseif strikeCap and lastStrike == -99 then strikeCap.text = L("hud.strike")
  end
  if tm and dateT and loc then
    -- day and month only: "12 OCT." in French, "OCT 12" in English
    local mon = L("mon." .. tm.getMonth())
    local d = if loc.getLanguage() == "en" then mon .. " " .. tostring(tm.getDayOfMonth()) else tostring(tm.getDayOfMonth()) .. " " .. mon
    if d ~= lastDate or force then lastDate = d; dateT.text = d end
    local t = timeText()
    if t ~= lastTime or force then lastTime = t; timeT.text = t end
    local s = tm.getStrikeDaysLeft()
    if scene ~= "Shelter" and scene ~= "Sewers" and not isRoad and scene ~= "Outing" and scene ~= "Siege" and (s ~= lastStrike or force) then
      lastStrike = s
      -- never the exact minute: days, then "today", then "struck"
      strikeT.text = if tm.getStrikeMinutesLeft() <= 0 then L("hud.struck") elseif s <= 0 or (s == 1 and tm.getStrikeMinutesLeft() < 1440 and tm.getDayOfMonth() == 21) then L("hud.today") else tostring(s) .. " " .. L(if s == 1 then "hud.day" else "hud.days")
    end
  end
  if mm and moneyT then
    local m = mm.getBalance()
    if m ~= lastMoney or force then lastMoney = m; moneyT.text = formatMoney(m) end
    local cc = mm.getChangeCount()
    if cc ~= lastChangeCount then lastChangeCount = cc; moneyFlash = 1 end
    if moneyFlash > 0 then
      moneyFlash = math.max(0, moneyFlash - dt * 1.5)
      moneyT.color = Color.LerpUnclamped(WHITE, AMBER, moneyFlash)
    end
  end
  if promptGo and promptGo.activeSelf then
    promptAge = promptAge + dt
    pop(promptGo, promptAge, 0.85)
    if keyGo then
      local k = 1 + 0.06 * math.sin(promptAge * 5)
      keyGo.transform.localScale = Vector3(k, k, 1)
    end
  end
  if cardGo and cardGo.activeSelf then
    cardAge = cardAge + dt
    pop(cardGo, cardAge, 0.9)
    cardTimer = cardTimer - dt
    if cardTimer <= 0 then cardGo:SetActive(false) end
  end
  -- controls hint fades away after 30 s of play
  if controlsGo and controlsGo.activeSelf then
    controlsAge = controlsAge + dt
    if controlsAge > 25 then controlsGo:SetActive(false) end
  end
  if subGo and subGo.activeSelf then
    subTimer = subTimer - dt
    if subTimer <= 0 then subGo:SetActive(false) end
  end
  if news and news.consumeRadio() then
    showSubtitle(L("radio.prefix") .. " " .. news.getHeadline(), 9, false)
  end
  -- each top bar cell as wide as its caption or value, packed from the right
  if #cells > 0 and topBar then
    local key = ""
    for _, c in ipairs(cells) do key = key .. c.cap.text .. "|" .. c.val.text .. "|" end
    if key ~= lastLayoutKey then
      lastLayoutKey = key
      local widths, total = {}, 0
      for i, c in ipairs(cells) do
        local w = math.max(c.cap:GetPreferredValues(c.cap.text).x, c.val:GetPreferredValues(c.val.text).x) + 16
        widths[i] = w; total += w
      end
      local gap = 6
      total += gap * (#cells - 1) + 14
      local tbRT = topBar:GetComponent("RectTransform")
      tbRT.sizeDelta = Vector2(total, tbRT.sizeDelta.y)
      local x = -total / 2 + 7
      for i, c in ipairs(cells) do
        c.rt.sizeDelta = Vector2(widths[i], c.rt.sizeDelta.y)
        c.rt.anchoredPosition = Vector2(x + widths[i] / 2, 0)
        c.cap.gameObject:GetComponent("RectTransform").sizeDelta = Vector2(widths[i] - 4, 16)
        c.val.gameObject:GetComponent("RectTransform").sizeDelta = Vector2(widths[i] - 4, 28)
        x += widths[i] + gap
      end
    end
  end
  tickWEA(Time.unscaledDeltaTime)
  if state and armorFill then armorFill.fillAmount = (tonumber(state.get("armor") or 0) or 0) / 100 end
  if state and healthFill then
    local hp = state.get("health") or 100
    local st = state.get("stamina") or 100
    healthFill.fillAmount = hp / 100
    staminaFill.fillAmount = st / 100
    if st >= 99.5 then staminaFullFor = staminaFullFor + dt else staminaFullFor = 0 end
    if staminaBar then staminaBar:SetActive(minimapGo ~= nil and minimapGo.activeSelf and staminaFullFor < 2.5) end
  end
  if toastGo and toastGo.activeSelf then
    toastAge = toastAge + dt
    pop(toastGo, toastAge, 0.8)
    toastTimer = toastTimer - dt
    if toastTimer <= 0 then toastGo:SetActive(false) end
  end
end

-- EAS popup anywhere (ListPanel "eas" look): code CEM / SPW / EVI / CDW, body key eas.body.<key>
local EAS_DAYS = { { 0, "eas" }, { 1, "stay" }, { 3, "water" }, { 7, "ki_end" }, { 10, "corridor" }, { 14, "move" }, { 30, "triage" } }
local EAS_CODES = { eas = "SPW", stay = "SPW", water = "CDW", ki_end = "CEM", corridor = "CEM", move = "EVI", triage = "CEM", wind = "CDW" }
local easLp, easPending = nil, nil
local function easPanel()
  if not easLp then local t = go.transform:Find("PanelController"); easLp = t and t.gameObject:GetComponent("ListPanel") or false end
  return easLp or nil
end
function showEAS(code, key)
  local lp = easPanel()
  if not lp or (lp.isOpen() and lp.getOwner() ~= "eas_radio") then return false end
  local s0 = go.Find("GameSession_Live")
  local tmE = s0 and s0:GetComponent("TimeManager")
  local locE = s0 and s0:GetComponent("Localization")
  local en = locE ~= nil and locE.getLanguage() == "en"
  local hr = if tmE then tmE.getHourFloat() else 12
  local function clock(h)
    local hh, mm = math.floor(h) % 24, math.floor((h % 1) * 60)
    if en then return string.format("%02d:%02d %s", (hh % 12 == 0) and 12 or hh % 12, mm, if hh < 12 then "AM" else "PM") end
    return string.format("%02d H %02d", hh, mm)
  end
  local evName = L("eas.ev." .. code)
  local evIn = if en and string.find(evName, "^[AEIOU]") then "N " .. evName else " " .. evName
  local machine = string.format(L("eas.machine"), if en then evIn else evName, clock(hr), clock(hr + 6))
  local meta = string.format(L("eas.meta"), evName, code, 14 + (if tmE then tmE.getDaysElapsed() else 0))
  lp.openText("eas_radio", "eas", L("bc.eas"), meta, machine .. "\n\n" .. L("eas.body." .. key), machine)
  return true
end
-- the latest broadcast for a day after the strike
function showEASForDay(day)
  local key = "eas"
  for _, e in ipairs(EAS_DAYS) do if day >= e[1] then key = e[2] end end
  return showEAS(EAS_CODES[key], key)
end
local function easOnScene(name)
  local s0 = go.Find("GameSession_Live")
  local invE = s0 and s0:GetComponent("Inventory")
  local tmE = s0 and s0:GetComponent("TimeManager")
  if not invE or not tmE or tmE.getStrikeMinutesLeft() > 0 then return end
  if invE.count("aaron", "crank_radio") + invE.count("trunk", "crank_radio") <= 0 then return end
  local day = math.max(0, math.floor((-tmE.getStrikeMinutesLeft()) / 1440))
  if name == "Outing" or string.find(name, "^Road") then easPending = { t = 2.5, day = day } end   -- outings and road maps
end
-- retinal burn: a dark patch a little off-centre, smaller as Hannah treats it (aaron.retinaLevel 1 -> 0.4)
local retinaGo, retinaT = nil, 0
function retinaTick(dt)
  retinaT -= dt
  if retinaT > 0 then return end
  retinaT = 1
  local s0 = go.Find("GameSession_Live")
  local st0 = s0 and s0:GetComponent("SessionState")
  local on = st0 ~= nil and st0.get("aaron.retina") == true
  if on and not retinaGo then
    local t = go.transform:Find("Toast")
    if t then
      retinaGo = go.Instantiate(t.gameObject); retinaGo.name = "Retina Patch"
      retinaGo.transform:SetParent(go.transform, false); retinaGo.transform:SetAsLastSibling()
      for i = retinaGo.transform.childCount - 1, 0, -1 do retinaGo.transform:GetChild(i).gameObject:SetActive(false) end
      local rt = retinaGo:GetComponent("RectTransform")
      rt.anchorMin = Vector2(0.5, 0.5); rt.anchorMax = Vector2(0.5, 0.5); rt.pivot = Vector2(0.5, 0.5); rt.anchoredPosition = Vector2(70, 45)
      local sh = retinaGo:GetComponent("Shape"); if sh then sh.color = Color(0.02, 0.02, 0.03, 0.82); sh.borderWidth = 0 end
    end
  end
  if retinaGo then
    local sdR = s0 and s0:GetComponent("StrikeDirector")
    retinaGo:SetActive(on and not (sdR and sdR.getBlind() > 0))   -- only once the blur has cleared, on top of everything
    local lv = tonumber(st0 and st0.get("aaron.retinaLevel")) or 1
    retinaGo:GetComponent("RectTransform").sizeDelta = Vector2(40 + 80 * lv, 32 + 64 * lv)
  end
end
function easTick(dt)
  local lp = easPanel()
  if lp and lp.getOwner() == "eas_radio" then
    local e = lp.consumeEvent()
    while e ~= "" do if e == "close" or e == "btn:1" then lp.close() end; e = lp.consumeEvent() end
  end
  if easPending then easPending.t -= dt; if easPending.t <= 0 then local d = easPending.day; easPending = nil; showEASForDay(d) end end
end
function onSceneChanged(sceneName)
  easOnScene(SceneManager.GetActiveScene().name)
  hideObjective()   -- each scene shows its own objective again
  local show = sceneName ~= "MainMenu"
  if topBar then topBar:SetActive(show) end
  if controlsGo then controlsGo:SetActive(show and sceneName ~= "Shelter"); controlsAge = 0 end
  seenLoc = -1   -- refresh the hint for the new scene
  miniWanted = show; if minimapGo then minimapGo:SetActive(show and miniPower) end
  if healthBar then healthBar:SetActive(show) end
  if armorBar then armorBar:SetActive(show) end
  if staminaBar then staminaBar:SetActive(show) end
  if subGo then subGo:SetActive(false) end
  hidePrompt()
  hideCard()
  if toastGo then toastGo:SetActive(false) end
end

function showPrompt(label)
  if not promptGo then return end
  promptLabel.text = label
  -- a compact pill sized to its text
  local w = math.min(520, promptLabel:GetPreferredValues(label).x + 4)
  local lrt = promptLabel.gameObject:GetComponent("RectTransform")
  lrt.sizeDelta = Vector2(w, lrt.sizeDelta.y)
  local prt = promptGo:GetComponent("RectTransform")
  prt.sizeDelta = Vector2(40 + w + 16, prt.sizeDelta.y)
  if not promptGo.activeSelf then promptAge = 0 end
  promptGo:SetActive(true)
end

function hidePrompt()
  if promptGo then promptGo:SetActive(false) end
end

-- statusKind: "open", "closed", "info" or "" (no status line)
function showCard(title, body, status, statusKind)
  if not cardGo then return end
  cardTitle.text = title
  cardBody.text = body
  if cardHint then
    cardHint.text = status or ""
    if statusKind == "open" then cardHint.color = GREEN
    elseif statusKind == "closed" then cardHint.color = RED
    else cardHint.color = AMBER end
  end
  cardAge = 0
  cardTimer = self.cardDuration
  cardGo:SetActive(true)
end

function hideCard()
  if cardGo then cardGo:SetActive(false) end
end

function isCardOpen()
  return cardGo ~= nil and cardGo.activeSelf
end

-- subtitles: spoken lines (TV, radio, NPCs). Shown only with subtitles on, unless forced.
function showSubtitle(text, seconds, force)
  if not subGo then return end
  if not force and settings and not settings.getSubtitles() then return end
  subLabel.text = text
  subTimer = seconds or 5
  subGo:SetActive(true)
end

-- objective box (top left): tutorial steps, current goal
function showObjective(text)
  if not objGo or not objLabel then return end
  if objCaption then objCaption.text = L("hud.objective") end
  objLabel.text = text
  objGo:SetActive(true)
end
function hideObjective() if objGo then objGo:SetActive(false) end end

-- the minimap is the phone's GPS: MapSystem switches it off while the battery is at 0
function setMinimapPower(on)
  if on == miniPower then return end
  miniPower = on
  if minimapGo then minimapGo:SetActive(miniWanted and miniPower) end
end
function setMinimapVisible(b)
  miniWanted = b; if minimapGo then minimapGo:SetActive(b and miniPower) end
  if healthBar then healthBar:SetActive(b) end; if armorBar then armorBar:SetActive(b) end
end

-- WEA (Wireless Emergency Alert) banner: generic phone alert card, body in caps (max 360 chars)
local weaGo, weaTitle, weaTime, weaBody, weaHint, weaT = nil, nil, nil, nil, nil, 0
function showWEA(title, body, when)
  if not weaGo then
    local t = find("WEA")
    if not t then return end
    weaGo = t.gameObject
    weaTitle = t:Find("WEA Title").gameObject:GetComponent("Text"); weaTime = t:Find("WEA Time").gameObject:GetComponent("Text")
    weaBody = t:Find("WEA Body").gameObject:GetComponent("Text"); weaHint = t:Find("WEA Hint").gameObject:GetComponent("Text")
    t.gameObject:GetComponent("Shape"):OnPointerDown(function() if weaT > 1 then weaGo:SetActive(false) end end)
  end
  weaTitle.text = title; weaTime.text = when or ""; weaBody.text = string.sub(body, 1, 360); weaHint.text = L("wea.hint")
  weaGo:SetActive(true); weaT = 0
end
function hideWEA() if weaGo then weaGo:SetActive(false) end end
function isWEAShown() return weaGo ~= nil and weaGo.activeSelf end
function tickWEA(dt)
  if weaGo and weaGo.activeSelf then
    weaT += dt
    if weaT > 1 and (Input.GetKeyDown("return") or Input.GetKeyDown("escape")) then weaGo:SetActive(false) end
    if weaT > 40 then weaGo:SetActive(false) end
  end
end
-- the shockwave countdown band (StrikeDirector)
local shockGo, shockT = nil, nil
function showShock(text)
  if not shockGo then local t = find("Shock"); shockGo = t and t.gameObject; shockT = t and t:Find("ShockText").gameObject:GetComponent("Text") end
  if shockGo then shockGo:SetActive(true) end
  if shockT then shockT.text = text end
end
function hideShock() if not shockGo then local t = find("Shock"); shockGo = t and t.gameObject end; if shockGo then shockGo:SetActive(false) end end
function showToast(text)
  if not toastGo then return end
  toastLabel.text = text
  toastAge = 0
  toastTimer = self.toastDuration
  toastGo:SetActive(true)
end
