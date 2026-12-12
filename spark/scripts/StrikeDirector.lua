-- StrikeDirector: the strike on Kitsap, ~30 km away, ~500 kt airburst. The minute is rolled per run
-- (TimeManager.strikeMin, 02:45-03:21) and never shown. When it hits:
--  1) FLASH: the night sky turns white. At 30 km it does not burn; it blinds. Anyone with a line of
--     sight to the northwest sky (outdoors, or by a window facing it) is dazzled for 10-60 s by how
--     directly they faced it; behind a building, wall or vehicle, inside away from windows, or
--     underground: unaffected. A red countdown shows the time to the shockwave (~88 s).
--  2) RUMBLE a few seconds later: the ground shakes, car alarms, dogs (a warning).
--  3) SHOCKWAVE at 0:00: windows burst (flying glass cuts anyone near one), people in the open are
--     thrown (crouched behind something solid: bruises only). Underground, in a shelter or a
--     windowless inner room: safe. Then fallout is minutes away: shelter or underground, or die.
-- The clock runs in real time from the flash until Aaron is under cover from the fallout.
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Strike & fallout
-- Inputs (inspector properties): none
-- API (functions other scripts call): minutesLeft, getOutcome, getPhase, inCountdown, getBlind, getInjury,
--   countdownLeft, reset
-- Events / hooks: none
-- Talks to: Combat, EndingUI, FalloutWind, GameConfig, Hud, Localization, PlayerController, SceneLoader,
--   SessionState, ShelterManager, TimeManager
-- Config keys read: blastDmgMax, blastDmgMin, coverDmg, falloutDelayMax, falloutDelayMin, falloutGraceMin,
--   flashBlindMax, flashBlindMin, glassDmgMax, glassDmgMin, kitsapAzimuth, kitsapElevation, shockSpeed,
--   strikeDistanceKm, weaClockFactor, weaLeadMax, weaLeadMin
-- Session keys (SessionState): sewers.survivedStrike, strike.dazzled, strike.falloutDelay, strike.injury,
--   strike.seen, wea.lead, wea.shown
-- ──────────────────────────────────────────────────
local tm, sm, loader, hud, flash, flashImg, cfg, state, pc
local phase = 0          -- 0 waiting, 1 countdown, 2 after the wave (fallout coming), 3 done
local t = 0
local outcome = ""       -- "city", "shelter", "sewers"
local blind, blindMax = 0, 0
local injured = ""
local rumbled = false
local shockAt = 88
local falloutAt, dustShown = 0, false
local lockT = 0
local function L(k) local loc = go:GetComponent("Localization"); return if loc then loc.t(k) else k end
local function num(k, d) local v = cfg and cfg.num(k); return if v then v else d end

function awake() tm = go:GetComponent("TimeManager"); sm = go:GetComponent("ShelterManager"); loader = go:GetComponent("SceneLoader"); cfg = go:GetComponent("GameConfig"); state = go:GetComponent("SessionState") end
function start()
  local h = go.transform:Find("Session UI/HUD")
  hud = h and h.gameObject:GetComponent("Hud")
  local f = h and h:Find("Flash")
  flash = f and f.gameObject
  flashImg = flash and flash:GetComponent("Shape")
  if flash then flash:SetActive(false) end
end
function minutesLeft() return tm.strikeMin() - tm.getElapsedMinutes() end
function getOutcome() return outcome end
function getPhase() return phase end
function inCountdown() return phase == 1 end
function getBlind() return blind end
function getInjury() return injured end
function countdownLeft() return if phase == 1 then math.max(0, shockAt - t) else 0 end

-- direction of the fireball from Tacoma
local function fireballDir()
  local az, el = math.rad(num("kitsapAzimuth", 315)), math.rad(num("kitsapElevation", 4))
  return Vector3(math.sin(az) * math.cos(el), math.sin(el), math.cos(az) * math.cos(el))
