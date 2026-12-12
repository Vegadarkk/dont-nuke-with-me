-- GutterRain: while it rains, water visibly runs along the gutters into the curb storm-drain inlets near Aaron.
-- The nearest drains (at most maxActive, within range) each get a flat water strip along the curb with ripples
-- sliding toward the grate and a small splash at the grate; everything is off when dry. One drain is blocked: its
-- splash stays off and a puddle grows there while it rains, then dries slowly. All pieces are pooled children
-- authored in the scene ("Drain Flow 1..3", "Blocked Drain Puddle"); nothing is created at runtime.
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Weather & daylight
-- Inputs (inspector properties): drains (GameObject: parent of the Drain_NN markers; marker forward = into the
--   road, right = along the curb), pool (GameObject: parent of the "Drain Flow n" sets), puddle (GameObject)
-- API (functions other scripts call): isRaining, activeCount, activeDrain, splashRate, drainCount, drainPos,
--   puddleSize, blockedIndex
-- Events / hooks: none
-- Talks to: WeatherManager, GameConfig
-- Config keys read: GameConfig tune("street").rain
-- Session keys (SessionState): none
-- ──────────────────────────────────────────────────
properties = {
  drains = { type = GameObject },
  pool = { type = GameObject },
  puddle = { type = GameObject },
}

local DEF = { on = 0.25, off = 0.15, range = 25, maxActive = 3, stripLength = 4, rippleSpeed = 1.1, splashRate = 30,
  blockedDrain = 1, puddleGrowSec = 120, puddleDrySec = 300, puddleMin = 0.3, puddleMax = 2.2 }
local R
local wm, player
local D = {}        -- drain markers: { pos, rot, fwd, right }
local sets = {}     -- pooled flow sets: { root, strip, ripples, ps, drain }
local raining = false
local puddleK, puddleOn = 0, nil
local thr, flowT = 0, 0
local anyOn, nActive = false, 0

local function cfg()
  if R == nil then
    local s = go.Find("GameSession_Live")
    local c = s and s:GetComponent("GameConfig")
    local st = c and c.tune("street")
    R = (st and st.rain) or DEF
  end
  return R
end

local function tint(t, col, gloss)
  local mr = t and t.gameObject:GetComponent("MeshRenderer")
  if mr then mr:SetTint(col); if gloss then mr:SetOverrideFloat("_Smoothness", gloss) end end
end

local function configSplash(ps)
  local m = ps.main
  m.loop = true
  m.startLifetime = 0.35
  m.startSpeed = 1.4
  m.startSize = 0.05
  m.gravityModifier = 1.6
  m.maxParticles = 40
  m.startColor = Color(0.75, 0.85, 0.95, 0.85)
  local sh = ps.shape
  sh.angle = 28
  sh.radius = 0.12
  ps.emission.rateOverTimeMultiplier = 0
end

function start()
  local s = go.Find("GameSession_Live")
  wm = s and s:GetComponent("WeatherManager")
  if self.drains then
    local t = self.drains.transform
    for i = 0, t.childCount - 1 do
      local c = t:GetChild(i)
      table.insert(D, { pos = c.position, rot = c.rotation, fwd = c.forward, right = c.right })
    end
  end
  if self.pool then
    local t = self.pool.transform
    for i = 0, t.childCount - 1 do
      local r = t:GetChild(i)
      if string.sub(r.name, 1, 10) == "Drain Flow" then
        local set = { root = r.gameObject, drain = 0, ripples = {}, strip = r:Find("Strip") }
        tint(set.strip, Color(0.24, 0.32, 0.38, 1), 0.9)
        for k = 1, 4 do
          local rp = r:Find("Ripple " .. k)
          if rp then tint(rp, Color(0.62, 0.72, 0.8, 1), 0.95); table.insert(set.ripples, rp) end
        end
        local sp = r:Find("Splash")
        set.ps = sp and sp.gameObject:GetComponent("ParticleSystem")
        if set.ps then pcall(configSplash, set.ps) end
        r.gameObject:SetActive(false)
        table.insert(sets, set)
      end
    end
  end
  if self.puddle then tint(self.puddle.transform, Color(0.1, 0.13, 0.17, 1), 0.97); self.puddle:SetActive(false) end
end

