-- Looter: an armed survivor that fights in real time. Hostile ones go for Aaron; others fight
-- the nearest member of another faction (a clash Aaron can join or ignore). It closes in on the
-- navmesh (gunmen flank), attacks with a club or a pistol, and runs when badly hurt. Being hit
-- by Aaron turns it against him and is remembered, so events know whose side he took.
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Combat & danger zones
-- Inputs (inspector properties): kind (string), faction (string), hostile (Bool), hp (Float), speed (Float),
--   sight (Float), meleeDmg (Float), gunDmg (Float), gunRange (Float), label (string), holdPos (Bool),
--   targetsPlayer (Bool), hasGoal (Bool), goalX (Float), goalZ (Float), followPlayer (Bool)
-- API (functions other scripts call): getState, getTargetName, isDead, getHealth, getFaction, wasHitByPlayer,
--   setHostile, wasKilledFleeing, takeHit
-- Events / hooks: none
-- Talks to: Combat, HotZones, StealthManager
-- Config keys read: none
-- Session keys (SessionState): none
-- ──────────────────────────────────────────────────
properties = {
  kind = { type = string, default = "melee" },
  faction = { type = string, default = "looters" },
  hostile = { type = Bool, default = true },
  hp = { type = Float, default = 60 },
  speed = { type = Float, default = 3.2 },
  sight = { type = Float, default = 18 },
  meleeDmg = { type = Float, default = 7 },
  gunDmg = { type = Float, default = 15 },
  gunRange = { type = Float, default = 14 },
  label = { type = string, default = "Pillard" },
  holdPos = { type = Bool, default = false },       -- a defender at a post: turns and fights, never leaves it
  targetsPlayer = { type = Bool, default = false }, -- among other targets, also goes for Aaron (siege attackers)
  hasGoal = { type = Bool, default = false },       -- heads for a point (the shelter door) unless a target is close
  goalX = { type = Float, default = 0 },
  goalZ = { type = Float, default = 0 },
  followPlayer = { type = Bool, default = false },  -- an ally that walks with Aaron (looter raid crew)
  posted = { type = Bool, default = false },        -- a guard at a post (GuardPost): stays near it, looks around, chats
}
local killedFleeing = false
local maxHp = 60
local state: string = "idle"
local player, combat, stealth
local cd = 0
local bleed = 0
local flankSide = 1
local hitByPlayer = false
local armorPts, armorShare = 0, 0.6   -- a bulletproof vest given to a companion: points left, share of a hit it takes
local path, pathT, goal = {}, 0, nil
local labelT, cam
local target = nil
local scanT = 0
local lastPos, progT, stuckN = nil, 0, 0
local wander, wanderT = nil, 0
local detour = nil
local zonesRef = nil
local function Z()
  -- looked up once: a scene without hot zones caches false instead of searching the whole scene every frame
  if zonesRef == nil then local s = go.Find("GameSession_Live"); zonesRef = (s and s:GetComponent("HotZones")) or false end
  return zonesRef
end

local function flat(v) return Vector3(v.x, 0, v.z) end
function getState() return state end
function getTargetName() return if target and go.IsAlive(target) then target.name else "" end
function isDead() return state == "dead" end
function getHealth() return self.hp end
function getFaction() return self.faction end
function wasHitByPlayer() return hitByPlayer end
function setHostile(b) self.hostile = b end
function wasKilledFleeing() return killedFleeing end

function start()
  maxHp = self.hp
  flankSide = if math.random() < 0.5 then -1 else 1
  local s = go.Find("GameSession_Live")
  combat = s and s:GetComponent("Combat")
  stealth = s and s:GetComponent("StealthManager")
end

-- a vest on this fighter (siege defenders): takes companionVestShare of every hit until its points are gone
function setArmor(v)
  armorPts = v or 0
  local s0 = go.Find("GameSession_Live"); local c0 = s0 and s0:GetComponent("GameConfig")
  armorShare = (c0 and c0.num("companionVestShare")) or 0.6
