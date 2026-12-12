-- Combat: real-time fighting for Aaron. 1 fists, 2 melee weapon (knife or crowbar), 3 firearm
-- (pistol or shotgun), left click attacks toward the mouse, V kicks, R reloads, X bandages
-- (first aid kit; whiskey only disinfects). Gunshots are loud (noise ring, everyone hears).
-- Crouching behind something halves the chance enemy bullets hit. Wounds bleed until
-- bandaged; untreated wounds get infected after 12 game hours. Health 0 = game over.
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Combat & danger zones
-- Inputs (inspector properties): enemyPrefab (GameObject)
-- API (functions other scripts call): lastShotAgo, attack, hurtAaron, enemyShot, isDead, spawnEnemy, spawnAt,
--   spawnSiege, spawnFaction, getWeapon
-- Events / hooks: none
-- Talks to: ClueManager, EndingUI, Equipment, GameConfig, Hud, InspectionView, Inventory, ListPanel,
--   Localization, Looter, PauseMenu, Phone, PlayerController, PoliceForce, SessionState, StealthManager,
--   TestMode, TimeManager
-- Config keys read: armorBulletShare, armorMeleeShare, sealFistDmg, sealKickDmg, sealMeleeTaken
-- Session keys (SessionState): ammo.reserve, armor, health, mag., test.god, tool.crowbar
-- ──────────────────────────────────────────────────
properties = {
  enemyPrefab = { type = GameObject },
}
local W = {
  fists   = { range = 1.3, dmg = 8,  cd = 0.45, noise = 3, melee = true },
  kick    = { range = 1.5, dmg = 13, cd = 0.8,  noise = 4, melee = true },
  knife   = { range = 1.3, dmg = 30, cd = 0.5,  noise = 2, melee = true, bleed = true },
  crowbar = { range = 1.7, dmg = 22, cd = 0.7,  noise = 6, melee = true },
  pistol  = { range = 30,  dmg = 45, cd = 0.35, noise = 40, mag = 15, reload = 1.6 },
  shotgun = { range = 18,  dmg = 28, cd = 0.9,  noise = 50, mag = 6,  reload = 3.0, pellets = 5 },
}
local state, inv, stealth, hud, loc, tm, ending
local current = "fists"
local cd, reloadT = 0, 0
local bleeding = false
local woundAt = -1          -- game minute of the last untreated wound
local infected = false
local dead = false
local hudT = nil
local lp, iv, phone, pause
local timer = 0
local bikerBarFight   -- defined further down

local function L(k) return if loc then loc.t(k) else k end
local function hp() return tonumber(state.get("health") or 100) or 100 end
-- test.god (set only by playtest tooling): Aaron takes no damage
local function setHp(v) if state.get("test.god") and v < (tonumber(state.get("health") or 100) or 100) then return end; state.set("health", math.clamp(v, 0, 100)) end
local function has(id) return inv.count("aaron", id) > 0 end
local function owned(w)
  if w == "fists" or w == "kick" then return true end
  if w == "crowbar" then return state.get("tool.crowbar") == true end
  return has(w)
end
local function loaded(w) return tonumber(state.get("mag." .. w) or 0) or 0 end
local function reserve() return tonumber(state.get("ammo.reserve") or 0) or 0 end

function start()
  local cfgS = go:GetComponent("GameConfig")
  if cfgS then W.fists.dmg = cfgS.num("sealFistDmg"); W.kick.dmg = cfgS.num("sealKickDmg") end
  local s = go
  state = s:GetComponent("SessionState"); inv = s:GetComponent("Inventory"); stealth = s:GetComponent("StealthManager")
  loc = s:GetComponent("Localization"); tm = s:GetComponent("TimeManager")
  local h = s.transform:Find("Session UI/HUD")
  hud = h and h.gameObject:GetComponent("Hud")
  local pc = h and h:Find("PanelController")
  ending = pc and pc.gameObject:GetComponent("EndingUI")
  if pc then lp = pc.gameObject:GetComponent("ListPanel"); iv = pc.gameObject:GetComponent("InspectionView"); pause = pc.gameObject:GetComponent("PauseMenu") end
  local ph = h and h:Find("Phone")
  phone = ph and ph.gameObject:GetComponent("Phone")
  local ct = h and h:Find("CombatText")
  hudT = ct and ct.gameObject:GetComponent("Text")
end

local function player() return go.Find("Player") end
-- retinal burn: a blind spot makes aim wander (AIM_JITTER deg, +30 %)
local AIM_JITTER = 5
function getAimSpread()
  local s0 = go.Find("GameSession_Live"); local st0 = s0 and s0:GetComponent("SessionState")
  return if st0 and st0.get("aaron.retina") then AIM_JITTER * 1.3 else 0