end
local function player() return go.Find("Player") end
-- something solid between Aaron's eyes and the fireball?
local function shadowed(p)
  local hit = Physics.Raycast(p + Vector3(0, 1.6, 0), fireballDir(), 300)
  return hit ~= nil and hit.collider ~= nil
end
local function underRoof(p)
  local hit = Physics.Raycast(p + Vector3(0, 1.9, 0), Vector3(0, 1, 0), 30)
  return hit ~= nil and hit.collider ~= nil
end
-- the nearest window (tagged Window) and whether it lies towards the fireball
local function nearestWindow(p)
  local best, bd = nil, 1e9
  local n = go.GetGameObjectWithTagCount("Window")
  for i = 0, n - 1 do
    local o = go.GetGameObjectWithTagAt("Window", i)
    if o then local d = (o.transform.position - p).magnitude; if d < bd then best, bd = o, d end end
  end
  return best, bd
end

local function setFlash(a) if flashImg then flashImg.color = Color(1, 0.98, 0.92, math.clamp(a, 0, 1)) end end
local function shake(k)
  local cam = go.Find("Camera")
  if cam and k > 0 then cam.transform.position = cam.transform.position + Vector3((math.random() - 0.5) * k, (math.random() - 0.5) * k, (math.random() - 0.5) * k) end
end
local function fmtCountdown(s)
  local m = math.floor(s / 60)
  local r = math.floor(s % 60)
  return string.format("%s %d:%02d", L("strike.shock"), m, r)
end

local function begin(scene)
  phase = 1; t = 0; rumbled = false; injured = ""
  state.set("strike.blinded", false); state.set("aaron.retina", false)
  Time.timeScale = 1
  tm.setClockScale(tm.realTimeScale())
  shockAt = num("strikeDistanceKm", 30) * 1000 / num("shockSpeed", 340)
  state.set("strike.seen", true)
  outcome = if scene == "Sewers" then "sewers" elseif sm.isSealed() then "shelter" else "city"
  if outcome == "sewers" then state.set("sewers.survivedStrike", true) end
  -- flash blindness: only with a line of sight to the northwest sky
  blind, blindMax = 0, 0
  local p0 = player()
  if outcome == "city" and p0 then
    local p = p0.transform.position
    local dir = fireballDir()
    local fwd = p0.transform.forward
    local facing = math.clamp((fwd.x * dir.x + fwd.z * dir.z) / math.max(0.01, math.sqrt(dir.x * dir.x + dir.z * dir.z)), 0, 1)
    local exposed = not shadowed(p)
    if not exposed and underRoof(p) then
      -- inside: only a window on the northwest side right next to Aaron lets the flash in
      local w, d = nearestWindow(p)
      if w and d < 4 then local v = w.transform.position - p; if v.x * dir.x + v.z * dir.z > 0 then exposed = true; facing = facing * 0.6 end end
    end
    if exposed then
      -- designer rule: FACING the flash = blinded (whited out, then blurred for minutes) with a chance of retinal burn,
      -- higher at night (dilated pupils); NOT facing = a short dazzle
      local hr = tm.getHourFloat()
      local night = hr < 6 or hr >= 20
      if facing > 0.5 then
        blind = num("flashBlindFacing", 240)
        state.set("strike.blinded", true)
        if math.random() < (if night then 0.5 else 0.25) * facing then state.set("aaron.retina", true) end
      else
        blind = num("flashBlindMin", 10) + 15 * facing * (if night then 1.5 else 1)
      end
      blindMax = blind
      state.set("strike.dazzled", math.floor(blind))
    else state.set("strike.dazzled", 0) end
  end
  if flash and outcome ~= "sewers" then flash:SetActive(true) end
  if hud then
    if outcome == "sewers" then hud.showSubtitle(L("strike.sewerFlash"), 5)
    else
      hud.showShock(fmtCountdown(shockAt))
      hud.showSubtitle(L(if state.get("strike.blinded") then "strike.blinded" elseif blind > 0 then "strike.dazzled" elseif outcome == "shelter" then "strike.shelterFlash" else "strike.shadow"), 6)
    end
  end
  pc = p0 and p0:GetComponent("PlayerController")
  if hud and blind > 0 then hud.showToast(L("reflex.flash")) end
  state.set("reflex.flash", true)   -- reflex line for the debrief
  do local rc = Save.Read("reflex_cards") or {}; rc.flash = true; Save.Write("reflex_cards", rc) end   -- reflex card unlocked for good
  Debug.Log("Strike: " .. outcome .. " blind " .. tostring(math.floor(blind)) .. " s, wave in " .. tostring(math.floor(shockAt)) .. " s")