end
function getArmor() return armorPts end
function takeHit(dmg, bleeds, byPlayer)
  if state == "dead" then return end
  if armorPts > 0 then local a = math.min(armorPts, dmg * armorShare); armorPts -= a; dmg -= a end
  self.hp -= dmg
  if bleeds then bleed = bleed + 1 end
  if byPlayer then hitByPlayer = true; self.hostile = true; scanT = 0; if player and alertTo then alertTo(player.transform.position) end end
  if state == "idle" then state = "approach" end
  if self.hp <= 0 then
    if state == "flee" and byPlayer then killedFleeing = true end
    state = "dead"
    go.transform:SetEulerAngles(90, go.transform.eulerAngles.y, 0)
    local col = go:GetComponent("CapsuleCollider")
    if col then col.enabled = false end
  elseif self.hp < maxHp * 0.3 and not self.hostile then state = "flee" end   -- hostile ones decide in combat (retreat or surrender)
end

local pathBudget = nil
local function budgetTake()
  if pathBudget == nil then local gm0 = go.Find("Game Managers"); pathBudget = (gm0 and gm0:GetComponent("PathBudget")) or false end
  if not pathBudget then return true end
  return pathBudget.take()
end
local function navTarget(t, dt)
  pathT -= dt
  if pathT <= 0 or goal == nil or (goal - t).magnitude > 2 then
    if not budgetTake() then return path[1] or t end   -- path budget spent this frame: ask again next frame
    pathT = 0.6; goal = t; path = {}
    if Navigation.isReady then
      local np = Navigation.CalculatePath(go.transform.position, t)
      -- a target off the navmesh (inside a wreck, behind a wall): aim at the nearest walkable point instead
      if not np or np.status == 2 or np.cornerCount <= 1 then
        local sp = Navigation.SamplePosition(t, 4)
        if sp then np = Navigation.CalculatePath(go.transform.position, sp.position) end
      end
      if np and np.status ~= 2 and np.cornerCount > 1 then for i = 1, np.cornerCount - 1 do table.insert(path, np:GetCorner(i)) end end
    end
  end
  while #path > 0 and flat(path[1] - go.transform.position).magnitude < 0.4 do table.remove(path, 1) end
  -- hot zones: survivors keep out of fire, fallout hot spots and looter turf; looters only out of fire
  local zr = Z()
  if zr and zr.count() > 0 then
    local here = go.transform.position
    if detour and flat(detour - here).magnitude < 1.2 then detour = nil end
    if not detour then
      local nextP = path[1] or t
      local survivor = self.faction ~= "looters"
      local b = zr.blocking(here.x, here.z, nextP.x, nextP.z, survivor, survivor)
      if b ~= "" and flat(t - here).magnitude > 3 then
        local cx, cz, rr = string.match(b, "([%-%d%.]+)|([%-%d%.]+)|([%d%.]+)")
        local c = Vector3(tonumber(cx) or 0, here.y, tonumber(cz) or 0)
        local seg = flat(nextP - here).normalized
        local perp = Vector3(-seg.z, 0, seg.x)
        local side = if (c - here).x * perp.x + (c - here).z * perp.z > 0 then -1 else 1
        local cand = c + perp * side * ((tonumber(rr) or 5) + 2.5)
        local sp = Navigation.SamplePosition(cand, 4)
        detour = if sp then sp.position else cand
      end
    end
    if detour then return detour end
  end
  return path[1] or t
