-- AmbientAudio: the city's sound layers, mixed by where Aaron is and what is happening:
-- traffic, crowd murmur (follows how many people are around), rain (follows the weather),
-- gulls near the harbor, shop music inside the mall. Volumes follow the settings sliders
-- (master x effects, master x music for the shop music) and drop indoors.
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: City life: crowd, traffic, ambience
-- Inputs (inspector properties): traffic (AudioSource), crowd (AudioSource), rain (AudioSource),
--   gulls (AudioSource), shopMusic (AudioSource), mall (GameObject)
-- API (functions other scripts call): none
-- Events / hooks: none
-- Talks to: CrowdManager, CutawayBuilding, SettingsManager, TimeManager, WeatherManager
-- Config keys read: none
-- Session keys (SessionState): none
-- ──────────────────────────────────────────────────
properties = {
  traffic = { type = AudioSource },
  crowd = { type = AudioSource },
  rain = { type = AudioSource },
  gulls = { type = AudioSource },
  shopMusic = { type = AudioSource },
  mall = { type = GameObject },
}

local settings, weather, tm, crowdMgr, mallCut
local timer = 0
local function startLoop(a) if a and a.clip and not a.isPlaying then a.loop = true; a:Play() end end

function start()
  local s = go.Find("GameSession_Live")
  settings = s and s:GetComponent("SettingsManager")
  weather = s and s:GetComponent("WeatherManager")
  tm = s and s:GetComponent("TimeManager")
  local gm = go.Find("Game Managers")
  crowdMgr = gm and gm:GetComponent("CrowdManager")
  mallCut = self.mall and self.mall:GetComponent("CutawayBuilding")
  for _, a in ipairs({ self.traffic, self.crowd, self.rain, self.gulls, self.shopMusic }) do startLoop(a) end
end

local thrT = 0   -- runs 5 times a second (performance)
function update()
  thrT -= Time.unscaledDeltaTime
  if thrT > 0 then return end
  thrT = 0.2
  timer = timer - (0.2 * Time.timeScale)
  if timer > 0 then return end
  timer = 0.25
  local master = if settings then settings.getMaster() else 1
  local sfx = master * (if settings then settings.getSfx() else 1)
  local music = master * (if settings then settings.getMusic() else 1)
  local inMall = mallCut ~= nil and mallCut.isPlayerInside()
  local outdoor = if inMall then 0.25 else 1
  local h = if tm then tm.getHourFloat() else 12
  local busy = if h < 6 or h > 22 then 0.45 else 1
  if self.traffic then self.traffic.volume = 0.32 * busy * outdoor * sfx end
  if self.crowd then
    local n = if crowdMgr then crowdMgr.getCount() else 4
    self.crowd.volume = math.min(0.55, 0.04 + n * 0.03) * outdoor * sfx
  end
  if self.rain then self.rain.volume = (if weather then weather.getRain() else 0) * 0.75 * (if inMall then 0.35 else 1) * sfx end
  if self.gulls then self.gulls.volume = 0.6 * sfx end
  if self.shopMusic then self.shopMusic.volume = 0.5 * music end
  for _, a in ipairs({ self.traffic, self.crowd, self.rain, self.gulls, self.shopMusic }) do startLoop(a) end
end