end

-- the shockwave reaches Aaron: where is he?
local function wave()
  local p0 = player()
  if outcome ~= "city" or not p0 then return end
  local p = p0.transform.position
  local combat = go:GetComponent("Combat")
  local w, d = nearestWindow(p)
  local inside = underRoof(p)
  local crouched = pc and pc.isCrouched()
  if w and d < 3.5 then
    injured = "glass"
    local dmg = num("glassDmgMin", 20) + math.random() * (num("glassDmgMax", 35) - num("glassDmgMin", 20))
    if combat then combat.hurtAaron(dmg, true, "blast") end
    if hud then hud.showSubtitle(L("strike.glass"), 6) end
  elseif not inside then
    if crouched and shadowed(p) then
      injured = "cover"
      if combat then combat.hurtAaron(num("coverDmg", 5), false, "blast") end
      if hud then hud.showSubtitle(L("strike.cover"), 6) end
    else
      injured = "blast"
      local dmg = num("blastDmgMin", 20) + math.random() * (num("blastDmgMax", 35) - num("blastDmgMin", 20))
      if combat then combat.hurtAaron(dmg, true, "blast") end
      if pc then pc.setLocked(true); lockT = 2.5 end
      if hud then hud.showSubtitle(L("strike.thrown"), 6) end
    end
  else
    injured = "safe"
    if hud then hud.showSubtitle(L("strike.innerRoom"), 6) end
  end
  state.set("strike.injury", injured)
end