end
local function moveTo(t, speed, dt)
  t = navTarget(t, dt)
  local p = go.transform.position
  local d = flat(t - p)
  if d.magnitude < 0.05 then return end
  local dir = d.normalized
  -- keep apart from the others
  local sep = Vector3(0, 0, 0)
  local n = go.GetGameObjectWithTagCount("Enemy")
  for i = 0, n - 1 do
    local o = go.GetGameObjectWithTagAt("Enemy", i)
    if o and o ~= go then local v = flat(p - o.transform.position); local m = v.magnitude; if m < 1.0 and m > 0.01 then sep = sep + v.normalized * (1.0 - m) end end
  end
  -- something solid ahead (a car, a wall corner, a door frame): sidestep
  local hit = Physics.Raycast(p + Vector3(0, 0.8, 0), dir, 1.0)
  if hit and hit.collider and hit.collider.gameObject ~= player and hit.collider.gameObject ~= go then dir = (dir + Vector3(dir.z * flankSide, 0, -dir.x * flankSide) * 1.3).normalized end
  local mv = dir + sep * 1.2
  if mv.magnitude < 0.01 then return end
  mv = mv.normalized * math.min(speed * dt, d.magnitude)
  local hit2 = Physics.Raycast(p + Vector3(0, 0.8, 0), mv.normalized, mv.magnitude + 0.35)
  -- only walls and objects stop a step; other fighters are pushed apart by the separation above
  if hit2 and hit2.collider and hit2.collider.gameObject ~= player and hit2.collider.gameObject ~= go and hit2.collider.gameObject.tag ~= "Enemy" then mv = Vector3(0, 0, 0) end
  go.transform.position = p + mv
  if mv.magnitude > 0.001 then go.transform:SetEulerAngles(0, math.deg(math.atan2(mv.x, mv.z)), 0) end
  -- unstuck: no progress -> other flank and a fresh path, then back onto the navmesh
  progT += dt
  if progT > 1.5 then
    progT = 0
    if lastPos and flat(p - lastPos).magnitude < 0.3 then
      stuckN += 1; flankSide = -flankSide; pathT = 0
      if stuckN >= 3 then local sp = Navigation.SamplePosition(p, 3); if sp then go.transform.position = sp.position end; stuckN = 0 end
    else stuckN = 0 end
    lastPos = p
  end
end

local function pickTarget()
  if self.hostile then return player end
  local best, bestD = nil, self.sight
  if self.targetsPlayer and player then local d = (player.transform.position - go.transform.position).magnitude; if d < bestD then best, bestD = player, d end end
  local n = go.GetGameObjectWithTagCount("Enemy")
  for i = 0, n - 1 do
    local o = go.GetGameObjectWithTagAt("Enemy", i)
    if o and o ~= go then
      local lo = o:GetComponent("Looter")
      -- looters fight everyone else; the other factions are on the same side against them
      if lo and not lo.isDead() and ((lo.getFaction() == "looters") ~= (self.faction == "looters")) then
        local d = (o.transform.position - go.transform.position).magnitude
        if d < bestD then best, bestD = o, d end
      end
    end
  end
  return best
end

local function strike(dmg, bleeds)
  if target == player then if combat then combat.hurtAaron(dmg, bleeds, "npc") end
  else local lo = target and target:GetComponent("Looter"); if lo then lo.takeHit(dmg * 0.5, false, false) end end   -- NPC fights last long enough for Aaron to choose
end

