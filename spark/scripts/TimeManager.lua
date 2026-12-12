-- TimeManager: the game clock. 1 in-game day = realSecondsPerDay real seconds.
-- Lives on the persistent Game Session, so time carries over between maps.
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Time & calendar
-- Inputs (inspector properties): startMonth (int), startDay (int), startWeekday (int), startHour (int),
--   startMinute (int), realSecondsPerDay (float), strikeInDays (float), timeScale (float), paused (bool)
-- API (functions other scripts call): getMinuteOfDay, getHourFloat, getHour, getMinute, getDayFraction,
--   getDaysElapsed, getElapsedMinutes, getWeekday, getMonth, getDayOfMonth, strikeMin, getStrikeMinutesLeft,
--   getStrikeDaysLeft, skipMinutes, setPaused, setClockScale, realTimeScale, reset
-- Events / hooks: none
-- Talks to: GameConfig, SessionState
-- Config keys read: strikeEarlyChance, strikeSplit, strikeWindowEnd, strikeWindowStart
-- Session keys (SessionState): none
-- ──────────────────────────────────────────────────
properties = {
  startMonth = { type = int, default = 9 },
  startDay = { type = int, default = 14 },
  startWeekday = { type = int, default = 0 },   -- 0 = Sunday (September 14 is a Sunday)
  startHour = { type = int, default = 3 },
  startMinute = { type = int, default = 12 },
  realSecondsPerDay = { type = float, default = 600.0 },
  strikeInDays = { type = float, default = 7.0 },
  timeScale = { type = float, default = 1.0 },
  paused = { type = bool, default = false },
}

local DAYS_IN = { 31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31 }
local MINUTES_PER_DAY = 1440

local elapsed = 0.0
local startOfDay = 0.0

function awake()
  startOfDay = self.startHour * 60 + self.startMinute
end

function update()
  if self.paused then return end
  elapsed = elapsed + Time.deltaTime * (MINUTES_PER_DAY / self.realSecondsPerDay) * self.timeScale
end

local function absMinutes() return startOfDay + elapsed end

function getMinuteOfDay() return absMinutes() % MINUTES_PER_DAY end
function getHourFloat() return getMinuteOfDay() / 60 end
function getHour() return math.floor(getMinuteOfDay() / 60) end
function getMinute() return math.floor(getMinuteOfDay() % 60) end
function getDayFraction() return getMinuteOfDay() / MINUTES_PER_DAY end
function getDaysElapsed() return math.floor(absMinutes() / MINUTES_PER_DAY) end
function getElapsedMinutes() return elapsed end
function getWeekday() return (self.startWeekday + getDaysElapsed()) % 7 end

function getMonth()
  local m, d = self.startMonth, self.startDay + getDaysElapsed()
  while d > DAYS_IN[m] do d = d - DAYS_IN[m]; m = m % 12 + 1 end
  return m
end

function getDayOfMonth()
  local m, d = self.startMonth, self.startDay + getDaysElapsed()
  while d > DAYS_IN[m] do d = d - DAYS_IN[m]; m = m % 12 + 1 end
  return d
end

-- the strike's minute (elapsed game minutes), rolled once per run and kept in the session state;
-- nothing ever shows it before it happens
function strikeMin()
  local st = go:GetComponent("SessionState")
  local v = st and tonumber(st.get("strike.min"))
  if v then return v end
  local cfg = go:GetComponent("GameConfig")
  local function num(k, d) local x = cfg and cfg.num(k); return if x then x else d end
  local a, split, b = num("strikeWindowStart", 165), num("strikeSplit", 180), num("strikeWindowEnd", 202)
  local mod = if math.random() < num("strikeEarlyChance", 1 / 3) then a + math.random() * (split - a) else split + math.random() * (b - split)
  -- strike day midnight, then the minute of the day
  v = math.floor((self.strikeInDays * MINUTES_PER_DAY - (self.startHour * 60 + self.startMinute)) + mod)
  if st then st.set("strike.min", v) end
  return v
end
function getStrikeMinutesLeft()
  return math.max(0, strikeMin() - elapsed)
end

function getStrikeDaysLeft()
  return math.ceil(getStrikeMinutesLeft() / MINUTES_PER_DAY)
end

function skipMinutes(minutes) elapsed = elapsed + minutes end
function setPaused(p) self.paused = p end
-- clock speed multiplier: the strike sequence runs the clock in real time
function setClockScale(x) self.timeScale = x end
function realTimeScale() return self.realSecondsPerDay / MINUTES_PER_DAY / 60 end
function reset() elapsed = 0 end
