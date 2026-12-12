-- TestMode: one global switch (GameConfig num "testMode", F9 toggles it live) that strips every
-- resource gameplay does not need, so playtests run lighter: post-processing and shadows off,
-- decorative roots, ambient life/audio, traffic and the crowd off, and every character shown as a
-- light stand-in (a coloured capsule with a name label) instead of its rigged model. Nothing is
-- deleted: switching it off restores everything.
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Config & test mode
-- Inputs (inspector properties): none
-- API (functions other scripts call): isOn, setOn
-- Events / hooks: none
-- Talks to: AmbientLife, CrowdManager, GameConfig
-- Config keys read: testMode
-- Session keys (SessionState): none
-- ──────────────────────────────────────────────────
local DECOR = { "Ambient Life", "Ambient Audio", "Traffic", "Traffic Manager", "Crowd", "Rain FX", "Puddles", "Port Backdrop", "Pine Trees", "Olympic Peninsula Sign", "Steam Vents" }
local FX = { "bloomEnabled", "vignetteEnabled", "ambientOcclusionEnabled", "screenSpaceReflectionsEnabled", "lensFlareEnabled", "chromaticAberrationEnabled", "filmGrainEnabled", "depthOfFieldEnabled", "motionBlurEnabled", "lensDistortionEnabled" }
local on = true
local scene = ""
local saved = { fx = {}, roots = {}, sun = nil, renderers = {}, hiddenRoots = {} }
-- decor that things collide with only stops drawing in test mode: its colliders stay
local SOLID_DECOR = { ["Port Backdrop"] = true, ["Pine Trees"] = true, ["Olympic Peninsula Sign"] = true }
local function hideRenderers(t)
  local mr = t.gameObject:GetComponent("MeshRenderer")
  if mr and mr.enabled then mr.enabled = false; table.insert(saved.renderers, mr) end
  for i = 0, t.childCount - 1 do hideRenderers(t:GetChild(i)) end
end
local hosts = {}          -- character hosts already swapped
local scanT = 0
local cfg
-- extreme mechanics test mode: objects tagged in the editor (LiteRemove = off, LiteHide = renderer off,
-- LiteLight = pooled: only the maxLights nearest to Aaron stay on). Everything is restored when test mode is off.
local MAX_LIGHTS = 8
local poolLights, poolT, rescanT, plr, camCache = {}, 0, 0, nil, nil
-- the tagged objects are walked a few per frame (a tag lookup scans the scene, so one big pass would stall)
local TAGS = { "LiteRemove", "LiteHide", "LiteLight" }
local scanTag, scanTi, scanIdx, scanN, newLights = nil, 0, 0, 0, {}
local function liteStart() scanTag = ""; scanTi = 0; scanIdx = 0; scanN = 0; newLights = {} end
local function liteStep()
  if not scanTag or not saved.lite then return end
  local budget = 25
  while budget > 0 do
    if scanIdx >= scanN then
      scanTi += 1
      if scanTi > #TAGS then scanTag = nil; poolLights = newLights; return end
      scanTag = TAGS[scanTi]; scanIdx = 0; scanN = go.GetGameObjectWithTagCount(scanTag)
    else
      local o = go.GetGameObjectWithTagAt(scanTag, scanIdx)
      scanIdx += 1; budget -= 1
      if o then
        if scanTag == "LiteRemove" then
          if o.activeSelf then o:SetActive(false); table.insert(saved.lite.removed, o) end
        elseif scanTag == "LiteHide" then
          local mr = o:GetComponent("MeshRenderer"); if mr and mr.enabled then mr.enabled = false; table.insert(saved.lite.hidden, mr) end
        else
          local l = o:GetComponent("Light"); if l then table.insert(newLights, { o = o, light = l }) end
        end
      end
    end
  end
end
local function litePool()
  if not go.IsAlive(plr) then plr = go.Find("Player"); if not plr then return end end
  local p = plr.transform.position
  local act = {}
  for _, e in ipairs(poolLights) do
    if go.IsAlive(e.o) and e.o.activeInHierarchy then e.d = (e.o.transform.position - p).magnitude; table.insert(act, e) end
  end
  table.sort(act, function(a, b) return a.d < b.d end)
  for i, e in ipairs(act) do local want = i <= MAX_LIGHTS; if e.light.enabled ~= want then e.light.enabled = want end end
end

local function collect(t, list)
  local sk = t.gameObject:GetComponent("SkinnedMeshRenderer")
  if sk then table.insert(list, sk) end
  for i = 0, t.childCount - 1 do
    local c = t:GetChild(i)
    if c.name ~= "StandIn" then collect(c, list) end
  end
end