-- the original fight logic, kept for siege attackers, Aaron's raid crew, neutral NPCs fighting looters
local function legacyUpdate(dt)
  scanT -= dt
  if scanT <= 0 or not go.IsAlive(target) then
    scanT = 0.5
    target = pickTarget()
  end
  local p = go.transform.position
  -- no one close: walk to the goal (siege door) or follow Aaron (raid crew)
  local far = target == nil or (target.transform.position - p).magnitude > 12
  local fleeing = getState() == "flee"
  if self.hasGoal and far and not fleeing then moveTo(Vector3(self.goalX, p.y, self.goalZ), self.speed, dt); return end
  if not target then
    if self.followPlayer then local d = flat(player.transform.position - p).magnitude; if d > 3 then moveTo(player.transform.position, self.speed * 1.1, dt) end
    else idleTick(dt, p); idleBarks(dt) end
    return
  end
  local tp = target.transform.position
  local toT = flat(tp - p)
  local dist = toT.magnitude
  cd = cd - dt
  if state == "idle" then
    if dist < self.sight then state = "approach" end
    return
  end
  if state == "flee" and not self.holdPos then
    moveTo(p - toT.normalized * 5, self.speed * 1.2, dt)
    if (flat(player.transform.position - p)).magnitude > 40 then go:SetActive(false) end
    return
  end
  local wantRange = if self.kind == "pistol" then self.gunRange * 0.7 else 1.1
  if self.holdPos then go.transform:SetEulerAngles(0, math.deg(math.atan2(toT.x, toT.z)), 0)
  elseif dist > wantRange then
    local t = tp
    if self.kind == "pistol" and dist < 16 then t = tp + Vector3(-toT.normalized.z * flankSide, 0, toT.normalized.x * flankSide) * 5 end
    moveTo(t, self.speed, dt)
  else
    go.transform:SetEulerAngles(0, math.deg(math.atan2(toT.x, toT.z)), 0)
  end
  if cd <= 0 then
    if self.kind == "melee" and dist < 1.5 then
      cd = 1.4; strike(self.meleeDmg, math.random() < 0.15)
    elseif self.kind == "pistol" and dist < self.gunRange then
      cd = 1.3
      if stealth then stealth.emitNoise(p, 35, true) end
      if target == player then if combat then combat.enemyShot(p + Vector3(0, 1.3, 0), self.gunDmg) end
      elseif math.random() < 0.5 then strike(self.gunDmg, true) end
    end
  end
end

-- ── state machine for NPCs hostile to Aaron ─────────────────────────────────────────────
-- idle (patrol or post, gestures) -> suspicious (detection meter fills while Aaron is seen or heard; stops
-- and turns) -> investigate (walks to the last noise/sighting, checks nearby spots, gives up and returns)
-- -> combat (calls allies within 22 m, cover, flank, melee or pistol, reloads, retreats or surrenders when
-- hurt) -> search (sweeps around the last sighting) ; flee ; surrender (E tie up / F release) ; tied.
local meter = 0
local lastKnown = nil
local lastSeenT = -99
local stateT = 0
local home, homeYaw = nil, 0
local mag, ammo, reloadT = 6, 6, 0
local coverPt, coverT = nil, 0
local searchPts, searchIdx, searchBarkT = nil, 1, 0
local attnMul, attnCone = 1, 120
local away = nil
local turnT, turnYaw = 0, nil
local idleBarkT = 12 + math.random() * 25
local senseT, seenC, dC, rangeC, noiseC = 0, false, 0, 1, nil
local lastNoiseT = 0
local barksRef, hudRef, invRef, pcRef, tmRef = nil, nil, nil, nil, nil
local promptShown, saidPlayerReload = false, false
local function B() if barksRef == nil then local s = go.Find("GameSession_Live"); barksRef = s and s:GetComponent("Barks") or false end; return barksRef or nil end
local function bark(st, urgent) local b = B(); if b then b.say(go, self.faction, st, urgent == true) end end
local function act(st) local b = B(); if b then b.say(go, "action", st, false) end end
local function setState(s) if s ~= state then state = s; stateT = 0 end end
local function setLabelText(t) local lb = labelT and labelT.gameObject:GetComponent("WorldText"); if lb then lb.text = t end end
function setAttention(mul, cone) attnMul, attnCone = mul, cone end
function getAttention() return attnMul end
function setAway(x, z, on) if on then away = Vector3(x, go.transform.position.y, z) else away = nil end end
function isCalm() return state == "idle" or state == "returning" end
function getMeter() return meter end
function debugSense() return string.format("%s seen=%s d=%.1f r=%.1f m=%.2f hostile=%s", state, tostring(seenC), dC, rangeC, meter, tostring(self.hostile)) end
function alertTo(pos, quiet)
  if state == "dead" or state == "flee" or state == "surrender" or state == "tied" then return end
  lastKnown = pos; meter = 1; lastSeenT = Time.time
  if self.hostile and state ~= "combat" then setState("combat"); target = player; if not quiet then bark("alert", true) end end
