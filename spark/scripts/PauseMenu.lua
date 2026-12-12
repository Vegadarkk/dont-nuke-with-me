-- PauseMenu: Echap / P / gamepad Start pauses; Resume, Settings, Quit to menu.
-- Also drives the Settings panel, which the main menu opens too.
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Session, saving & scenes
-- Inputs (inspector properties): none
-- API (functions other scripts call): pause, resume, openSettings, closeSettings, quitToMenu, isPaused,
--   isSettingsOpen
-- Events / hooks: none
-- Talks to: Hud, Localization, PhoneManager, SaveSlot, SceneLoader, SessionState, SettingsManager
-- Config keys read: none
-- Session keys (SessionState): none
-- ──────────────────────────────────────────────────
local pauseGo, settingsGo
local loader, settings, loc
local paused = false
local settingsFrom = "pause"
local pad = nil
local AMBER = Color(0.94, 0.66, 0.19, 1)
local DARK = Color(0.12, 0.13, 0.16, 1)

local function obj(path)
  local t = go.transform:Find(path)
  if not t then Debug.LogWarning("PauseMenu: missing " .. path) end
  return t and t.gameObject
end
local function comp(path, kind)
  local o = obj(path)
  return o and o:GetComponent(kind)
end

local function highlight(path, on)
  local sh = comp(path, "Shape")
  if sh then sh.color = if on then AMBER else DARK end
  local lbl = comp(path .. "/Label", "Text")
  if lbl then lbl.color = if on then Color(0.06, 0.06, 0.07, 1) else Color(0.92, 0.91, 0.88, 1) end
end

local function sync()
  if not settings then return end
  highlight("Session UI/Settings/Panel/LayoutRow/Azerty", settings.isAzerty())
  highlight("Session UI/Settings/Panel/LayoutRow/Qwerty", not settings.isAzerty())
  local lang = if loc then loc.getLanguage() else "fr"
  highlight("Session UI/Settings/Panel/LangRow/FR", lang == "fr")
  highlight("Session UI/Settings/Panel/LangRow/EN", lang == "en")
  local m = comp("Session UI/Settings/Panel/MasterRow/Slider", "Slider")
  if m then m:SetValueWithoutNotify(settings.getMaster()) end
  local mu = comp("Session UI/Settings/Panel/MusicRow/Slider", "Slider")
  if mu then mu:SetValueWithoutNotify(settings.getMusic()) end
  local fx = comp("Session UI/Settings/Panel/SfxRow/Slider", "Slider")
  if fx then fx:SetValueWithoutNotify(settings.getSfx()) end
  local st = comp("Session UI/Settings/Panel/SubsRow/Toggle", "Toggle")
  if st then st:SetIsOnWithoutNotify(settings.getSubtitles()) end
end

local function onClick(path, fn)
  local b = comp(path, "Button")
  if b then b:OnClick(fn) end
end

function start()
  pauseGo = obj("Session UI/Pause")
  settingsGo = obj("Session UI/Settings")
  loader = go:GetComponent("SceneLoader")
  settings = go:GetComponent("SettingsManager")
  loc = go:GetComponent("Localization")
  if pauseGo then pauseGo:SetActive(false) end
  if settingsGo then settingsGo:SetActive(false) end
  onClick("Session UI/Pause/Panel/Resume", function() resume() end)
  onClick("Session UI/Pause/Panel/Settings", function() openSettings(false) end)
  onClick("Session UI/Pause/Panel/Quit", function() quitToMenu() end)
  onClick("Session UI/Settings/Panel/Back", function() closeSettings() end)
  onClick("Session UI/Settings/Panel/LayoutRow/Azerty", function() settings.setLayout("azerty"); sync() end)
  onClick("Session UI/Settings/Panel/LayoutRow/Qwerty", function() settings.setLayout("qwerty"); sync() end)
  onClick("Session UI/Settings/Panel/LangRow/FR", function() loc.setLanguage("fr"); sync() end)
  onClick("Session UI/Settings/Panel/LangRow/EN", function() loc.setLanguage("en"); sync() end)
  local m = comp("Session UI/Settings/Panel/MasterRow/Slider", "Slider")
  if m then m:OnValueChanged(function(v) settings.setMaster(v) end) end
  local mu = comp("Session UI/Settings/Panel/MusicRow/Slider", "Slider")
  if mu then mu:OnValueChanged(function(v) settings.setMusic(v) end) end
  local fx = comp("Session UI/Settings/Panel/SfxRow/Slider", "Slider")
  if fx then fx:OnValueChanged(function(v) settings.setSfx(v) end) end
  local st = comp("Session UI/Settings/Panel/SubsRow/Toggle", "Toggle")
  if st then st:OnValueChanged(function(on) settings.setSubtitles(on) end) end
  pad = Gamepad.get(1)
end

function update()
  if not pad then pad = Gamepad.get(1) end
  local pressed = Input.GetKeyDown("Escape") or Input.GetKeyDown("p")
    or (pad ~= nil and pad:wasPressed("start"))
  if not pressed then return end
  -- Escape closes the phone or the map first (they handle it themselves)
  local phoneMgr = go:GetComponent("PhoneManager")
  local st = go:GetComponent("SessionState")
  if not paused and st and (st.get("uiOpen") or Time.unscaledTime - (st.get("uiClosedAt") or -10) < 0.2) then return end
  if not paused and phoneMgr and phoneMgr.isBusy() and not Input.GetKeyDown("p") then return end
  if settingsGo and settingsGo.activeSelf then
    closeSettings()
    return
  end
  -- an open inspection card closes first
  if not paused then
    local h = go.transform:Find("Session UI/HUD")
    local hd = h and h.gameObject:GetComponent("Hud")
    if hd and hd.isCardOpen() then hd.hideCard(); return end
  end
  if loader and (loader.isBusy() or loader.getSceneName() == "MainMenu") then return end
  if paused then resume() else pause() end
end

function pause()
  paused = true
  Time.timeScale = 0
  if pauseGo then pauseGo:SetActive(true) end
end

function resume()
  paused = false
  Time.timeScale = 1
  if pauseGo then pauseGo:SetActive(false) end
  if settingsGo then settingsGo:SetActive(false) end
end

function openSettings(fromMenu)
  settingsFrom = if fromMenu then "menu" else "pause"
  if pauseGo then pauseGo:SetActive(false) end
  if settingsGo then settingsGo:SetActive(true) end
  sync()
end

function closeSettings()
  if settingsGo then settingsGo:SetActive(false) end
  if settingsFrom == "pause" and paused and pauseGo then pauseGo:SetActive(true) end
end

function quitToMenu()
  local slot = go:GetComponent("SaveSlot")
  if slot then slot.saveAndQuit() end
  resume()
  if loader then loader.load("MainMenu") end
end

function isPaused() return paused end
function isSettingsOpen() return settingsGo ~= nil and settingsGo.activeSelf end