end
local function jitter(d)
  local s = getAimSpread()
  if s <= 0 then return d end
  local a = math.rad((math.random() * 2 - 1) * s)
  local c, sn = math.cos(a), math.sin(a)
  return Vector3(d.x * c - d.z * sn, 0, d.x * sn + d.z * c)
end
local function aimDir(p)
  local cam = go.Find("Camera")
  local c = cam and cam:GetComponent("Camera")
  if c then
    local m = Input.mousePosition
    local hit = c:ScreenPointRaycast(m.x, m.y, 200)
    if hit and hit.collider then
      local d = hit.point - p
      d = Vector3(d.x, 0, d.z)
      if d.magnitude > 0.1 then return jitter(d.normalized) end
    end
  end
  return jitter(player().transform.forward)
end

local function enemies()
  local out = {}
  local n = go.GetGameObjectWithTagCount("Enemy")
  for i = 0, n - 1 do local o = go.GetGameObjectWithTagAt("Enemy", i); if o then table.insert(out, o) end end
  return out
end

local function cfgNum(k) local c = go:GetComponent("GameConfig"); return c and c.num(k) or 0 end
local function melee(w, p, dir)
  local best, bestD = nil, 99
  for _, e in ipairs(enemies()) do
    local lo = e:GetComponent("Looter")
    if lo and not lo.isDead() then
      local d = e.transform.position - p
      d = Vector3(d.x, 0, d.z)
      local dist = d.magnitude
      if dist < W[w].range and dist < bestD and (dist < 0.6 or (d.x * dir.x + d.z * dir.z) / dist > 0.4) then best, bestD = lo, dist end
    end
  end
  if best then best.takeHit(W[w].dmg, W[w].bleed == true, true) end
  return best ~= nil
end

local lastShotT = -99
local lastShotP = Vector3(0, -999, 0)
function lastShotAgo() return Time.time - lastShotT end
function lastShotPosition() return lastShotP end
function isReloading() return reloadT > 0 end
-- a gunshot heard at x,y,z with no bullet (tests and scripted events): civilians flee, police respond
function shotHeardAt(x, y, z) lastShotT = Time.time; lastShotP = Vector3(x, y, z); if stealth then stealth.emitNoise(lastShotP, 35, true) end end
local function shoot(w, p, dir)
  lastShotT = Time.time; lastShotP = p
  local spec = W[w]
  local pellets = spec.pellets or 1
  for i = 1, pellets do
    local a = if pellets > 1 then (math.random() - 0.5) * cfgNum("shotgunSpread") else 0
    local d = Vector3(dir.x * math.cos(a) - dir.z * math.sin(a), 0, dir.x * math.sin(a) + dir.z * math.cos(a))
    local hit = Physics.Raycast(p + Vector3(0, 1.3, 0) + d * 0.5, d, spec.range)
    if hit and hit.collider then
      local lo = hit.collider.gameObject:GetComponent("Looter")
      if lo then lo.takeHit(spec.dmg * (1 - hit.distance / (spec.range * cfgNum("gunFalloffRangeMul"))), true, true) end
    end
  end
end

function attack(w)
  if dead or cd > 0 or reloadT > 0 then return end
  local pl = player()
  if not pl then return end
  local p = pl.transform.position
  local dir = aimDir(p)
  pl.transform:SetEulerAngles(0, math.deg(math.atan2(dir.x, dir.z)), 0)
  local spec = W[w]
  cd = spec.cd
  bikerBarFight(p)
  if spec.melee then melee(w, p, dir)
  else
    if loaded(w) <= 0 then if hud then hud.showSubtitle(L("cb.empty"), 1.5) end; return end
    state.set("mag." .. w, loaded(w) - 1)
    shoot(w, p, dir)
  end
  if stealth then stealth.emitNoise(p, spec.noise, spec.noise >= 20) end
  -- police officers hit or shot at fight back (PoliceForce)
  local pf = go:GetComponent("PoliceForce")
  if pf then pf.onAaronAttack(p, dir, spec.range, spec.melee == true, spec.dmg, spec.noise >= 20) end
end

local function reload()
  local spec = W[current]
  if spec.melee or reloadT > 0 then return end
  local need = spec.mag - loaded(current)
  if need <= 0 then return end
  if reserve() < need and inv.remove("aaron", "ammo", 1) then state.set("ammo.reserve", reserve() + 50) end
  if reserve() <= 0 then if hud then hud.showSubtitle(L("cb.noAmmo"), 1.5) end; return end
  reloadT = spec.reload
end

-- called by enemies ------------------------------------------------------------------
-- puts the vest from the bag on, or takes the worn one off: "on" | "off" | "none"
function toggleVest()
  local eqB = go:GetComponent("Equipment")
  local r = "none"
  if eqB and eqB.isWorn("vest") then eqB.unequip("vest"); r = "off"
  elseif eqB and eqB.equip("vest") then r = "on" end
  if hud then hud.showSubtitle(if r == "on" then string.format(L("armor.on"), math.floor(eqB.durability("vest"))) else L("armor." .. r), 3) end
  return r