end
local function callAllies(pos, search)
  local me = go.transform.position
  local n = go.GetGameObjectWithTagCount("Enemy")
  for i = 0, n - 1 do
    local o = go.GetGameObjectWithTagAt("Enemy", i)
    if o and o ~= go and (o.transform.position - me).magnitude < 22 then
      local lo = o:GetComponent("Looter")
      if lo and not lo.isDead() and lo.getFaction() == self.faction then
        if search then lo.joinSearch(pos) else lo.alertTo(pos, true) end
      end
    end
  end
end
local function faceTo(pos, dt, rate)
  local to = flat(pos - go.transform.position)
  if to.magnitude < 0.05 then return end
  local want = math.deg(math.atan2(to.x, to.z))
  local cur = go.transform.eulerAngles.y
  local diff = ((want - cur + 540) % 360) - 180
  go.transform:SetEulerAngles(0, cur + math.clamp(diff, -rate * dt, rate * dt), 0)
end
local function canSee()
  local me = go.transform.position
  local pp = player.transform.position
  local to = flat(pp - me)
  local d = to.magnitude
  if not pcRef then pcRef = player:GetComponent("PlayerController") end
  if not tmRef then local s = go.Find("GameSession_Live"); tmRef = s and s:GetComponent("TimeManager") end
  local range = self.sight * attnMul
  if pcRef and pcRef.isCrouched() then range = range * 0.6 end
  if tmRef then local h = tmRef.getHourFloat(); if h >= 20.5 or h < 6 then range = range * 0.75 end end
  if d > range then return false, d, range end
  if d > 1.5 then
    local f = go.transform.forward
    if (f.x * to.x + f.z * to.z) / d < math.cos(math.rad(attnCone * 0.5)) then return false, d, range end
  end
  local eye = me + Vector3(0, 1.5, 0)
  local dir = (pp + Vector3(0, 1.2, 0)) - eye
  local hit = Physics.Raycast(eye + dir.normalized * 0.4, dir.normalized, dir.magnitude - 0.4)
  if hit and hit.collider and hit.collider.gameObject ~= player and not hit.collider.transform:IsChildOf(player.transform) then return false, d, range end
  return true, d, range
end
local function heard()
  if not stealth then return nil end
  local me = go.transform.position
  local best = nil
  for i = 1, stealth.getNoiseCount() do
    local t = stealth.getNoiseTime(i)
    if t > lastNoiseT and Time.time - t < 1.0 then
      local np0 = stealth.getNoisePos(i)
      local np = Vector3(np0.x, np0.y, np0.z)
      local r = stealth.getNoiseRadius(i)
      if (np - me).magnitude <= r * attnMul and (np - me).magnitude > 1.5 then best = { pos = np, loud = r >= 20 } end
      lastNoiseT = math.max(lastNoiseT, t)
    end
  end
  return best
end
local function pickCover(from)
  if not Navigation.isReady then return nil end
  local me = go.transform.position
  local best, bestD = nil, 99
  for _ = 1, 8 do
    local np = Navigation.RandomPoint(me, 6)
    if np then
      local q = np.position
      local eye = q + Vector3(0, 1.0, 0)
      local dir = (from + Vector3(0, 1.2, 0)) - eye
      local h = Physics.Raycast(eye, dir.normalized, dir.magnitude - 0.5)
      if h and h.collider and h.collider.gameObject ~= player then local dd = (q - me).magnitude; if dd < bestD then best, bestD = q, dd end end
    end
  end
  return best
end
local function spots(center, r, n)
  local pts = {}
  if Navigation.isReady then for _ = 1, n * 2 do if #pts >= n then break end; local np = Navigation.RandomPoint(center, r); if np then table.insert(pts, np.position) end end end
  if #pts == 0 then table.insert(pts, center) end
  return pts
end
function joinSearch(pos)
  if state == "dead" or state == "flee" or state == "surrender" or state == "tied" or state == "combat" then return end
  lastKnown = pos; setState("search"); searchPts = spots(pos, 10, 4); searchIdx = 1
