-- StatusRing: the round minimap's border tells Aaron's situation at a glance.
--  GREY   safe or neutral: indoors (a roof overhead), the shelter, the sewers' junction chamber
--  GREEN  outside, all clear
--  ORANGE spotted or danger near: an enemy targets him, a guard's detection meter rising, looter
--         turf, high police suspicion or wanted, a dangerous west wind outdoors, a fallout hot spot
--  RED    combat or emergency: shots, being hurt, an enemy on him, a police chase closing in, the
--         strike countdown / fallout window, an asthma attack, rising flood water
-- Red overrides orange, orange overrides grey. Colours blend smoothly; red pulses.
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: HUD, phone & status
-- Inputs (inspector properties): none
-- API (functions other scripts call): getLevel
-- Events / hooks: none
-- Talks to: Combat, CrowdPersuasion, FalloutWind, HotZones, Looter, PersuasionManager, PoliceForce,
--   SessionState, SewerSim, ShelterScreen, StealthGuard, StrikeDirector
-- Config keys read: none
-- Session keys (SessionState): health
-- ──────────────────────────────────────────────────
local ring, cur = nil, Color(0.6, 0.6, 0.62, 1)
local state, pers, police, combat, strike, fw, hz
local lastHp, hurtT = 100, 99
local level = "grey"
local GREY, GREEN, ORANGE, RED = Color(0.62, 0.63, 0.66, 1), Color(0.3, 0.85, 0.42, 1), Color(1, 0.62, 0.12, 1), Color(1, 0.16, 0.12, 1)
function start()
  state = go:GetComponent("SessionState"); pers = go:GetComponent("PersuasionManager"); police = go:GetComponent("PoliceForce")
  combat = go:GetComponent("Combat"); strike = go:GetComponent("StrikeDirector"); fw = go:GetComponent("FalloutWind"); hz = go:GetComponent("HotZones")
  local h = go.transform:Find("Session UI/HUD/Minimap/Frame")
  ring = h and h.gameObject:GetComponent("Shape")
end
function getLevel() return level end
local function evaluate()
  local scene = SceneManager.GetActiveScene().name
  local p0 = go.Find("Player")
  local p = p0 and p0.transform.position
  local red, orange, safe = false, false, false
  -- emergencies
  local hp = tonumber(state.get("health") or 100) or 100
  if hp < lastHp - 0.5 then hurtT = 0 end
  lastHp = hp
  if hurtT < 3 then red = true end
  if combat and combat.lastShotAgo ~= nil and combat.lastShotAgo() < 4 then red = true end
  if strike and (strike.getPhase() == 1 or strike.getPhase() == 2) then red = true end
  if scene == "Shelter" then
    safe = true
    local ctl = go.Find("Shelter Controller")
    local scr = ctl and ctl:GetComponent("ShelterScreen")
    if scr and scr.asthmaActive() then red = true end
  elseif scene == "Sewers" then
    local d = go.Find("Sewer Director")
    local sw = d and d:GetComponent("SewerSim")
    if sw then safe = sw.isSafeSpot(); if sw.isFlooding() then red = true end end
  elseif p then
    local roof = Physics.Raycast(p + Vector3(0, 1.9, 0), Vector3(0, 1, 0), 25)
    safe = roof ~= nil and roof.collider ~= nil
  end
  -- enemies: someone on him (red) or watching him (orange)
  local n = go.GetGameObjectWithTagCount("Enemy")
  for k = 0, n - 1 do
    local o = go.GetGameObjectWithTagAt("Enemy", k)
    local lo = o and o:GetComponent("Looter")
    if lo and p0 and not lo.isDead() and lo.getTargetName() == p0.name then
      local d = (o.transform.position - p).magnitude
      if d < 12 then red = true elseif d < 45 then orange = true end
    end
  end
  local g = go.GetGameObjectWithTagCount("Guard")
  for k = 0, g - 1 do
    local o = go.GetGameObjectWithTagAt("Guard", k)
    local sg = o and o:GetComponent("StealthGuard")
    if sg then local m = sg.getMeter(); if m > 0.05 then orange = true end; if sg.getState() == "alert" or sg.getState() == "chase" then red = true end end
  end
  if scene == "Scene" then
    local gm = go.Find("Game Managers")
    local cp = gm and gm:GetComponent("CrowdPersuasion")
    if cp and p then
      for i = 1, cp.policeCount() do
        if cp.isChasing(i) then local o = cp.policeObject(i); if o and (o.transform.position - p).magnitude < 8 then red = true else orange = true end end
      end
    end
    if pers and pers.getSuspicion() >= 50 then orange = true end
  end
  if police and police.getWanted() >= 1 then orange = true end
  if p and hz and hz.count() > 0 then local z = hz.zoneAt(p.x, p.z); if z == "looters" or z == "dose" then orange = true end; if z == "fire" then red = true end end
  if fw and strike and strike.getPhase() == 3 and not safe and fw.isWestNow() then orange = true end
  level = if red then "red" elseif orange then "orange" elseif safe then "grey" else "green"
end
local evalT = 0
local writeT, lastWritten = 0, nil
function update()
  if not ring then return end
  local dt = Time.unscaledDeltaTime
  hurtT += dt
  evalT -= dt
  if evalT <= 0 then evalT = 0.2; evaluate() end
  local target = if level == "red" then RED elseif level == "orange" then ORANGE elseif level == "grey" then GREY else GREEN
  -- write the UI only while the colour is still blending or the red pulse runs (20 times a second)
  local settled = math.abs(target.r - cur.r) + math.abs(target.g - cur.g) + math.abs(target.b - cur.b) < 0.01
  if settled and level ~= "red" and lastWritten == level then return end
  writeT -= dt
  if writeT > 0 then return end
  writeT = 0.05
  local k = math.min(1, 0.05 * 4)
  cur = Color(cur.r + (target.r - cur.r) * k, cur.g + (target.g - cur.g) * k, cur.b + (target.b - cur.b) * k, 1)
  local pulse = if level == "red" then 0.5 + 0.5 * math.sin(Time.unscaledTime * 6) else 0
  ring.borderColor = Color(cur.r, cur.g, cur.b, 0.75 + 0.25 * pulse)
  ring.borderWidth = 6 + 3 * pulse
  if settled then lastWritten = level else lastWritten = nil end
end