end
function hurtAaron(dmg, bleeds, src)
  if dead then return end
  -- dying of cold, sickness or a flood in the sewers is not a fight
  if src == "wound" and SceneManager.GetActiveScene().name == "Sewers" and hp() <= 0 then
    dead = true
    local pl = player(); local pc = pl and pl:GetComponent("PlayerController"); if pc then pc.setLocked(true) end
    if ending then ending.show("dead_sewers") end
    return
  end
  -- a helmet takes the edge off blows and bullets to the head, and dents doing it
  if src == "gun" or src == "npc" then
    local eqC = go:GetComponent("Equipment")
    if eqC and eqC.isWorn("helmet") then dmg = dmg * cfgNum("helmetDamageFactor"); eqC.wear("helmet", cfgNum("helmetWearPerHit")) end
  end
  -- body armor first: a vest stops most of a bullet and some of a blow, and wears down doing it
  local armor = tonumber(state.get("armor") or 0) or 0
  if armor > 0 then
    local cfgA = go:GetComponent("GameConfig")
    local share = if src == "npc" then (if cfgA then cfgA.num("armorMeleeShare") else 0.3) else (if cfgA then cfgA.num("armorBulletShare") else 0.75)
    local absorbed = math.min(armor, dmg * share)
    -- the hit wears the worn vest down (Equipment keeps the armor bar in step; at 0 the vest is gone)
    if not state.get("test.god") then
      local eqV = go:GetComponent("Equipment")
      if eqV and eqV.isWorn("vest") then eqV.wear("vest", absorbed) else state.set("armor", armor - absorbed) end
    end
    dmg = dmg - absorbed
    if absorbed >= dmg then bleeds = false end
    if armor - absorbed <= 0 and hud then hud.showSubtitle(L("armor.gone"), 3) end
  end
  -- ex-Navy SEAL: blocks and rolls with blows from fists and clubs; bullets are another matter
  if src == "npc" then
    local cfg = go:GetComponent("GameConfig")
    dmg = dmg * (if cfg then cfg.num("sealMeleeTaken") else 0.6)
    if bleeds and math.random() < cfgNum("sealBleedBlockChance") then bleeds = false end
  end
  setHp(hp() - dmg)
  if bleeds then bleeding = true end
  if woundAt < 0 then woundAt = tm.getElapsedMinutes() end
  if hud then hud.showSubtitle(L("cb.hit"), 0.8) end
  if hp() <= 0 then
    dead = true
    local pl = player()
    local pc = pl and pl:GetComponent("PlayerController")
    if pc then pc.setLocked(true) end
    if ending then ending.show("dead_combat") end
  end
end
function enemyShot(from, dmg)
  lastShotT = Time.time; lastShotP = Vector3(from.x, from.y, from.z)
  local pl = player()
  if not pl then return end
  local pc = pl:GetComponent("PlayerController")
  local chance = cfgNum("enemyHitChance")
  if pc and pc.isCrouched() then
    -- cover: something solid close to Aaron on the line of fire
    local p = pl.transform.position + Vector3(0, 0.8, 0)
    local d = from - p
    local hit = Physics.Raycast(p, d.normalized, 1.6)
    if hit and hit.collider then chance = chance * cfgNum("coverHitFactor") end
  end
  if math.random() < chance then hurtAaron(dmg, math.random() < cfgNum("enemyShotBleedChance"), "gun") end
end
function isDead() return dead end
-- spawn a hostile at a position (outings, sieges, a fight at the biker bar)
function spawnEnemy(kind, pos, hp, label)
  if not self.enemyPrefab then return nil end
  local o = go.Instantiate(self.enemyPrefab)
  o.transform.position = pos
  local lo = o:GetComponent("Looter")
  if lo then lo.kind = kind; lo.hp = hp or 60; lo.label = label or "Pillard" end
  local lb = o.transform:Find("Label")
  local wt = lb and lb.gameObject:GetComponent("WorldText")
  if wt then wt.text = label or L("cb.looter") end
  return o
end
function spawnAt(kind, x, y, z, hp, label) local o = spawnEnemy(kind, Vector3(x, y, z), hp, label); return o ~= nil end
-- an NPC fighter of a faction, hostile to Aaron or not (outing clashes)
function spawnSiege(kind, x, y, z, hp, label, faction, holdPos, targetsPlayer)
  local o = spawnFaction(kind, x, y, z, hp, label, faction, false)
  local lo = o and o:GetComponent("Looter")
  if lo then lo.holdPos = holdPos; lo.targetsPlayer = targetsPlayer; lo.sight = if holdPos then 22 else 60 end
  return o