end
function idleTick(dt, p)
  if away then moveTo(away, self.speed * 0.5, dt); return end
  if self.posted or self.holdPos then
    if not home then home = p; homeYaw = go.transform.eulerAngles.y end
    if self.posted and flat(home - p).magnitude > 0.8 then moveTo(home, self.speed * 0.5, dt); return end
    -- alive at the post: looks around now and then
    turnT -= dt
    if turnT <= 0 then turnT = 3 + math.random() * 5; turnYaw = homeYaw + (math.random() * 140 - 70) end
    if turnYaw then local cur = go.transform.eulerAngles.y; local diff = ((turnYaw - cur + 540) % 360) - 180; go.transform:SetEulerAngles(0, cur + math.clamp(diff, -50 * dt, 50 * dt), 0) end
    return
  end
  if self.hasGoal or not Navigation.isReady then return end
      -- nothing to fight: move in character. Most survivors keep close to walls and wrecks (cover)
      -- and pause there; looters cut straight across open ground.
      wanderT -= dt
      if wander == nil or flat(wander - p).magnitude < 0.8 or wanderT < -12 then
        if wanderT <= 0 then
          wander = nil
          for _ = 1, 6 do
            local np = Navigation.RandomPoint(p, 14)
            if np then
              local q = np.position
              local cover = self.faction == "looters"
              if not cover then
                for _, dv in ipairs({ Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1) }) do
                  local h = Physics.Raycast(q + Vector3(0, 0.8, 0), dv, 3)
                  if h and h.collider then cover = true; break end
                end
              end
              local zr2 = Z()
              local kindHere = if zr2 then zr2.zoneAt(q.x, q.z) else ""
              if self.faction == "looters" then cover = kindHere ~= "fire"
              elseif kindHere ~= "" then cover = false end
              if cover then wander = q; break end
            end
          end
          wanderT = 3 + math.random() * 4
        end
      elseif wander then moveTo(wander, self.speed * (if self.faction == "looters" then 0.6 else 0.4), dt) end
end
function idleBarks(dt)
  idleBarkT -= dt
  if idleBarkT > 0 then return end
  idleBarkT = 20 + math.random() * 25
  if attnMul < 0.9 then return end   -- chatting with a partner (GuardPost speaks for him)
  local r = math.random()
  if r < 0.5 then bark("patrol") elseif r < 0.7 then act("smoke") elseif r < 0.85 then act("weapon") else act("drink") end
end
local function surrenderTick(dt)
  faceTo(player.transform.position, dt, 120)
  if not hudRef then local s = go.Find("GameSession_Live"); hudRef = s and s:GetComponent("Hud"); invRef = s and s:GetComponent("Inventory") end
  local near = flat(player.transform.position - go.transform.position).magnitude < 1.9
  local b = B()
  if near ~= promptShown and hudRef then promptShown = near; if near then hudRef.showPrompt(b and b.ui("surrenderPrompt") or "E / F") else hudRef.hidePrompt() end end
  if not near then return end
  if Input.GetKeyDown("e") then
    if invRef and (invRef.count("aaron", "plastic_tape") > 0 or invRef.count("aaron", "rope") > 0) then
      setState("tied"); bark("tied")
      go.transform.localScale = Vector3(1, 0.65, 1)
      setLabelText(self.label .. " (" .. (b and b.ui("tiedUp") or "tied") .. ")")
      if hudRef then hudRef.hidePrompt() end
      promptShown = false
    elseif hudRef then hudRef.showSubtitle(b and b.ui("needTape") or "Tape or rope needed", 2.5) end
  elseif Input.GetKeyDown("f") then
    self.hostile = false; setState("flee"); bark("released")
    setLabelText(self.label)
    if hudRef then hudRef.hidePrompt() end
    promptShown = false
  end
