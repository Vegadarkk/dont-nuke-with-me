-- WeatherManager: clear / overcast / fog / drizzle / rain / wind, following a scripted
-- mid-September Tacoma schedule with smooth transitions. Scripts read rain, fog, wetness,
-- wind (direction and strength, for fallout drift later) and a daily forecast.
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Weather & daylight
-- Inputs (inspector properties): transitionSeconds (float)
-- API (functions other scripts call): getState, getRain, getFog, getDim, getWetness, getWindSpeed, getWindDir,
--   getWindVector, getForecastState, getForecastHigh, getForecastLow, getForecastRainChance,
--   getForecastWindDir, getForecastWindSpeed, getDayIndex, forceState
-- Events / hooks: none
-- Talks to: TimeManager
-- Config keys read: none
-- Session keys (SessionState): none
-- ──────────────────────────────────────────────────
properties = {
  transitionSeconds = { type = float, default = 25.0 },
}

local P = {
  clear    = { rain = 0.0,  fog = 0.55, wind = 3,  dim = 1.0 },
  overcast = { rain = 0.0,  fog = 1.0,  wind = 4,  dim = 0.82 },
  fog      = { rain = 0.0,  fog = 2.6,  wind = 1,  dim = 0.75 },
  drizzle  = { rain = 0.35, fog = 1.35, wind = 4,  dim = 0.72 },
  rain     = { rain = 1.0,  fog = 1.6,  wind = 7,  dim = 0.62 },
  wind     = { rain = 0.1,  fog = 0.7,  wind = 13, dim = 0.8 },
}
local SCHEDULE = {
  [0] = { {0, "fog"}, {10, "overcast"}, {15, "drizzle"}, {20, "overcast"} },
  [1] = { {0, "overcast"}, {5, "fog"}, {11, "overcast"}, {17, "rain"}, {21, "drizzle"} },
  [2] = { {0, "drizzle"}, {7, "fog"}, {12, "overcast"}, {16, "clear"}, {21, "overcast"} },
  [3] = { {0, "overcast"}, {6, "fog"}, {10, "drizzle"}, {14, "wind"}, {19, "rain"} },
  [4] = { {0, "rain"}, {6, "drizzle"}, {11, "overcast"}, {18, "drizzle"} },
  [5] = { {0, "fog"}, {10, "overcast"}, {13, "clear"}, {19, "overcast"} },
  [6] = { {0, "overcast"}, {4, "fog"}, {9, "drizzle"}, {15, "rain"}, {20, "wind"} },
  [7] = { {0, "wind"}, {5, "overcast"}, {12, "drizzle"} },
}
local TEMPS = { [0] = {17, 11}, {16, 12}, {18, 11}, {15, 10}, {14, 11}, {19, 10}, {16, 11}, {15, 9} }
local WIND_DIR = { [0] = 200, 190, 170, 240, 210, 180, 230, 260 }

local tm
local cur = { rain = 0, fog = 1, wind = 3, dim = 0.8 }
local wet = 0.2
local forced, forcedUntil = nil, -1
local t = 0

function awake() tm = go:GetComponent("TimeManager") end

local function dayIndex() return if tm then math.clamp(tm.getDaysElapsed(), 0, 7) else 0 end

local function scheduled(d, h)
  local s = SCHEDULE[d] or SCHEDULE[7]
  local st = s[1][2]
  for _, seg in ipairs(s) do if h >= seg[1] then st = seg[2] end end
  return st
end

function getState()
  if forced and tm and tm.getElapsedMinutes() < forcedUntil then return forced end
  forced = nil
  return scheduled(dayIndex(), if tm then tm.getHourFloat() else 3)
end

function update()
  local dt = Time.deltaTime
  t = t + dt
  local target = P[getState()] or P.overcast
  local k = math.min(1, dt / math.max(1, self.transitionSeconds))
  for key, v in pairs(target) do cur[key] = cur[key] + (v - cur[key]) * k * 3 end
  -- surfaces soak quickly in rain and dry slowly
  local wetTarget = math.min(1, cur.rain * 1.6)
  local rate = if wetTarget > wet then 0.05 else 0.006
  wet = wet + (wetTarget - wet) * math.min(1, dt * rate * 10)
end

function getRain() return cur.rain end
function getFog() return cur.fog end
function getDim() return cur.dim end
function getWetness() return wet end
function getWindSpeed() return cur.wind * (0.85 + 0.15 * math.sin(t * 0.37)) end
function getWindDir() return (WIND_DIR[dayIndex()] or 200) + 18 * math.sin(t * 0.05) end
-- unit vector the wind blows TOWARD (direction is meteorological: where it comes from)
function getWindVector()
  local a = math.rad(getWindDir() + 180)
  return Vector3(math.sin(a), 0, math.cos(a))
end

-- daily forecast, d = 0 for September 14
function getForecastState(d)
  local s = SCHEDULE[d] or SCHEDULE[7]
  local hours = {}
  for i, seg in ipairs(s) do
    local nxt = if s[i + 1] then s[i + 1][1] else 24
    hours[seg[2]] = (hours[seg[2]] or 0) + (nxt - seg[1])
  end
  local best, bh = "overcast", -1
  for st, h in pairs(hours) do
    local w = h + (if st == "rain" or st == "drizzle" then 2 else 0)
    if w > bh then best, bh = st, w end
  end
  return best
end
function getForecastHigh(d) return (TEMPS[d] or TEMPS[7])[1] end
function getForecastLow(d) return (TEMPS[d] or TEMPS[7])[2] end
function getForecastRainChance(d)
  local s = SCHEDULE[d] or SCHEDULE[7]
  local wetH = 0
  for i, seg in ipairs(s) do
    local nxt = if s[i + 1] then s[i + 1][1] else 24
    if seg[2] == "rain" then wetH = wetH + (nxt - seg[1]) elseif seg[2] == "drizzle" then wetH = wetH + (nxt - seg[1]) * 0.6 end
  end
  return math.clamp(math.floor(wetH / 24 * 100 + 15), 5, 95)
end
function getForecastWindDir(d) return WIND_DIR[d] or 200 end
function getForecastWindSpeed(d)
  local st = getForecastState(d)
  return (P[st] or P.overcast).wind
end
function getDayIndex() return dayIndex() end

-- testing aid: force a state for a number of game minutes
function forceState(state, minutes)
  if P[state] and tm then forced = state; forcedUntil = tm.getElapsedMinutes() + (minutes or 120) end
end
