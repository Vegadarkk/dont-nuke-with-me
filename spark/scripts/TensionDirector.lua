-- TensionDirector (city): turns the TensionManager's day-by-day state into things you see.
-- Night convoys with lights off and helicopters from Sept 16, checkpoints from Sept 17,
-- emptying shelves from Sept 18, the gas cut on Sept 20 ~03:00 (sold-out signs, closed cafe),
-- then the looted FreshWay. Crowds, queues and arguments come with the living city (3C).
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Week tension & news
-- Inputs (inspector properties): convoy (GameObject), helicopter (GameObject), checkpoints (GameObject),
--   shelves (GameObject), gasCutSigns (GameObject), looting (GameObject), alarmLight (GameObject),
--   convoySpeed (float), heliEveryHours (float)
-- API (functions other scripts call): none
-- Events / hooks: none
-- Talks to: TensionManager, TimeManager
-- Config keys read: none
-- Session keys (SessionState): none
-- ──────────────────────────────────────────────────
properties = {
  convoy = { type = GameObject },        -- children are vehicles, driven along S 38th St
  helicopter = { type = GameObject },
  checkpoints = { type = GameObject },
  shelves = { type = GameObject },       -- FreshWay products: hidden one by one as shortages grow
  gasCutSigns = { type = GameObject },
  looting = { type = GameObject },
  alarmLight = { type = GameObject },
  convoySpeed = { type = float, default = 11.0 },
  heliEveryHours = { type = float, default = 2.5 },
}

local ten, tm
local timer = 0
local convoyX = -160
local heliT = -1
local lastHeliHour = -99
local vehicles = {}
local rotor = nil
local shelfKids = {}
local states = {}
local storesTD = nil   -- StoreManager: the hardware store's sold-out banner follows its stove rush

local function setActive(o, b, key)
  if not o then return end
  if states[key] ~= b then states[key] = b; o:SetActive(b) end
end

function start()
  local s = go.Find("GameSession_Live")
  ten = s and s:GetComponent("TensionManager")
  tm = s and s:GetComponent("TimeManager")
  storesTD = s and s:GetComponent("StoreManager")
  if self.convoy then
    local t = self.convoy.transform
    for i = 0, t.childCount - 1 do table.insert(vehicles, t:GetChild(i)) end
  end
  if self.helicopter then local r = self.helicopter.transform:Find("Rotor"); rotor = r end
  if self.shelves then
    local t = self.shelves.transform
    for i = 0, t.childCount - 1 do table.insert(shelfKids, t:GetChild(i).gameObject) end
  end
  setActive(self.convoy, false, "convoy")
  setActive(self.helicopter, false, "heli")
end

local thrT = 0   -- runs 5 times a second (performance)
function update()
  thrT -= Time.unscaledDeltaTime
  if thrT > 0 then return end
  thrT = 0.2
  if not ten then return end
  local dt = (0.2 * Time.timeScale)
  -- convoy: drives east along the eastbound lane of S 38th, then loops
  local convoyOn = ten.isMilitaryNight()
  setActive(self.convoy, convoyOn, "convoy")
  if convoyOn then
    convoyX = convoyX + self.convoySpeed * dt
    if convoyX > 70 then convoyX = -170 end
    for i, v in ipairs(vehicles) do v.position = Vector3(convoyX - (i - 1) * 16, 0.05, -63.6) end
  end
  -- helicopter pass every few game hours from day 3
  if self.helicopter then
    if heliT < 0 and ten.isHelicopterDay() and tm then
      local h = tm.getElapsedMinutes() / 60
      if h - lastHeliHour >= self.heliEveryHours then
        lastHeliHour = h; heliT = 0
        local snd = self.helicopter:GetComponent("AudioSource")
        if snd and snd.clip then snd:Play() end
      end
    end
    if heliT >= 0 then
      heliT = heliT + dt / 26
      setActive(self.helicopter, true, "heli")
      local a, b = Vector3(-190, 55, -190), Vector3(110, 55, 90)
      self.helicopter.transform.position = a + (b - a) * heliT
      self.helicopter.transform.rotation = Quaternion.LookRotation(b - a)
      if rotor then rotor:Rotate(Vector3(0, 1400 * dt, 0)) end
      if heliT >= 1 then heliT = -1; setActive(self.helicopter, false, "heli") end
    end
  end
  timer = timer - dt
  if timer > 0 then return end
  timer = 1
  setActive(self.checkpoints, ten.isCheckpoints(), "cp")
  setActive(self.gasCutSigns, ten.isGasCut(), "gas")
  -- "sold out" goes up at the hardware store only once its stove rush has emptied the shelves
  if self.gasCutSigns then
    local so = self.gasCutSigns.transform:Find("Hardware Sold Out")
    if so then setActive(so.gameObject, storesTD == nil or storesTD.rushSoldOut("hardware_store"), "soldout") end
  end
  local loot = ten.isLooting()
  setActive(self.looting, loot, "loot")
  local lvl = ten.getShortageLevel()
  local n = #shelfKids
  local hideCount = math.floor(n * ({ 0, 0.34, 0.67, 0.9 })[lvl + 1] + 0.5)
  if loot then hideCount = n end
  for i, k in ipairs(shelfKids) do
    local want = i > hideCount
    if k.activeSelf ~= want then k:SetActive(want) end
  end
  if self.alarmLight then
    local l = self.alarmLight:GetComponent("Light")
    if l then l.enabled = loot and (math.floor(Time.time * 2) % 2 == 0) end
  end
end