end
local function combatTick(dt, p)
  target = player
  if seenC then lastKnown = player.transform.position; lastSeenT = Time.time end
  local tp = lastKnown or player.transform.position
  local toT = flat(tp - p)
  local dist = toT.magnitude
  if seenC and combat and combat.isReloading() then
    if not saidPlayerReload then saidPlayerReload = true; bark("playerReload", true) end
  else saidPlayerReload = false end
  if Time.time - lastSeenT > 6 then
    setState("search"); searchPts = spots(tp, 10, 4); searchIdx = 1; target = nil
    bark("lost"); callAllies(tp, true)
    return
  end
  if self.hp < maxHp * 0.3 and not self.holdPos then
    local w = combat and combat.getWeapon() or "fists"
    if w ~= "fists" and w ~= "" and seenC and dist < 9 and math.random() < 0.6 then
      setState("surrender"); self.kind = "none"; target = nil; bark("surrender", true)
      local b = B(); setLabelText(self.label .. " (" .. (b and b.ui("surrendered") or "hands up") .. ")")
    else setState("flee"); bark("hurt", true) end
    return
  end
  if self.kind == "pistol" then
    if reloadT > 0 then
      reloadT -= dt
      if reloadT <= 0 then ammo = mag end
      coverT -= dt
      if coverT <= 0 then coverT = 2; coverPt = pickCover(player.transform.position) end
      if coverPt then moveTo(coverPt, self.speed * 1.1, dt) end
      return
    end
    coverT -= dt
    if coverT <= 0 then
      coverT = 3 + math.random() * 2
      coverPt = if math.random() < 0.45 then pickCover(player.transform.position) else nil
    end
    if not seenC or dist > self.gunRange * 0.7 then
      local t = tp
      if dist < 16 then t = tp + Vector3(-toT.normalized.z * flankSide, 0, toT.normalized.x * flankSide) * 5 end
      moveTo(t, self.speed, dt)
    elseif coverPt and flat(coverPt - p).magnitude > 0.6 then moveTo(coverPt, self.speed, dt)
    else faceTo(tp, dt, 360) end
    if seenC and cd <= 0 and dist < self.gunRange then
      cd = 1.3; ammo -= 1
      if stealth then stealth.emitNoise(p, 35, true) end
      if combat then combat.enemyShot(p + Vector3(0, 1.3, 0), self.gunDmg) end
      if ammo <= 0 then reloadT = 2.4; coverT = 0; bark("reload", true) end
    end
  elseif self.kind == "melee" then
    if dist > 1.1 then moveTo(tp, self.speed, dt) else faceTo(tp, dt, 360) end
    if seenC and cd <= 0 and dist < 1.5 then cd = 1.4; strike(self.meleeDmg, math.random() < 0.15) end
  end