local blindSlow = false
function update()
  -- blinded by the flash: slow, no sprint, until the blur clears
  if pc and state then local b = blind > 0 and state.get("strike.blinded") == true; if b ~= blindSlow then blindSlow = b; pc.setSpeedMul(if b then 0.6 else 1); if pc.setNoSprint then pc.setNoSprint(b) end end end
  if not tm then return end
  local scene = SceneManager.GetActiveScene().name
  local dt = Time.unscaledDeltaTime
  if lockT > 0 then lockT -= dt; if lockT <= 0 and pc then pc.setLocked(false) end end
  if phase == 0 then
    if scene ~= "Scene" and scene ~= "Sewers" then return end
    local left = minutesLeft()
    -- waiting sealed inside: time runs 40x until the strike
    if sm.isSealed() and left > 2 then Time.timeScale = 40 elseif Time.timeScale > 1 and Time.timeScale ~= 0 then Time.timeScale = 1 end
    -- WEA: "ballistic missile threat inbound", 7-14 minutes before (rolled per run), while phones still work
    if scene == "Scene" and not state.get("wea.shown") then
      local lead = tonumber(state.get("wea.lead"))
      if not lead then lead = num("weaLeadMin", 7) + math.random() * (num("weaLeadMax", 14) - num("weaLeadMin", 7)); state.set("wea.lead", lead) end
      if left <= lead and left > 0 then
        state.set("wea.shown", true)
        if hud then hud.showWEA(L("wea.title"), L("wea.missile"), L("wea.now")) end
        -- the last minutes before impact pass slower (1 game minute = weaClockFactor real-time minutes / 60), so the warning can be acted on
        tm.setClockScale(tm.realTimeScale() * num("weaClockFactor", 10))
      end
    end
    if left <= 0 then begin(scene) end
    return
  end
  if phase == 1 then
    t += dt
    -- the flash: a white sky for everyone above ground; long and blinding for the exposed
    local a
    if outcome == "sewers" then a = 0
    elseif blind > 0 then
      local rem = math.max(0, blind - t)
      a = if t < 0.2 then t / 0.2 else 0.25 + 0.75 * (rem / math.max(1, blindMax))
      if rem <= 0 then a = 0 end
      if pc then pc.setSpeedMul(0.3 + 0.7 * (1 - rem / math.max(1, blindMax))) end
      if rem <= 0 then blind = 0; if pc then pc.setSpeedMul(1) end; if hud then hud.showSubtitle(L("strike.seeAgain"), 4) end end
    elseif outcome == "shelter" then a = if t < 0.3 then 0.35 * (1 - t / 0.3) else 0
    else a = if t < 0.25 then t / 0.25 * 0.8 else math.max(0, 0.8 - (t - 0.25) * 0.6) end
    setFlash(a)
    -- rumble a few seconds later: the ground shakes, car alarms, dogs
    if t > 5 and t < 9 then shake(0.06) end
    if t > 5 and not rumbled then rumbled = true; if hud then hud.showSubtitle(L("strike.rumble"), 4) end end
    if hud and outcome ~= "sewers" then hud.showShock(fmtCountdown(math.max(0, shockAt - t))) end
    if t >= shockAt then
      phase = 2; t = 0
      if hud then hud.hideShock() end
      if flash then flash:SetActive(false) end
      if pc then pc.setSpeedMul(1) end
      blind = 0
      wave()
      if outcome == "shelter" then
        tm.setClockScale(1)
        if loader then loader.load("Shelter") end
        phase = 3
      elseif outcome == "sewers" then
        tm.setClockScale(1)
        if hud then hud.showSubtitle(L("sw.strike"), 7) end
        phase = 3
      else
        -- fallout comes on the wind: 30 km / the night's wind speed, 30-90 game minutes, clock at normal speed
        tm.setClockScale(1)
        local fwS = go:GetComponent("FalloutWind")
        local wind = if fwS then fwS.nightWindKmh() else 40
        local delay = math.clamp(num("strikeDistanceKm", 30) / math.max(1, wind) * 60, num("falloutDelayMin", 30), num("falloutDelayMax", 90))
        falloutAt = tm.getElapsedMinutes() + delay
        dustShown = false
        state.set("strike.falloutDelay", math.floor(delay))
        if hud then
          hud.showObjective(L("strike.falloutObj"))
          hud.showSubtitle(L(if delay < 45 then "strike.radioSoon" elseif delay < 70 then "strike.radioHour" else "strike.radioLater"), 8)
        end
      end
    end
    return
  end
  if phase == 2 then
    t += dt
    if t < 2.5 then shake((2.5 - t) * 0.25) end
    -- reached a shelter or went underground: out of the fallout's way
    if scene ~= "Scene" or sm.isSealed() then
      tm.setClockScale(1); phase = 3
      if hud then hud.hideObjective() end
      if scene == "Scene" and sm.isSealed() and loader then loader.load("Shelter") end
      return
    end
    local nowM = tm.getElapsedMinutes()
    -- the first grey dust: the fallout is here
    if not dustShown and nowM >= falloutAt then dustShown = true; if hud then hud.showSubtitle(L("strike.dust"), 8) end end
    if nowM >= falloutAt + num("falloutGraceMin", 10) then
      phase = 3; tm.setClockScale(1)
      local pcn = go.transform:Find("Session UI/HUD/PanelController")
      local ending = pcn and pcn.gameObject:GetComponent("EndingUI")
      if ending then ending.show("dead_outside") end
    end
  end
end
function reset() phase = 0; t = 0; outcome = ""; blind = 0; injured = ""; if tm then tm.setClockScale(1) end end
