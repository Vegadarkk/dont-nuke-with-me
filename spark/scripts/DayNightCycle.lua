-- DayNightCycle: drives the sun/moon light, ambient, sky, fog and street lamps from TimeManager.
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Weather & daylight
-- Inputs (inspector properties): sunriseHour (float), sunsetHour (float), maxSunElevation (float),
--   dayIntensity (float), moonIntensity (float), lampIntensity (float), nightFogColor (Color),
--   nightAmbient (float)
-- API (functions other scripts call): none
-- Events / hooks: none
-- Talks to: TimeManager, WeatherManager
-- Config keys read: none
-- Session keys (SessionState): none
-- ──────────────────────────────────────────────────
properties = {
  sunriseHour = { type = float, default = 6.8 },
  sunsetHour = { type = float, default = 19.3 },
  maxSunElevation = { type = float, default = 42.0 },
  dayIntensity = { type = float, default = 1.15 },
  moonIntensity = { type = float, default = 0.45 },
  lampIntensity = { type = float, default = 6.0 },
  nightFogColor = { type = Color },
  nightAmbient = { type = float, default = 0.5 },
}

local light
local tmRef = nil
local lamps = {}
local lampLevel = -1
local envTimer = 0

local function lerp(a, b, t) return a + (b - a) * t end
local function lerpColor(a, b, t) return Color(lerp(a.r, b.r, t), lerp(a.g, b.g, t), lerp(a.b, b.b, t), 1) end
local function smooth(t) t = math.clamp(t, 0, 1); return t * t * (3 - 2 * t) end

local DAWN = Color(1.0, 0.62, 0.42, 1)
local DAY = Color(0.93, 0.94, 0.95, 1)
local MOON = Color(0.55, 0.65, 0.92, 1)
local FOG_NIGHT = Color(0.06, 0.08, 0.12, 1)
local FOG_DUSK = Color(0.42, 0.35, 0.36, 1)
local FOG_DAY = Color(0.6, 0.65, 0.68, 1)
local SKY_NIGHT = Color(0.32, 0.38, 0.55, 1)
local SKY_DAY = Color(0.5, 0.5, 0.5, 1)

function start()
  light = go:GetComponent("Light")
  local s = go.Find("GameSession_Live")
  tmRef = s and s:GetComponent("TimeManager")
  local n = go.GetGameObjectWithTagCount("StreetLight")
  for i = 0, n - 1 do
    local o = go.GetGameObjectWithTagAt("StreetLight", i)
    local l = o and o:GetComponent("Light")
    if l then table.insert(lamps, l) end
  end
end

-- phase 0 at sunrise, pi at sunset, 2*pi at the next sunrise
local function sunPhase(h)
  local rise, set = self.sunriseHour, self.sunsetHour
  if h >= rise and h <= set then
    return (h - rise) / (set - rise) * math.pi
  end
  local nightLen = 24 - (set - rise)
  local into = (h - set) % 24
  return math.pi + into / nightLen * math.pi
end

local weatherRef = nil

local sunT = 0
function update()
  local tm = tmRef
  if not tm or not light then return end
  sunT -= Time.deltaTime
  if sunT > 0 then return end
  sunT = 0.25
  envTimer = 0
  local h = tm.getHourFloat()
  local phase = sunPhase(h)
  local elev = math.sin(phase)
  local lightPhase, intensity, col
  if elev >= 0 then
    lightPhase = phase
    intensity = self.dayIntensity * smooth(elev * 4)
    col = lerpColor(DAWN, DAY, smooth(elev * 2.5))
  else
    lightPhase = phase - math.pi
    intensity = self.moonIntensity * smooth(-elev * 4)
    col = MOON
  end
  local pitch = math.max(5, math.sin(lightPhase) * self.maxSunElevation)
  local yaw = -90 + 180 * (lightPhase / math.pi)
  go.transform:SetEulerAngles(pitch, yaw, 0)
  if weatherRef == nil then
    local s = go.Find("GameSession_Live")
    weatherRef = s and s:GetComponent("WeatherManager") or false
  end
  local dim = if weatherRef then weatherRef.getDim() else 1
  light.intensity = intensity * dim
  light.color = col

  envTimer = envTimer - Time.deltaTime
  if envTimer > 0 then return end
  envTimer = 0.1
  local dayF = smooth((elev + 0.12) / 0.4)
  local dusk = math.clamp(1 - math.abs(elev) / 0.22, 0, 1) * 0.65
  Environment.ambientIntensity = lerp(self.nightAmbient, 1.0, dayF) * (if weatherRef then 0.75 + 0.25 * weatherRef.getDim() else 1)
  Environment.skyboxExposure = lerp(0.05, 0.85, dayF)
  Environment.skyboxTint = lerpColor(SKY_NIGHT, SKY_DAY, dayF)
  Environment.fogColor = lerpColor(lerpColor(self.nightFogColor or FOG_NIGHT, FOG_DAY, dayF), FOG_DUSK, dusk)
  local level = 1 - smooth((dayF - 0.35) / 0.35)
  if tmRef and tmRef.getStrikeMinutesLeft() <= 0 then level = 0 end   -- the grid is dead after the strike: no street lamps
  if math.abs(level - lampLevel) > 0.01 then
    lampLevel = level
    for _, l in ipairs(lamps) do
      l.intensity = self.lampIntensity * level
      l.enabled = level > 0.01
    end
  end
end
