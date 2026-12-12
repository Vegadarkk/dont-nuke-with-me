-- SiegeDirector: looters attack the shelter in real time. Prep: assign the group's defenders to
-- the three posts (door, loophole, roof), then start. Waves come from the edges; armed traps
-- spring on whoever steps on them (the barricade slows them), allied Iron Ravens fight beside
-- the group. N negotiates (hand over food) before the first shot. Attackers at the door wear it
-- down; if it breaks the shelter is plundered. Results go back to the shelter simulation.
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Outings, looter jobs & sieges
-- Inputs (inspector properties): doorHp (Float), breachRate (Float)
-- API (functions other scripts call): saveState, getPhase, getDoor, getResult, assignPost, beginNow,
--   negotiate, attackerCount
-- Events / hooks: none
-- Talks to: ClueManager, Combat, FactionManager, Hud, KarmaManager, ListPanel, Localization, Looter,
--   SceneLoader, SessionState
-- Config keys read: none
-- Session keys (SessionState): load.shelter.siege, siege.deaths, siege.defenders, siege.fledKilled,
--   siege.raid, siege.result, siege.resume, siege.size, siege.sprung, siege.traps, siege.waves, trap.spot.
-- ──────────────────────────────────────────────────
properties = {
  doorHp = { type = Float, default = 100 },
  breachRate = { type = Float, default = 1.5 },     -- door damage per second per attacker at the door
}
local POSTS = { "door", "loophole", "roof" }
local TRAPDMG = { spike_pit = 60, nail_board = 35, spring_pole = 45 }
-- where each trap goes by default (Placement Spots 1..6); the shelter screen lets the player choose
local DEFAULT_SPOT = { nail_board = 1, spike_pit = 2, spring_pole = 3, can_alarm = 6, barricade = 1 }
local LINES = { can_alarm = true, barricade = true }   -- stretched across the approach: only the depth changes
local state, combat, hud, loc, lp, fm, cm, karma
local defenders = {}       -- { name, health, armed }
local assign = { 0, 0, 0 } -- defender index per post (0 = nobody)
local phase = "prep"       -- prep, fight, over
local waves, size, raid = 1, 3, false
local waveN, waveT = 0, 0
local attackers = {}
local spawned = {}         -- defender objects by name
local armed = {}           -- trap id -> transform
local slowed = {}
local shotFired = false
local door = 100
local result = ""
local overT = 0
local root
local resumeNow = false   -- set by a save-and-quit resume: the fight restarts on the first update

local function L(k) return if loc then loc.t(k) else k end
local function postPos(i) return root:Find("Posts/Post " .. POSTS[i]).position end

local function refresh()
  lp.setSubtitle(string.format(L("sg.prepSub"), waves, size))
  for i, p in ipairs(POSTS) do
    local d = defenders[assign[i]]
    lp.setRow(i, L("sg.post." .. p), if d then d.name .. (if d.armed then "  · " .. L("sg.armed") else "") else L("sg.nobody"))
  end
  lp.hideRowsFrom(4)
  lp.setInfo(L("sg.prepInfo"))
  lp.setButton(1, L("sg.start")); lp.setButton(2, L("sg.negotiate")); lp.setButton(3, ""); lp.setButton(4, "")
end

