-- StrikeCompanions: companion follow mode and the strike night for the people with Aaron.
-- G next to Diana, Ray or a convinced member (Hannah, Claire, Devon): "Follow me" / "Wait here".
-- Followers keep 2-3 m from Aaron, run to catch up, join him when he is far (doors, teleports), ride in his car
-- (SEATS passengers, Diana always fits) and stay active and in place whatever their routine says (lateUpdate wins).
-- Diana follows by default once she is with Aaron. Waiting members stay where they were told.
-- Strike: FLASH dazzles those in the open (60 %); COUNTDOWN: followers run to Aaron; SHOCKWAVE: riding in the car ->
-- glass or safe (partial cover), in the open -> thrown, under a roof away from Aaron -> glass, beside Aaron under
-- cover -> safe. Results in SessionState strike.comp.<id>; ShelterSim turns them into health and care needs.
-- System: Companions / strike night
-- API: isFollowing(id), setFollowing(id, on), getMode(id), getCount(), getResult(id); test hooks setGlassChance, setFollow
-- Talks to: StrikeDirector, PersuasionManager, SessionState, Barks, Hud, Localization, Vehicle (Aaron's Car)
local PEOPLE = { { id = "diana", obj = "NPC Diana", always = true }, { id = "hannah", obj = "NPC Hannah" }, { id = "claire", obj = "NPC Claire" }, { id = "devon", obj = "NPC Devon" }, { id = "ray", obj = "Ray", met = true } }
local SEATS, NEAR, RUN, SPRINT, DAZED_RUN = 3, 25, 3.4, 6, 1.4
local GLASS, CAR_GLASS, FOLLOW_RUN = 0.5, 0.5, true
local sd, pm, ss, bk, loc, hud, player, carV
local mates = {}          -- id -> { o, mode = "follow" | "wait", waitPos, p }
local comps, lastPhase, hintT, dianaInit = {}, 0, 0, false
local function refs()
  if not sd then local s = go.Find("GameSession_Live"); if s then sd = s:GetComponent("StrikeDirector"); pm = s:GetComponent("PersuasionManager"); ss = s:GetComponent("SessionState"); bk = s:GetComponent("Barks"); loc = s:GetComponent("Localization"); local h = s.transform:Find("Session UI/HUD"); hud = h and h.gameObject:GetComponent("Hud") end end
  if not go.IsAlive(player) then player = go.Find("Player") end
end
local function L(en, fr) return if loc and loc.getLanguage() == "en" then en else fr end
local function car() if carV == nil then local c = go.Find("Aaron's Car"); carV = c and c:GetComponent("Vehicle") or false end; return carV or nil end
local function underRoof(p) return Physics.Raycast(p + Vector3(0, 2.2, 0), Vector3(0, 1, 0), 40) ~= nil end
local function say(o, en, fr) if bk and o then bk.sayText(o, L(en, fr), 3, true) end end
local function nearestNamed(name)
  local best, bd = nil, math.huge
  local n = go.GetGameObjectWithTagCount("Character")
  for i = 0, n - 1 do
    local o = go.GetGameObjectWithTagAt("Character", i)
    if o and o.name == name and o.activeInHierarchy then local d = (o.transform.position - player.transform.position).magnitude; if d < bd then best, bd = o, d end end
  end
  local f = go.Find(name)
  if f and f.activeInHierarchy and (not best or (f.transform.position - player.transform.position).magnitude < bd) then best = f end
  return best
end
local function eligible(p) return p.always or p.met or (pm ~= nil and pm.joinsShelter(p.id)) end
function setGlassChance(p, carP) GLASS = p; CAR_GLASS = carP or p end
function setFollow(b) FOLLOW_RUN = b end
function isFollowing(id) return mates[id] ~= nil and mates[id].mode == "follow" end
function getMode(id) return if mates[id] then mates[id].mode else "" end
function setFollowing(id, on)
  refs()
  for _, p in ipairs(PEOPLE) do
    if p.id == id then
      local m = mates[id]
      local o = (m and go.IsAlive(m.o) and m.o) or nearestNamed(p.obj)
      if not o then return false end
      local par = (m and m.par) or (o.transform.parent and o.transform.parent.gameObject)
      mates[id] = { o = o, mode = if on then "follow" else "wait", waitPos = o.transform.position, p = p, par = par }
      -- followers leave the "outdoors" group so they stay visible indoors with Aaron; waiting members go back to it
      if on then o.transform:SetParent(nil, true) elseif par then o.transform:SetParent(par.transform, true) end
      return true
    end
  end
  return false
end
function getCount() return #comps end
function debugFind(name)
  refs()
  local n = go.GetGameObjectWithTagCount("Character")
  local hits = {}
  for i = 0, n - 1 do local o = go.GetGameObjectWithTagAt("Character", i); if o and string.find(o.name, name, 1, true) then table.insert(hits, o.name .. (if o.activeInHierarchy then "+" else "-")) end end
  local f = go.Find(name); local f2 = go.Find("Story/" .. name)
  return string.format("tag=%d [%s] find=%s path=%s", n, table.concat(hits, ","), tostring(f ~= nil), tostring(f2 ~= nil))
end
function getResult(id) refs(); return ss and ss.get("strike.comp." .. id) or "" end
-- G: follow me / wait here, for the eligible person next to Aaron
local function talkKey(dt)
  hintT -= dt
  if hintT > 0 and not Input.GetKeyDown("g") then return end
  hintT = 0.5
  local best, bd, bp = nil, 2.5, nil
  for _, p in ipairs(PEOPLE) do
    local m = mates[p.id]
    local o = (m and go.IsAlive(m.o) and m.o) or nil
    if not o and eligible(p) then o = nearestNamed(p.obj) end
    if o and o.activeInHierarchy then local d = (o.transform.position - player.transform.position).magnitude; if d < bd then best, bd, bp = o, d, p end end
  end
  if not best then return end
  local following = isFollowing(bp.id)
  if hud then hud.showSubtitle(if following then L("G: wait here", "G : attends ici") else L("G: follow me", "G : suis-moi"), 0.7, false) end
  if Input.GetKeyDown("g") then
    setFollowing(bp.id, not following)
    if following then say(best, "Okay, I'll wait here.", "D'accord, j'attends ici.") else say(best, "Right behind you.", "Je te suis.") end
  end
end
local function walk(m, dt, speedMul)
  local o = m.o
  local p, t = o.transform.position, player.transform.position
  local off = Vector3(t.x - p.x, 0, t.z - p.z)
  local d = off.magnitude   -- no teleport: far behind = sprint
  -- Aaron went through a door: walk to it, then come out right behind him (going through a door is the allowed vanish)
  if m.door then
    local dd = Vector3(m.door.from.x - p.x, 0, m.door.from.z - p.z)
    if dd.magnitude < 1.2 then o.transform.position = m.door.to - player.transform.forward * 1.6; m.door = nil; return end
    t = m.door.from; off = Vector3(t.x - p.x, 0, t.z - p.z); d = off.magnitude + 3
  end
  if d < 2.6 then return end
  local n = off.normalized
  local s = math.min(d - 2.2, (if d > 8 then SPRINT else RUN) * speedMul * dt)
  o.transform.position = Vector3(p.x + n.x * s, t.y - 0.3, p.z + n.z * s)
  o.transform:SetEulerAngles(0, math.deg(math.atan2(n.x, n.z)), 0)
end
local function gather()
  comps = {}
  local v = car()
  local driving = v ~= nil and v.isDriving()
  for _, p in ipairs(PEOPLE) do
    local m = mates[p.id]
    local o = (m and go.IsAlive(m.o) and m.o) or (eligible(p) and nearestNamed(p.obj)) or nil
    if o and (m ~= nil or o.activeInHierarchy) and (o.transform.position - player.transform.position).magnitude < NEAR then
      local c = { id = p.id, o = o, dazed = false, inCar = driving and m ~= nil and m.riding == true, waiting = m ~= nil and m.mode == "wait" }
      if not c.inCar and not underRoof(o.transform.position) then
        -- facing the flash (northwest) = blinded for minutes with a retinal burn chance; otherwise dazzled
        local fw = o.transform.forward
        local facing = fw.x * -0.7071 + fw.z * 0.7071
        c.dazed = true
        if facing > 0.5 then
          c.blind = true
          if ss then ss.set("strike.comp." .. p.id, "blinded"); if math.random() < 0.5 * facing then ss.set("strike.retina." .. p.id, true) end end
          say(o, "My eyes! I can't see anything!", "Mes yeux ! Je ne vois plus rien !")
        else
          if ss then ss.set("strike.comp." .. p.id, "dazzled") end
          say(o, "Argh, the light!", "Aïe, cette lumière !")
        end
      end
      table.insert(comps, c)
    end
  end
end
local function wave()
  for _, c in ipairs(comps) do
    if go.IsAlive(c.o) then
      local p = c.o.transform.position
      local res
      if c.inCar then res = if math.random() < CAR_GLASS then "glass" else "safe"
      elseif not underRoof(p) then res = "thrown"; say(c.o, "Aaargh!", "Aaargh !")
      elseif (p - player.transform.position).magnitude < 3 and underRoof(player.transform.position) then res = "safe"
      elseif math.random() < GLASS then res = "glass"; say(c.o, "Glass! I'm cut!", "Du verre ! Je saigne !")
      else res = "safe" end
      if ss then ss.set("strike.comp." .. c.id, if res == "safe" and c.blind then "blinded" elseif res == "safe" and c.dazed then "dazzled" else res) end
      Debug.Log(string.format("[strike] %s -> %s%s", c.id, res, if c.inCar then " (in the car)" else ""))
    end
  end
end
function update()
  refs()
  if not sd or not player then return end
  local dt = Time.deltaTime
  if not dianaInit then
    local d = nearestNamed("NPC Diana")
    if d then dianaInit = true; if (d.transform.position - player.transform.position).magnitude < 30 then setFollowing("diana", true) end end
  end
  talkKey(dt)
  local ph = sd.getPhase()
  if ph == 1 and lastPhase == 0 then gather() end
  if ph >= 2 and lastPhase == 1 then wave() end
  lastPhase = ph
end
-- after everyone else's update: followers and waiting members stay active and where they belong (routines lose)
local lastP = nil
function lateUpdate()
  if not player then return end
  local pp = player.transform.position
  if lastP and (pp - lastP).magnitude > 8 then for _, mm in pairs(mates) do if mm.mode == "follow" and not mm.riding then mm.door = { from = lastP, to = pp } end end end
  lastP = pp
  local dt = Time.deltaTime
  local v = car()
  local driving = v ~= nil and v.isDriving()
  local seats = SEATS
  local ph = sd and sd.getPhase() or 0
  for _, p in ipairs(PEOPLE) do
    local m = mates[p.id]
    if m and go.IsAlive(m.o) then
      if not m.o.activeSelf then m.o:SetActive(true) end
      if m.mode == "wait" then
        m.riding = false
        if (m.o.transform.position - m.waitPos).magnitude > 0.5 then m.o.transform.position = m.waitPos end
      elseif driving and (m.riding or (m.o.transform.position - player.transform.position).magnitude < 6) and (p.id == "diana" or seats > 0) then
        if p.id ~= "diana" then seats -= 1 end
        m.riding = true
        m.o.transform.position = player.transform.position + Vector3(0, -0.25, 0)
      else
        if m.riding then m.riding = false; m.o.transform.position = player.transform.position - player.transform.forward * 2 end
        if ph ~= 1 or FOLLOW_RUN then
          local dazed = false
          for _, c in ipairs(comps) do if c.id == p.id and c.dazed then dazed = true end end
          local blindC = false
          for _, c in ipairs(comps) do if c.id == p.id and c.blind then blindC = true end end
          -- blinded: barely shuffles alone, keeps up when Aaron guides them by the hand (within 2.2 m)
          local guided = (m.o.transform.position - player.transform.position).magnitude < 2.2
          walk(m, dt, if blindC then (if guided then 0.6 else 0.08) elseif dazed and ph >= 1 then DAZED_RUN / RUN else 1)
        end
      end
    end
  end
end