local function swap(h, test)
  local rec = hosts[h]
  if not rec then
    rec = { skins = {}, anim = h.gameObject:GetComponent("CharacterAnimator"), stand = h:Find("StandIn") }
    collect(h, rec.skins)
    hosts[h] = rec
  end
  for _, s in ipairs(rec.skins) do s.enabled = not test end
  if rec.anim then rec.anim.enabled = not test end
  if rec.stand then rec.stand.gameObject:SetActive(test) end
end

local function scanHosts(test)
  local n = go.GetGameObjectWithTagCount("Character")
  for i = 0, n - 1 do
    local o = go.GetGameObjectWithTagAt("Character", i)
    if o and (not hosts[o.transform] or hosts[o.transform].test ~= test) then
      swap(o.transform, test)
      hosts[o.transform].test = test
    end
  end
end

local function apply(test)
  -- post-processing
  for _, k in ipairs(FX) do
    if test then if saved.fx[k] == nil then saved.fx[k] = Effects[k] end; Effects[k] = false
    elseif saved.fx[k] ~= nil then Effects[k] = saved.fx[k] end
  end
  -- sun shadows
  local sun = go.Find("Sun & Moon Light") or go.Find("Sun")
  local l = sun and sun:GetComponent("Light")
  if l then
    if test then if saved.sun == nil then saved.sun = l.shadows end; l.shadows = LightShadows.None
    elseif saved.sun ~= nil then l.shadows = saved.sun end
  end
  -- decorative and ambient roots
  for _, n in ipairs(DECOR) do
    local o = go.Find(n)
    if test and o and o.activeSelf then
      if SOLID_DECOR[n] then if not saved.hiddenRoots[n] then saved.hiddenRoots[n] = true; hideRenderers(o.transform) end
      else o:SetActive(false); table.insert(saved.roots, o) end
    end
  end
  if not test then
    for _, o in ipairs(saved.roots) do if go.IsAlive(o) then o:SetActive(true) end end
    saved.roots = {}
    for _, mr in ipairs(saved.renderers) do mr.enabled = true end
    saved.renderers = {}; saved.hiddenRoots = {}
  end
  local gm = go.Find("Game Managers")
  local crowd = gm and gm:GetComponent("CrowdManager")
  if crowd then crowd.enabled = not test end
  local amb = gm and gm:GetComponent("AmbientLife")
  if amb then amb.enabled = not test end
  if test then
    if not saved.lite then saved.lite = { removed = {}, hidden = {} } end
    rescanT = 2; poolT = 0   -- first pass shortly after the scene has loaded
  elseif saved.lite then
    for _, o in ipairs(saved.lite.removed) do if go.IsAlive(o) then o:SetActive(true) end end
    for _, mr in ipairs(saved.lite.hidden) do mr.enabled = true end
    for _, e in ipairs(poolLights) do if go.IsAlive(e.o) then e.light.enabled = true end end
    saved.lite = nil; poolLights = {}
  end
  -- decor folders: one SetActive each (cover, loot and interactables were kept outside them)
  if test then
    saved.deco = {}
    for _, n in ipairs({ "Deco_Trees", "Deco_Lamps", "Deco_Vehicles", "Deco_Shelters", "Deco_Props" }) do
      local f = go.Find(n)
      if f then table.insert(saved.deco, f); f:SetActive(false) end
    end
  elseif saved.deco then
    for _, f in ipairs(saved.deco) do if go.IsAlive(f) then f:SetActive(true) end end
    saved.deco = nil
  end
  scanHosts(test)
end

function isOn() return on end
function setOn(b) on = b; apply(on) end

function start()
  cfg = go:GetComponent("GameConfig")
  on = cfg == nil or (cfg.num("testMode") or 1) == 1
end

function update()
  local s = SceneManager.GetActiveScene().name
  if s ~= scene then
    scene = s
    saved = { fx = {}, roots = {}, sun = nil, renderers = {}, hiddenRoots = {} }
    hosts = {}
    if on then apply(true) end
  end
  if Input.GetKeyDown("F9") then setOn(not on) end
  -- characters that appear later (Mikko and the agents, spawned people) get their stand-in too
  scanT = scanT - Time.unscaledDeltaTime
  if on and scanT <= 0 then scanT = 2; scanHosts(true) end
  -- name labels face the camera
  if on then
    if scanTag then liteStep() end
    poolT -= Time.unscaledDeltaTime
    if poolT <= 0 then
      poolT = 0.5
      rescanT -= 0.5
      if rescanT <= 0 and not scanTag then rescanT = 15; liteStart() end   -- also catches interiors that wake up later
      litePool()
    end
    if not go.IsAlive(camCache) then camCache = go.Find("Camera") end
    local cam = camCache
    if cam then
      for h, rec in pairs(hosts) do
        if rec.stand and go.IsAlive(rec.stand.gameObject) then
          local lb = rec.stand:Find("Label")
          if lb then lb.rotation = cam.transform.rotation end
        end
      end
    end
  end
end