function start()
  local s = go.Find("GameSession_Live")
  if not s then return end
  state = s:GetComponent("SessionState"); combat = s:GetComponent("Combat"); loc = s:GetComponent("Localization")
  fm = s:GetComponent("FactionManager"); cm = s:GetComponent("ClueManager"); karma = s:GetComponent("KarmaManager")
  local h = s.transform:Find("Session UI/HUD")
  hud = h and h.gameObject:GetComponent("Hud")
  local pc = h and h:Find("PanelController")
  lp = pc and pc.gameObject:GetComponent("ListPanel")
  root = go.transform.parent
  door = self.doorHp
  waves = tonumber(state.get("siege.waves") or 2) or 2
  size = tonumber(state.get("siege.size") or 3) or 3
  raid = state.get("siege.raid") == true
  for e in string.gmatch(state.get("siege.defenders") or "Claire:90:1,Devon:80:0", "[^,]+") do
    local n, hp, a = string.match(e, "([^:]+):(%d+):(%d)")
    -- optional 4th field: armor points of a vest given to that companion in the shelter
    if n then table.insert(defenders, { name = n, health = tonumber(hp), armed = a == "1", vest = tonumber(string.match(e, "^[^:]+:%d+:%d:(%d+)") or 0) or 0 }) end
  end
  for i = 1, 3 do assign[i] = if defenders[i] then i else 0 end
  -- armed traps are laid out; the others are hidden
  local trapList = state.get("siege.traps") or ""
  local tr = root:Find("Trap Spots")
  for i = 0, tr.childCount - 1 do
    local t = tr:GetChild(i)
    local on = string.find("," .. trapList .. ",", "," .. t.name .. ",", 1, true) ~= nil
    t.gameObject:SetActive(on)
    local si = tonumber(state.get("trap.spot." .. t.name) or DEFAULT_SPOT[t.name] or 1) or 1
    local spot = root:Find("Placement Spots/Spot " .. si)
    if spot then local sp = spot.position; t.position = if LINES[t.name] then Vector3(0, t.position.y, sp.z + (if t.name == "barricade" then -1.6 else 0)) else Vector3(sp.x, t.position.y, sp.z) end
    if on then armed[t.name] = t end
  end
  -- back from a save-and-quit in the middle of the fight: same door, wounds and posts, from the
  -- start of the wave that was running
  local rs = state.get("siege.resume")
  if rs then
    state.set("siege.resume", nil)
    local d0, w0, a1, a2, a3 = string.match(rs, "([%d%.]+)|(%d+)|(%d+)|(%d+)|(%d+)")
    door = tonumber(d0) or door
    waveN = math.max(0, (tonumber(w0) or 1) - 1)
    assign = { tonumber(a1) or 0, tonumber(a2) or 0, tonumber(a3) or 0 }
    resumeNow = true
    if hud then hud.showSubtitle(L("sg.resumed"), 3) end
    return
  end
  if lp then lp.open("siege", L("sg.title")); refresh() end
end
function saveState()
  if phase ~= "fight" then return end
  -- the wave still running is fought again from its start
  local nextWave = if attackerCount() > 0 then waveN else waveN + 1
  state.set("siege.resume", string.format("%.1f|%d|%d|%d|%d", door, math.max(1, nextWave), assign[1], assign[2], assign[3]))
  local list = {}
  for _, d in ipairs(defenders) do
    local o = spawned[d.name]; local lo = o and go.IsAlive(o) and o:GetComponent("Looter")
    local hp = d.health
    if lo then hp = if lo.isDead() then 0 else math.floor(lo.getHealth()) end
    if hp > 0 then table.insert(list, string.format("%s:%d:%d:%d", d.name, hp, if d.armed then 1 else 0, math.floor(if lo then lo.getArmor() else (d.vest or 0)))) end
  end
  state.set("siege.defenders", table.concat(list, ","))
  local traps = {}
  for tid, t in pairs(armed) do if t.gameObject.activeSelf then table.insert(traps, tid) end end
  state.set("siege.traps", table.concat(traps, ","))
end

local function begin()
  phase = "fight"
  lp.close()
  for i = 1, 3 do
    local d = defenders[assign[i]]
    if d then local p = postPos(i); spawned[d.name] = combat.spawnSiege(if d.armed then "pistol" else "melee", p.x, p.y, p.z, d.health, d.name, "shelter", true, false)
      local lo = spawned[d.name] and spawned[d.name]:GetComponent("Looter")
      if lo and (d.vest or 0) > 0 then lo.setArmor(d.vest) end
    end
  end
  -- allied Iron Ravens ride in to help
  if cm and cm.getFlag("bikers_allies") then
    for i = 1, 2 do local p = postPos(1); combat.spawnSiege("pistol", p.x - 2 + i * 1.3, p.y, p.z - 2, 110, "Iron Raven", "bikers", false, false) end
    if hud then hud.showSubtitle(L("sg.bikers"), 3) end
  end
  waveT = 2
end

local function finish(r)
  if phase == "over" then return end
  phase = "over"; result = r; overT = 4
  local dead, sprung, fled = {}, {}, 0
  for _, d in ipairs(defenders) do local o = spawned[d.name]; local lo = o and o:GetComponent("Looter"); if lo and lo.isDead() then table.insert(dead, d.name) end end
  for id, t in pairs(armed) do if not t.gameObject.activeSelf then table.insert(sprung, id) end end
  for _, a in ipairs(attackers) do local lo = a:GetComponent("Looter"); if lo and lo.wasKilledFleeing() then fled += 1 end end
  state.set("siege.result", r); state.set("siege.deaths", table.concat(dead, ",")); state.set("siege.sprung", table.concat(sprung, ",")); state.set("siege.fledKilled", fled)
  if hud then hud.showSubtitle(L("sg.end." .. r), 4) end
end