end
function spawnFaction(kind, x, y, z, hp, label, faction, hostile)
  local o = spawnEnemy(kind, Vector3(x, y, z), hp, label)
  local lo = o and o:GetComponent("Looter")
  if lo then lo.faction = faction; lo.hostile = hostile end
  return o
end
local ravensCalled = false
bikerBarFight = function(p)
  -- a fight at the Iron Ravens' bar brings out the armed club
  if ravensCalled or SceneManager.GetActiveScene().name ~= "Scene" then return end
  if (p - Vector3(-80, 0, 15.25)).magnitude > 16 then return end
  ravensCalled = true
  local cm = go:GetComponent("ClueManager")
  if cm then cm.setFlag("bikers_burned") end
  for i = 1, 3 do spawnEnemy("pistol", Vector3(-76 + i * 1.5, 0.16, 5), 120, "Iron Raven") end
  if hud then hud.showSubtitle(L("cb.ravens"), 3) end
end
function getWeapon() return current end

function update()
  local dt = Time.deltaTime
  if dt <= 0 or not state then return end
  local scene = SceneManager.GetActiveScene().name
  if scene == "MainMenu" or scene == "Shelter" then
    if hudT then hudT.gameObject:SetActive(false) end
    -- in the shelter the group dresses and cleans Aaron's wounds
    if scene == "Shelter" then bleeding = false; infected = false; woundAt = -1 end
    return
  end
  cd = math.max(0, cd - dt)
  if reloadT > 0 then
    reloadT -= dt
    if reloadT <= 0 then
      local spec = W[current]
      local n = math.min(spec.mag - loaded(current), reserve())
      state.set("mag." .. current, loaded(current) + n); state.set("ammo.reserve", reserve() - n)
    end
  end
  local busy = (lp ~= nil and lp.isOpen ~= nil and lp.isOpen()) or (iv ~= nil and iv.isOpen ~= nil and iv.isOpen()) or (phone ~= nil and phone.isShown ~= nil and phone.isShown()) or (pause ~= nil and pause.isPaused ~= nil and pause.isPaused())
  if not busy and not dead then
    if Input.GetKeyDown("1") then current = "fists" end
    if Input.GetKeyDown("2") then current = if owned("knife") then (if current == "knife" and owned("crowbar") then "crowbar" else "knife") elseif owned("crowbar") then "crowbar" else current end
    if Input.GetKeyDown("3") then current = if owned("pistol") then (if current == "pistol" and owned("shotgun") then "shotgun" else "pistol") elseif owned("shotgun") then "shotgun" else current end
    if Input.GetMouseButtonDown(0) then attack(current) end
    if Input.GetKeyDown("v") then attack("kick") end
  -- B: put the bulletproof vest on or take it off (torso slot; the armor bar is the vest's condition)
  if Input.GetKeyDown("b") then toggleVest() end
    if Input.GetKeyDown("r") then reload() end
    -- test mode only: F10 spawns two looters near Aaron to try the combat
    local tmode = go:GetComponent("TestMode")
    if tmode and tmode.isOn ~= nil and tmode.isOn() and Input.GetKeyDown("F10") then local pl = player(); if pl then local p = pl.transform.position; spawnEnemy("melee", p + Vector3(8, 0, 4), 60); spawnEnemy("pistol", p + Vector3(-8, 0, 6), 50) end end
    if Input.GetKeyDown("x") then
      if inv.remove("aaron", "first_aid", 1) then bleeding = false; woundAt = -1; infected = false; setHp(hp() + 10); if hud then hud.showSubtitle(L("cb.bandaged"), 2) end
      elseif inv.remove("aaron", "alcohol", 1) then woundAt = -1; infected = false; if hud then hud.showSubtitle(L("cb.disinfected"), 2) end end
    end
  end
  -- wounds over time
  if bleeding then setHp(hp() - 0.5 * dt) end
  if woundAt >= 0 and not infected and tm.getElapsedMinutes() - woundAt > 12 * 60 then infected = true; if hud then hud.showSubtitle(L("cb.infected"), 3) end end
  if infected then setHp(hp() - dt * 0.05) end
  if not dead and hp() <= 0 then hurtAaron(0, false, "wound") end
  timer -= dt
  if timer <= 0 and hudT then
    timer = 0.2
    hudT.gameObject:SetActive(true)
    local spec = W[current]
    local s = L("cb.w." .. current)
    if not spec.melee then s = s .. string.format("  %d/%d  (+%d)", loaded(current), spec.mag, reserve() + inv.count("aaron", "ammo") * 50) end
    if reloadT > 0 then s = s .. "  · " .. L("cb.reloading") end
    if bleeding then s = s .. "\n" .. L("cb.bleeding") elseif infected then s = s .. "\n" .. L("cb.infectedShort") end
    hudT.text = s
  end
end