end
local function brainUpdate(dt)
  local p = go.transform.position
  if not home then home = p; homeYaw = go.transform.eulerAngles.y end
  stateT += dt
  cd -= dt
  senseT -= dt
  local tick = senseT <= 0
  if tick then
    senseT = 0.15
    local s, d, r = canSee()
    seenC, dC, rangeC = s, d or 0, r or 1
    noiseC = heard()
  end
  local rate = 0.25 + 1.6 * math.max(0, 1 - dC / math.max(rangeC, 0.1))
  if state == "idle" or state == "returning" then
    target = nil
    if tick and seenC then
      meter = math.min(1, meter + rate * 0.15); lastKnown = player.transform.position; setState("suspicious"); bark("suspicious")
    elseif tick and noiseC then
      lastKnown = noiseC.pos; meter = math.max(meter, 0.5)
      if noiseC.loud and (noiseC.pos - p).magnitude < 25 then setState("investigate"); bark("investigate") else setState("suspicious"); bark("suspicious") end
    elseif state == "returning" then
      if flat(home - p).magnitude > 0.8 then moveTo(home, self.speed * 0.5, dt) else setState("idle") end
    else
      idleTick(dt, p); idleBarks(dt)
    end
  elseif state == "suspicious" then
    target = nil
    if lastKnown then faceTo(lastKnown, dt, 200) end
    if tick then
      if seenC then meter = math.min(1, meter + rate * 0.15); lastKnown = player.transform.position; lastSeenT = Time.time
      else meter = math.max(0, meter - 0.015) end
      if noiseC then lastKnown = noiseC.pos; meter = math.min(1, meter + 0.1) end
    end
    if meter >= 1 then
      setState("combat"); target = player; bark("alert", true); callAllies(lastKnown, false)
    elseif not seenC and stateT > 1.5 and meter > 0.2 then
      setState("investigate"); searchPts = nil; bark("investigate")
    elseif meter <= 0 then
      setState("returning"); bark("giveup")
    end
  elseif state == "investigate" or state == "search" then
    local searching = state == "search"
    target = nil
    if tick and seenC then
      meter = math.min(1, meter + rate * 0.15 * (if searching then 3 else 1)); lastKnown = player.transform.position
      if meter >= 1 then setState("combat"); target = player; bark("alert", true); callAllies(lastKnown, false); return end
    end
    if searching then
      searchBarkT -= dt
      if searchBarkT <= 0 then searchBarkT = 6 + math.random() * 4; bark("search") end
    end
    if not searchPts then
      if lastKnown and flat(lastKnown - p).magnitude > 1.3 then moveTo(lastKnown, self.speed * 0.55, dt)
      else searchPts = spots(lastKnown or p, 5, 3); searchIdx = 1 end
    else
      local sp = searchPts[searchIdx]
      if sp and flat(sp - p).magnitude > 1.0 then moveTo(sp, self.speed * (if searching then 0.8 else 0.5), dt)
      elseif sp then searchIdx += 1 end
    end
    if stateT > (if searching then 22 else 14) or (searchPts ~= nil and searchIdx > #searchPts) then
      searchPts = nil; meter = 0; setState("returning"); bark("giveup")
    end
  elseif state == "combat" then
    combatTick(dt, p)
  elseif state == "flee" then
    local away2 = flat(p - player.transform.position)
    moveTo(p + away2.normalized * 5, self.speed * 1.2, dt)
    if away2.magnitude > 40 then go:SetActive(false) end
  else
    setState("idle")
  end
end
-- AI level of detail: > 40 m from Aaron or off camera = think once a second; > 80 m = frozen
local lodT, frozen, camComp = 0, false, nil
local function offscreen(p)
  if not camComp and go.IsAlive(cam) then camComp = cam:GetComponent("Camera") end
  if not camComp then return false end
  local v = camComp:WorldToViewportPoint(p)
  return v.z < 0 or v.x < -0.15 or v.x > 1.15 or v.y < -0.15 or v.y > 1.15
end
local function setFrozen(v)
  frozen = v
  -- never freeze inside a wall: snap onto the walkable mesh first
  if v and Navigation.isReady then local sp = Navigation.SamplePosition(go.transform.position, 2.5); if sp then go.transform.position = sp.position end end
  local an = go:GetComponent("CharacterAnimator"); if an then an.enabled = not v end
end
function update()
  local dt = Time.deltaTime
  if dt <= 0 or state == "dead" then return end
  if not go.IsAlive(cam) then cam = go.Find("Camera") end
  if not labelT then labelT = go.transform:Find("Label") end
  if labelT and cam then labelT.rotation = cam.transform.rotation end
  if not go.IsAlive(player) then player = go.Find("Player"); if not player then return end end
  if bleed > 0 then takeHit(bleed * 1.5 * dt, false, false); if state == "dead" then return end end
  if state == "tied" then return end
  if state == "surrender" then surrenderTick(dt); return end
  if state ~= "combat" then
    local dA = (player.transform.position - go.transform.position).magnitude
    if dA > 80 then if not frozen then setFrozen(true) end; return end
    if frozen then setFrozen(false) end
    if dA > 40 or offscreen(go.transform.position) then
      lodT += dt
      if lodT < 1.0 then return end
      dt = math.min(lodT, 1.0); lodT = 0
    end
  elseif frozen then setFrozen(false) end
  if self.hostile and not self.hasGoal and not self.followPlayer and not self.targetsPlayer then brainUpdate(dt) else legacyUpdate(dt) end
end
