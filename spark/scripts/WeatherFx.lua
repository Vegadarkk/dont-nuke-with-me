-- WeatherFx: shows the WeatherManager's weather in this map. Rain falls around Aaron (tilted
-- by the wind), fog thickens, roads and sidewalks turn glossy when wet, puddles appear.
-- Reusable: drop it in any map and point it at that map's rain, puddles and ground groups.
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Weather & daylight
-- Inputs (inspector properties): rainFx (GameObject), puddles (GameObject), wetRootA (GameObject),
--   wetRootB (GameObject), maxRainRate (float), dryGloss (float), wetGloss (float)
-- API (functions other scripts call): getDim
-- Events / hooks: none
-- Talks to: WeatherManager
-- Config keys read: none
-- Session keys (SessionState): none
-- ──────────────────────────────────────────────────
properties = {
  rainFx = { type = GameObject },
  puddles = { type = GameObject },
  wetRootA = { type = GameObject },
  wetRootB = { type = GameObject },
  maxRainRate = { type = float, default = 1300.0 },
  dryGloss = { type = float, default = 0.12 },
  wetGloss = { type = float, default = 0.72 },
}

local wm, ps, player
local baseFog = 0.01
local wetR = {}
local lastWet = -1
local timer = 0
local puddleOn = nil

local function collect(root)
  if not root then return end
  local t = root.transform
  for i = 0, t.childCount - 1 do
    local c = t:GetChild(i)
    local mr = c.gameObject:GetComponent("MeshRenderer")
    if mr then table.insert(wetR, mr) end
  end
end

function start()
  local s = go.Find("GameSession_Live")
  wm = s and s:GetComponent("WeatherManager")
  ps = self.rainFx and self.rainFx:GetComponent("ParticleSystem")
  baseFog = Environment.fogDensity
  collect(self.wetRootA)
  collect(self.wetRootB)
  if self.puddles then self.puddles:SetActive(false) end
end

local thrT = 0   -- runs 10 times a second (performance)
function update()
  thrT -= Time.unscaledDeltaTime
  if thrT > 0 then return end
  thrT = 0.1
  if not wm then return end
  if not go.IsAlive(player) then player = go.Find("Player") end
  local rain = wm.getRain()
  if ps and self.rainFx then
    local em = ps.emission
    em.rateOverTimeMultiplier = rain * self.maxRainRate
    if player then
      local w = wm.getWindVector() * (wm.getWindSpeed() * 0.6)
      self.rainFx.transform.position = player.transform.position + Vector3(-w.x, 18, -w.z)
      self.rainFx.transform.rotation = Quaternion.LookRotation(Vector3(w.x * 0.08, -1, w.z * 0.08))
    end
  end
  timer = timer - (0.1 * Time.timeScale)
  if timer > 0 then return end
  timer = 0.25
  Environment.fogDensity = baseFog * wm.getFog()
  local wet = wm.getWetness()
  if math.abs(wet - lastWet) > 0.03 then
    lastWet = wet
    local g = self.dryGloss + (self.wetGloss - self.dryGloss) * wet
    for _, mr in ipairs(wetR) do mr:SetOverrideFloat("_Smoothness", g) end
  end
  local on = wet > 0.35
  if self.puddles and on ~= puddleOn then puddleOn = on; self.puddles:SetActive(on) end
  if self.puddles and on then
    local k = math.clamp((wet - 0.35) / 0.5, 0.4, 1)
    self.puddles.transform.localScale = Vector3(1, 1, 1) * 1
    for i = 0, self.puddles.transform.childCount - 1 do
      local c = self.puddles.transform:GetChild(i)
      c.localScale = Vector3(2.4 * k, 0.005, 1.6 * k)
    end
  end
end

function getDim() return if wm then wm.getDim() else 1 end
