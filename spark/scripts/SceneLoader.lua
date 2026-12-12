-- SceneLoader: one scene per map, with a fade-to-black loading transition.
-- Map scenes: "MainMenu", "Map1_Station", "Scene" (the city).
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Session, saving & scenes
-- Inputs (inspector properties): fadeTime (float), holdTime (float)
-- API (functions other scripts call): getSceneName, isBusy, load
-- Events / hooks: onSceneReady
-- Talks to: Hud, Localization, SessionState, SettingsManager
-- Config keys read: none
-- Session keys (SessionState): none
-- ──────────────────────────────────────────────────
properties = {
  fadeTime = { type = float, default = 0.7 },
  holdTime = { type = float, default = 0.6 },
}

local fader, faderShape, label, hud, settings, loc
local state = "idle"
local alpha = 0
local target = ""
local hold = 0

local function setAlpha(a)
  alpha = a
  if faderShape then faderShape.color = Color(0.02, 0.025, 0.035, a) end
  if label then label.color = Color(0.96, 0.95, 0.93, a) end
end

function start()
  local f = go.transform:Find("Session UI/Fader")
  fader = f and f.gameObject
  if fader then
    faderShape = fader:GetComponent("Shape")
    local l = f:Find("Label")
    label = l and l.gameObject:GetComponent("Text")
    fader:SetActive(false)
  end
  local h = go.transform:Find("Session UI/HUD")
  hud = h and h.gameObject:GetComponent("Hud")
  settings = go:GetComponent("SettingsManager")
  loc = go:GetComponent("Localization")
  onSceneReady(getSceneName())
end

function getSceneName() return SceneManager.GetActiveScene().name end
function isBusy() return state ~= "idle" end
-- a quick fade used by the indoor/outdoor switch (CutawayController); ignored while a scene is loading
function setFade(a) if state == "idle" then setAlpha(a) end end

function load(sceneName)
  if state ~= "idle" or sceneName == nil or sceneName == "" then return end
  target = sceneName
  state = "out"
  Time.timeScale = 1
  if label and loc then label.text = loc.t("load." .. sceneName) end
  if hud then hud.hidePrompt(); hud.hideCard() end
  setAlpha(0)
  if fader then fader:SetActive(true) end
end

function onSceneReady(name)
  if hud then hud.onSceneChanged(name) end
  -- climbing out of a manhole (or in through one): start at that spot, "scene|x|z"
  local ss = go:GetComponent("SessionState")
  local sp = ss and ss.get("spawn.pending")
  if sp then
    local sc, x, z = string.match(sp, "([^|]+)|([%d%.%-]+)|([%d%.%-]+)")
    if sc == name then
      ss.set("spawn.pending", nil)
      local p = go.Find("Player")
      if p then
        local cc = p:GetComponent("CharacterController")
        if cc then cc.enabled = false end
        p.transform.position = Vector3(tonumber(x) or 0, 0.5, tonumber(z) or 0)
        if cc then cc.enabled = true end
      end
    end
  end
  if settings then settings.applyAudio() end
end

function update()
  local dt = math.min(Time.unscaledDeltaTime, 0.05)
  if state == "out" then
    setAlpha(math.min(1, alpha + dt / self.fadeTime))
    if alpha >= 1 then
      state = "loading"
      hold = 0
      SceneManager.LoadScene(target)
    end
  elseif state == "loading" then
    if getSceneName() == target then
      hold = hold + dt
      if hold >= self.holdTime then
        onSceneReady(target)
        state = "in"
      end
    end
  elseif state == "in" then
    setAlpha(math.max(0, alpha - dt / self.fadeTime))
    if alpha <= 0 then
      if fader then fader:SetActive(false) end
      state = "idle"
    end
  end
end
