-- PhoneManager: Aaron's phone state. Battery drains slowly (faster with the screen on) and
-- charges at home (wall charger), on shelter power, from a solar charger in daylight or slowly from a hand-crank
-- radio; the offline map can be downloaded while the network is up. After the strike the network dies but GPS
-- keeps working. Battery and offline map are mirrored in the session state so a saved game keeps them.
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: HUD, phone & status
-- Inputs (inspector properties): startBattery (float), drainPerGameHour (float), chargePerGameHour (float),
--   downloadSeconds (float)
-- API (functions other scripts call): networkUp, getBattery, isCharging, isOpen, setOpen, isBusy,
--   getOfflineState, getDownloadProgress, hasOfflineMap, startDownload, getChargeSource, onLoaded, reset
-- Events / hooks: none
-- Talks to: TimeManager, Inventory, WeatherManager, SessionState, GameConfig, ShelterSim
-- Config keys read: GameConfig tune("phone")
-- Session keys (SessionState): phone.battery, phone.offline
-- ──────────────────────────────────────────────────
properties = {
  startBattery = { type = float, default = 64.0 },
  drainPerGameHour = { type = float, default = 3.0 },
  chargePerGameHour = { type = float, default = 40.0 },
  downloadSeconds = { type = float, default = 6.0 },
}

local tm
local battery = 64
local open = false
local offline = "none"   -- none / downloading / done
local progress = 0
local charging = false
local chargeTimer = 0
local lastMin = nil
local playerObj
local state, inv, wm, cfgP
local rate, source = 0, ""     -- current charge rate (% per game hour) and where it comes from
local lastSaved = nil          -- battery value last written to (or taken from) the session state
local DEF = { shelterPerHour = 40, solarPerHour = 18, solarFrom = 8, solarTo = 18, crankPerHour = 6 }

function awake()
  tm = go:GetComponent("TimeManager")
  state = go:GetComponent("SessionState")
  inv = go:GetComponent("Inventory")
  wm = go:GetComponent("WeatherManager")
  battery = self.startBattery
end

function networkUp() return tm == nil or tm.getStrikeMinutesLeft() > 0 end

local function nearCharger()
  if not go.IsAlive(playerObj) then playerObj = go.Find("Player"); if not playerObj then return false end end
  local p = playerObj.transform.position
  local n = go.GetGameObjectWithTagCount("ChargeZone")
  for i = 0, n - 1 do
    local z = go.GetGameObjectWithTagAt("ChargeZone", i)
    if z then
      local q = z.transform.position
      if (p.x - q.x) ^ 2 + (p.z - q.z) ^ 2 < 16 and math.abs(p.y - q.y) < 2.5 then return true end
    end
  end
  return false
end

local function cfg()
  if cfgP == nil then local c = go:GetComponent("GameConfig"); cfgP = (c and c.tune("phone")) or DEF end
  return cfgP
end
-- best charge source right now: % per game hour and its name ("wall", "shelter", "solar", "dynamo" or "")
local function chargeRate()
  if networkUp() and nearCharger() then return self.chargePerGameHour, "wall" end   -- wall sockets die with the grid at the strike
  local c = cfg()
  local scene = SceneManager.GetActiveScene().name
  -- Mikko's vault (far interior of the city scene): the charger desk works while the vault's generator or solar runs
  if scene == "Scene" and go.IsAlive(playerObj) and playerObj.transform.position.z > 600 then
    local desk = go.Find("Charger Desk")
    local vp = go.Find("Vault Power")
    local vpc = vp and vp:GetComponent("VaultPower")
    if desk and vpc and vpc.sourceOn() and (desk.transform.position - playerObj.transform.position).magnitude < 4 then
      return c.shelterPerHour, "shelter"
    end
  end
  if scene == "Shelter" then
    local o = go.Find("Shelter Controller")
    local sim = o and o:GetComponent("ShelterSim")
    if sim and (sim.pool_("power") > 0 or (sim.isGenOn() and sim.pool_("gen") > 0)) then return c.shelterPerHour, "shelter" end
  end
  if inv then
    if scene ~= "Shelter" and scene ~= "Sewers" and scene ~= "MainMenu" and inv.count("aaron", "solar_charger") > 0 then
      local h = tm.getHourFloat()
      if h >= c.solarFrom and h < c.solarTo then return c.solarPerHour * (if wm then wm.getDim() else 1), "solar" end
    end
    if not open and inv.count("aaron", "crank_radio") + (if scene == "Shelter" then inv.count("shelter", "crank_radio") else 0) > 0 then
      return c.crankPerHour, "dynamo"
    end
  end
  return 0, ""
end

function update()
  if not tm then return end
  local m = tm.getElapsedMinutes()
  if lastMin == nil then lastMin = m end
  local dm = m - lastMin
  lastMin = m
  -- a loaded save puts "phone.battery" back in the session state: take it over when it is not what was written here
  if state then
    local sb = state.get("phone.battery")
    if sb ~= nil and sb ~= lastSaved then battery = tonumber(sb) or battery; lastSaved = sb end
  end
  chargeTimer = chargeTimer - Time.unscaledDeltaTime   -- the shelter screen runs with game time stopped
  if chargeTimer <= 0 then chargeTimer = 0.5; rate, source = chargeRate(); charging = rate > 0 end
  local drain = self.drainPerGameHour * (if open then 3 else 1)
  if source == "wall" or source == "shelter" then
    battery = math.min(100, battery + dm / 60 * rate)
  elseif charging then
    battery = math.clamp(battery + dm / 60 * (rate - drain), 0, 100)
  else
    battery = math.max(0, battery - dm / 60 * drain)
  end
  if offline == "downloading" then
    if not networkUp() or battery <= 0 then offline = "none"; progress = 0
    else
      progress = progress + Time.deltaTime / self.downloadSeconds
      if progress >= 1 then progress = 1; offline = "done"; if state then state.set("phone.offline", true) end; Debug.Log("Offline map downloaded") end
    end
  end
  if battery <= 0 and open then open = false end
  if state then
    local fb = math.floor(battery + 0.5)
    if fb ~= lastSaved then lastSaved = fb; state.set("phone.battery", fb) end
  end
end

function getBattery() return battery end
function isCharging() return charging end
function isOpen() return open end
local closedAt = -10
function setOpen(b)
  if open and not b then closedAt = Time.unscaledTime end
  open = b and battery > 0
end
-- true while open and for a moment after closing, so one Escape press does not also pause
function isBusy() return open or Time.unscaledTime - closedAt < 0.15 end
function getOfflineState() return if offline ~= "done" and state ~= nil and state.get("phone.offline") == true then "done" else offline end
function getChargeSource() return source end
-- called by SaveSlot after a save is loaded: take the saved battery and do not drain for the minutes just restored
function onLoaded()
  lastMin = nil; lastSaved = nil
  local sb = state and state.get("phone.battery")
  if sb ~= nil then battery = tonumber(sb) or battery; lastSaved = sb end
end
function getDownloadProgress() return progress end
function hasOfflineMap() return offline == "done" or (state ~= nil and state.get("phone.offline") == true) end
function startDownload()
  if offline == "none" and not hasOfflineMap() and networkUp() and battery > 3 then offline = "downloading"; progress = 0; return true end
  return false
end
function reset()
  battery = self.startBattery; offline = "none"; progress = 0; open = false; lastSaved = nil
  if state then state.set("phone.battery", nil); state.set("phone.offline", nil) end
end
