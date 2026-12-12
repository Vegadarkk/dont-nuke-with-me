-- CutawayController (on the camera): finds buildings between the camera and Aaron
-- and asks them to cut away, so he never disappears behind a wall or a roof.
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Player control & cameras
-- Inputs (inspector properties): interval (float)
-- API (functions other scripts call): none
-- Events / hooks: none
-- Talks to: CutawayBuilding
-- Config keys read: none
-- Session keys (SessionState): none
-- ──────────────────────────────────────────────────
properties = {
  interval = { type = float, default = 0.1 },
}

local player
local timer = 0
local buildings = {}
-- indoor streaming: while Aaron is inside a building, the outdoor city is switched off
-- (game logic on the Game Session keeps running) and comes back when he leaves
local OUTDOOR_ROOTS = { "Props", "Harbor", "Olympic Peninsula Sign", "Puddles", "Crowd", "Traffic", "Ambient Life", "Ground", "Town Limits", "Rain FX",
  -- Map 1 (station) outdoors
  "Station Yard", "Perimeter Fence", "Port Backdrop", "Pine Trees", "Station Site", "Site Limits" }
local storyHidden = {}
local camSaved = nil
local fadeT, fadeDir = 0, 0
local outdoor = {}
local streamedIn = nil

local function setOutdoor(on, keep)
  for _, o in ipairs(outdoor) do
    if go.IsAlive(o) and o ~= keep then o:SetActive(on) end
  end
  -- story objects (NPCs, interaction points) outside the building go dark too; those inside stay
  local story = go.Find("Story")
  if story then
    if on then
      for _, o in ipairs(storyHidden) do if go.IsAlive(o) then o:SetActive(true) end end
      storyHidden = {}
    else
      local cb = keep and keep:GetComponent("CutawayBuilding")
      local t = story.transform
      for i = 0, t.childCount - 1 do
        local o = t:GetChild(i).gameObject
        if o.activeSelf and not (cb and cb.contains(o.transform.position)) then o:SetActive(false); table.insert(storyHidden, o) end
      end
    end
  end
  -- armed NPCs (looters, bikers, guards) outside the building go dark too
  if not on then
    local cb2 = keep and keep:GetComponent("CutawayBuilding")
    local n = go.GetGameObjectWithTagCount("Enemy")
    local list = {}
    for i = 0, n - 1 do local o = go.GetGameObjectWithTagAt("Enemy", i); if o and o.activeSelf and not (cb2 and cb2.contains(o.transform.position)) then table.insert(list, o) end end
    for _, o in ipairs(list) do o:SetActive(false); table.insert(storyHidden, o) end
  end
  -- street walkers and police: hidden, simulated cheaply off-screen
  local gm = go.Find("Game Managers")
  local cp = gm and gm:GetComponent("CrowdPersuasion")
  if cp then cp.setHidden(not on) end
  -- nothing beyond the walls: black instead of sky
  local cam = go:GetComponent("Camera")
  if cam then
    if not on then
      if not camSaved then camSaved = { flags = cam.clearFlags, bg = cam.backgroundColor } end
      cam.clearFlags = CameraClearFlags.Color
      cam.backgroundColor = Color(0, 0, 0, 1)
    elseif camSaved then
      cam.clearFlags = camSaved.flags; cam.backgroundColor = camSaved.bg; camSaved = nil
    end
  end
end
local function loader() local s = go.Find("GameSession_Live"); return s and s:GetComponent("SceneLoader") end
function update()
  -- short fade over the switch (0.15 s down, 0.25 s up)
  if fadeDir == 0 then return end
  local ld = loader()
  fadeT += Time.unscaledDeltaTime
  if ld and not ld.isBusy() then ld.setFade(math.max(0, 1 - fadeT / 0.25) * 0.85) end
  if fadeT >= 0.25 then fadeDir = 0; if ld and not ld.isBusy() then ld.setFade(0) end end
end

function start()
  local n = go.GetGameObjectWithTagCount("Cutaway")
  for i = 0, n - 1 do
    local o = go.GetGameObjectWithTagAt("Cutaway", i)
    local cb = o and o:GetComponent("CutawayBuilding")
    if cb then
      local r = cb.getRadius() + 25
      table.insert(buildings, { cb = cb, obj = o, pos = cb.getCenter(), r2 = r * r, active = false, streams = cb.streamsOutdoor() })
    end
  end
  local town = go.Find("Town")
  if town then
    local t = town.transform
    for i = 0, t.childCount - 1 do table.insert(outdoor, t:GetChild(i).gameObject) end
  end
  for _, n in ipairs(OUTDOOR_ROOTS) do
    local o = go.Find(n)
    if o then table.insert(outdoor, o) end
  end
end

local interiorsSlept = false
local vaultObj = nil
function lateUpdate()
  timer = timer - Time.deltaTime
  if timer > 0 then return end
  timer = self.interval
  if not go.IsAlive(player) then player = go.Find("Player"); if not player then return end end
  local p = player.transform.position
  -- interiors (zones far from the city) sleep fully inactive until Aaron enters one (InteractionManager wakes it)
  -- Mikko's vault interior (z 700) also sleeps while Aaron is away; InteractionManager wakes it on entry
  if interiorsSlept then
    if vaultObj == nil then vaultObj = go.Find("Valve Vault 9 Interior") or false end
    if vaultObj and vaultObj.activeSelf and (vaultObj.transform.position - p).magnitude > 150 then vaultObj:SetActive(false) end
  end
  if not interiorsSlept and Time.time > 1.5 then
    interiorsSlept = true
    for _, b in ipairs(buildings) do
      if string.sub(b.obj.name, 1, 11) == "Interior - " and not (p.z > 800 and math.abs(b.pos.x - p.x) < 60 and math.abs(b.pos.z - p.z) < 60) then b.obj:SetActive(false) end
    end
  end
  local insideOf = nil
  for _, b in ipairs(buildings) do
    if b.obj.activeInHierarchy then
      local dx, dz = b.pos.x - p.x, b.pos.z - p.z
      if b.active or dx * dx + dz * dz < b.r2 then
        local st = b.cb.tick()
        b.active = st ~= nil and st ~= "normal"
        if b.streams and st ~= nil and string.sub(st, 1, 2) == "in" then insideOf = b end
      end
    end
  end
  if insideOf ~= streamedIn then
    local ld = loader(); if ld and not ld.isBusy() then ld.setFade(0.85) end
    if streamedIn then
      setOutdoor(true, nil)
      if string.sub(streamedIn.obj.name, 1, 11) == "Interior - " then streamedIn.obj:SetActive(false); streamedIn.active = false end
    end
    streamedIn = insideOf
    if insideOf then setOutdoor(false, insideOf.obj) end
    fadeT, fadeDir = 0, 1
  end
end