local function placeSet(set, di)
  local d = D[di]
  local L = cfg().stripLength
  set.drain = di
  if set.strip then
    set.strip.position = d.pos
    set.strip.rotation = d.rot
    set.strip.localScale = Vector3(L * 2, 0.012, 0.26)
  end
  for _, rp in ipairs(set.ripples) do rp.rotation = d.rot; rp.localScale = Vector3(0.5, 0.016, 0.16) end
  if set.ps then set.ps.transform.position = d.pos + Vector3(0, 0.03, 0) end
end

-- 4 times a second: rain state, the blocked drain's puddle, which drains run
local function tick()
  if not wm then return end
  if not go.IsAlive(player) then player = go.Find("Player") end
  local c = cfg()
  local rain = wm.getRain()
  if raining then raining = rain > c.off else raining = rain > c.on end
  local bd = D[c.blockedDrain]
  if raining then puddleK = math.min(1, puddleK + 0.25 * rain / c.puddleGrowSec)
  else puddleK = math.max(0, puddleK - 0.25 / c.puddleDrySec) end
  if self.puddle and bd then
    local on = puddleK > 0.01
    if on ~= puddleOn then puddleOn = on; self.puddle:SetActive(on) end
    if on then
      local s = c.puddleMin + (c.puddleMax - c.puddleMin) * puddleK
      local t = self.puddle.transform
      t.position = bd.pos + bd.fwd * (s * 0.3) + Vector3(0, -0.002, 0)
      t.rotation = bd.rot
      t.localScale = Vector3(s * 1.3, 0.004, s)
    end
  end
  local want = {}
  if raining and player then
    local pp = player.transform.position
    local cand = {}
    for i, d in ipairs(D) do
      local dx, dz = d.pos.x - pp.x, d.pos.z - pp.z
      local dd = dx * dx + dz * dz
      if dd < c.range * c.range then table.insert(cand, { i = i, d = dd }) end
    end
    table.sort(cand, function(a, b) return a.d < b.d end)
    for k = 1, math.min(c.maxActive, #cand, #sets) do want[cand[k].i] = 1 end
  end
  local n = 0
  for _, set in ipairs(sets) do
    if set.drain > 0 and want[set.drain] then want[set.drain] = 2; n += 1
    elseif set.drain > 0 then set.drain = 0; set.root:SetActive(false) end
  end
  for di, v in pairs(want) do
    if v == 1 then
      for _, set in ipairs(sets) do
        if set.drain == 0 then placeSet(set, di); set.root:SetActive(true); n += 1; break end
      end
    end
  end
  nActive = n
  anyOn = n > 0
  for _, set in ipairs(sets) do
    if set.drain > 0 and set.ps then
      set.ps.emission.rateOverTimeMultiplier = if set.drain == c.blockedDrain then 0 else c.splashRate * math.clamp(rain, 0.3, 1)
    end
  end
end

function update()
  local dt = Time.deltaTime
  if anyOn then
    flowT += dt
    local c = cfg()
    local L, sp = c.stripLength, c.rippleSpeed
    for _, set in ipairs(sets) do
      if set.drain > 0 then
        local d = D[set.drain]
        for k, rp in ipairs(set.ripples) do
          local side = if k <= 2 then 1 else -1
          local u = (flowT * sp / L + (k % 2) * 0.5) % 1
          rp.position = d.pos + d.right * (side * L * (1 - u)) + Vector3(0, 0.004, 0)
        end
      end
    end
  end
  thr -= dt
  if thr > 0 then return end
  thr = 0.25
  Safe.run("gutterTick", tick)
end

function isRaining() return raining end
function activeCount() return nActive end
function activeDrain(k) local s = sets[k]; return if s then s.drain else 0 end
function splashRate(k)
  local s = sets[k]
  if not s or not s.ps or s.drain == 0 or not s.root.activeInHierarchy then return 0 end
  return s.ps.emission.rateOverTimeMultiplier
end
function drainCount() return #D end
function drainPos(i) local d = D[i]; return if d then d.pos else Vector3(0, 0, 0) end
function puddleSize() return puddleK end
function blockedIndex() return cfg().blockedDrain end
-- testing aid: one string with the whole state ("rain|active|drain:rate,...|puddle")
function debugState()
  local parts = {}
  for _, s in ipairs(sets) do table.insert(parts, s.drain .. ":" .. math.floor(splashRate(_) + 0.5)) end
  local r = if wm then wm.getRain() else -1
  return string.format("%.2f|%d|%s|%.3f", r, nActive, table.concat(parts, ","), puddleK)
end