function getPhase() return phase end
function getDoor() return door end
function getResult() return result end
function assignPost(i, idx) assign[i] = idx end
-- tests: a vest on a defender before the fight, then its armor / health and a direct hit
function debugVest(name, pts) for _, d in ipairs(defenders) do if d.name == name then d.vest = pts end end end
function defenderArmor(name) local o = spawned[name]; local lo = o and o:GetComponent("Looter"); return if lo then lo.getArmor() else -1 end
function defenderHealth(name) local o = spawned[name]; local lo = o and o:GetComponent("Looter"); return if lo then lo.getHealth() else -1 end
function defenderHit(name, dmg) local o = spawned[name]; local lo = o and o:GetComponent("Looter"); if lo then lo.takeHit(dmg, false, false) end; return defenderHealth(name) end
function beginNow() begin() end
function negotiate() if not shotFired and phase ~= "over" then if lp and lp.isOpen() then lp.close() end; finish("tribute") end end
function attackerCount() local n = 0; for _, a in ipairs(attackers) do local lo = a:GetComponent("Looter"); if lo and not lo.isDead() and a.activeInHierarchy then n += 1 end end; return n end

function update()
  if resumeNow and root then resumeNow = false; begin() end
  if not state then return end
  if phase == "prep" then
    local e = lp and lp.consumeEvent() or ""
    if string.sub(e, 1, 4) == "row:" then
      local i = tonumber(string.sub(e, 5)) or 1
      assign[i] = (assign[i] + 1) % (#defenders + 1)
      for j = 1, 3 do if j ~= i and assign[j] == assign[i] and assign[i] ~= 0 then assign[j] = 0 end end
      refresh()
    elseif e == "btn:1" then begin()
    elseif e == "btn:2" then negotiate() end
    return
  end
  if phase == "over" then
    overT -= Time.deltaTime
    if overT <= 0 then
      overT = 999
      state.set("load.shelter.siege", true)
      local loader = go.Find("GameSession_Live"):GetComponent("SceneLoader")
      if loader then loader.load("Shelter") end
    end
    return
  end
  local dt = Time.deltaTime
  -- waves
  waveT -= dt
  if waveN < waves and waveT <= 0 and attackerCount() == 0 then
    waveN += 1
    waveT = 4
    local sp = root:Find("Spawn Points")
    for i = 1, size + (waveN - 1) do
      local s = sp:GetChild(math.random(0, sp.childCount - 1)).position
      local kind = if raid or math.random() < 0.35 then "pistol" else "melee"
      local o = combat.spawnSiege(kind, s.x + math.random() * 3, s.y, s.z, if raid then 90 else 55, if raid then "Iron Raven" else L("cb.looter"), "looters", false, true)
      if o then
        table.insert(attackers, o)
        local lo = o:GetComponent("Looter")
        local dp = root:Find("Shelter Door").position
        if lo then lo.hasGoal = true; lo.goalX = dp.x; lo.goalZ = dp.z - 1.5 end
      end
    end
    if hud then hud.showSubtitle(if waveN == 1 then L("sg.wave1") else string.format(L("sg.waveN"), waveN), 3) end
  end
  if Input.GetKeyDown("n") then negotiate(); return end
  -- traps, barricade, door
  local doorPos = root:Find("Shelter Door").position
  local atDoor = 0
  for _, a in ipairs(attackers) do
    local lo = a:GetComponent("Looter")
    if lo and not lo.isDead() and a.activeInHierarchy then
      local p = a.transform.position
      if lo.wasHitByPlayer() then shotFired = true end
      for id, t in pairs(armed) do
        local near = if id == "can_alarm" then math.abs(p.z - t.position.z) < 0.8 and math.abs(p.x - t.position.x) < 16 else (t.position - p).magnitude < 1.8
        if t.gameObject.activeSelf and id ~= "barricade" and near then
          if id == "can_alarm" then if hud then hud.showSubtitle(L("sg.alarm"), 2) end
          else lo.takeHit(TRAPDMG[id] or 30, true, false) end
          t.gameObject:SetActive(false)
        end
      end
      local bar = armed["barricade"]
      if bar and bar.gameObject.activeSelf and math.abs(p.z - bar.position.z) < 0.8 and not slowed[a] then slowed[a] = true; lo.speed = lo.speed * 0.45 end
      if (p - doorPos).magnitude < 2.6 then atDoor += 1 end
    end
  end
  door -= atDoor * self.breachRate * dt
  if door <= 0 then finish("breached"); return end
  if combat and combat.isDead() then finish("breached"); return end
  if waveN >= waves and attackerCount() == 0 then finish("repelled") end
end
