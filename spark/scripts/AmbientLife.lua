-- AmbientLife: small signs of life around Aaron. Crows peck on the ground and fly off when he
-- comes close; gulls circle over the harbor; trees and flags move with the wind; neon signs
-- flicker at night. Only things near Aaron are animated.
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: City life: crowd, traffic, ambience
-- Inputs (inspector properties): flocks (GameObject), gulls (GameObject), trees (GameObject),
--   neonRoot (GameObject)
-- API (functions other scripts call): none
-- Events / hooks: none
-- Talks to: TimeManager, WeatherManager
-- Config keys read: none
-- Session keys (SessionState): none
-- ──────────────────────────────────────────────────
properties = {
  flocks = { type = GameObject },     -- children are flocks, each with bird children
  gulls = { type = GameObject },      -- children are gulls circling the harbor
  trees = { type = GameObject },      -- parent of the pine trees
  neonRoot = { type = GameObject },   -- Lincoln District (neon sign stripes are found under it)
}

local weather, tm, player
local flocks = {}
local gulls = {}
local trees, nearTrees = {}, {}
local flags = {}
local neons = {}
local t = 0
local slow = 0

local function flap(b, k)
  local wl, wr = b.transform:Find("WingL"), b.transform:Find("WingR")
  if wl then wl.localEulerAngles = Vector3(0, 0, 35 * k) end
  if wr then wr.localEulerAngles = Vector3(0, 0, -35 * k) end
end

function start()
  local s = go.Find("GameSession_Live")
  weather = s and s:GetComponent("WeatherManager")
  tm = s and s:GetComponent("TimeManager")
  if self.flocks then
    local ft = self.flocks.transform
    for i = 0, ft.childCount - 1 do
      local f = ft:GetChild(i)
      local birds = {}
      for j = 0, f.childCount - 1 do
        local b = f:GetChild(j)
        table.insert(birds, { t = b, home = b.position, vel = Vector3(0, 0, 0), phase = math.random() * 6 })
      end
      table.insert(flocks, { root = f, center = f.position, birds = birds, state = "ground", timer = 0 })
    end
  end
  if self.gulls then
    local gt = self.gulls.transform
    for i = 0, gt.childCount - 1 do table.insert(gulls, { t = gt:GetChild(i), a = i * 2.1, r = 14 + i * 5, h = 18 + i * 3 }) end
  end
  if self.trees then
    local tt = self.trees.transform
    for i = 0, tt.childCount - 1 do local c = tt:GetChild(i); table.insert(trees, { t = c, base = c.localEulerAngles, ph = math.random() * 6 }) end
  end
  local n = go.GetGameObjectWithTagCount("Flag")
  for i = 0, n - 1 do local f = go.GetGameObjectWithTagAt("Flag", i); if f then table.insert(flags, { t = f.transform, s = f.transform.localScale }) end end
  if self.neonRoot then
    local rt = self.neonRoot.transform
    for i = 0, rt.childCount - 1 do
      local st = rt:GetChild(i):Find("Sign Stripe")
      local mr = st and st.gameObject:GetComponent("MeshRenderer")
      if mr then table.insert(neons, { mr = mr, off = 0 }) end
    end
  end
end

function update()
  local dt = Time.deltaTime
  if dt <= 0 then return end
  t = t + dt
  if not go.IsAlive(player) then player = go.Find("Player") end
  local p = if player then player.transform.position else Vector3(0, 0, 0)
  local wind = if weather then weather.getWindSpeed() else 3
  -- crows
  for _, f in ipairs(flocks) do
    local d2 = (f.center.x - p.x) ^ 2 + (f.center.z - p.z) ^ 2
    if f.state == "ground" then
      if d2 < 1600 then
        for _, b in ipairs(f.birds) do
          b.phase = b.phase + dt
          local peck = math.max(0, math.sin(b.phase * 3)) * 18
          b.t.localEulerAngles = Vector3(peck, b.t.localEulerAngles.y + math.sin(b.phase) * 20 * dt, 0)
        end
      end
      if d2 < 36 then
        f.state = "fly"; f.timer = 4
        for _, b in ipairs(f.birds) do
          local a = math.random() * 6.28
          b.vel = Vector3(math.sin(a) * 4, 4 + math.random() * 2, math.cos(a) * 4)
          b.t:SetEulerAngles(-20, math.deg(a), 0)
        end
      end
    elseif f.state == "fly" then
      f.timer = f.timer - dt
      for _, b in ipairs(f.birds) do
        b.t.position = b.t.position + b.vel * dt
        flap(b.t, math.sin(t * 22 + b.phase))
      end
      if f.timer <= 0 then f.state = "gone"; f.timer = 40; f.root.gameObject:SetActive(false) end
    else
      f.timer = f.timer - dt
      if f.timer <= 0 and d2 > 625 then
        f.state = "ground"; f.root.gameObject:SetActive(true)
        for _, b in ipairs(f.birds) do b.t.position = b.home; flap(b.t, 0); b.t:SetEulerAngles(0, math.random() * 360, 0) end
      end
    end
  end
  -- gulls circling the harbor
  for _, g in ipairs(gulls) do
    g.a = g.a + dt * (0.25 + 0.02 * wind)
    g.t.position = Vector3(62 + math.sin(g.a) * g.r, g.h + math.sin(g.a * 3) * 1.5, -8 + math.cos(g.a) * g.r)
    g.t:SetEulerAngles(0, math.deg(g.a) + 90, math.sin(g.a * 2) * 15)
    flap(g.t, math.sin(t * 6 + g.a) * 0.6)
  end
  -- trees and flags in the wind (only those near Aaron)
  slow = slow - dt
  if slow <= 0 then
    slow = 1
    nearTrees = {}
    for _, tr in ipairs(trees) do
      local q = tr.t.position
      if (q.x - p.x) ^ 2 + (q.z - p.z) ^ 2 < 2500 then table.insert(nearTrees, tr) end
    end
  end
  local amp = math.clamp(wind * 0.35, 0.4, 5)
  for _, tr in ipairs(nearTrees) do
    tr.t.localEulerAngles = Vector3(tr.base.x + math.sin(t * 1.3 + tr.ph) * amp, tr.base.y, tr.base.z + math.sin(t * 0.9 + tr.ph) * amp * 0.6)
  end
  for _, f in ipairs(flags) do
    f.t.localScale = Vector3(f.s.x * (0.85 + 0.15 * math.sin(t * (2 + wind * 0.3))), f.s.y, f.s.z)
  end
  -- neon flicker at night
  local night = tm ~= nil and (tm.getHourFloat() < 6.5 or tm.getHourFloat() > 19)
  for _, n in ipairs(neons) do
    if n.off > 0 then
      n.off = n.off - dt
      if n.off <= 0 then n.mr:ClearOverrides() end
    elseif night and math.random() < dt * 0.25 then
      n.off = 0.05 + math.random() * 0.25
      n.mr:SetOverrideColor("_EmissionColor", Color(0.15, 0.03, 0.06, 1))
    end
  end
end
