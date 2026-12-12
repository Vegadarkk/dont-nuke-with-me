-- PoliceForce: hitting or shooting at a police officer turns the patrol into a real fight.
-- Wanted level: 1 = shots fired near police (arrest on sight), 2 = an officer attacked (arrest =
-- held through the strike), 3 = an officer killed. Attacking costs karma and standing with the
-- survivor community; officers fight back, call backup, and subdue Aaron when he is down
-- rather than kill him. Level 1 fades after a day out of sight; 2 and 3 only end with an arrest.
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Persuasion, police & arrest
-- Inputs (inspector properties): none
-- API (functions other scripts call): getWanted, noteSeen, arrestNow
-- Events / hooks: onAaronAttack
-- Talks to: ClueManager, Combat, CrowdPersuasion, EndingUI, FactionManager, Hud, KarmaManager, Localization,
--   Looter, PersuasionManager, SessionState, TimeManager
-- Config keys read: none
-- Session keys (SessionState): health, police.assaulted, police.custody, police.killed, police.wanted
-- ──────────────────────────────────────────────────
local state, karma, fm, combat, pers, hud, loc, tm, cp, cm
local copsSpawned = {}     -- police enemies in the fight
local backupT = 0
local lastSeenMin = 0
local function L(k) return if loc then loc.t(k) else k end
function start()
  state = go:GetComponent("SessionState"); karma = go:GetComponent("KarmaManager"); fm = go:GetComponent("FactionManager")
  combat = go:GetComponent("Combat"); pers = go:GetComponent("PersuasionManager"); loc = go:GetComponent("Localization")
  tm = go:GetComponent("TimeManager"); cm = go:GetComponent("ClueManager")
  local h = go.transform:Find("Session UI/HUD")
  hud = h and h.gameObject:GetComponent("Hud")
end
function getWanted() return tonumber(state and state.get("police.wanted") or 0) or 0 end
local function setWanted(n, why)
  local before = getWanted()
  if n <= before then return end
  state.set("police.wanted", n)
  lastSeenMin = tm.getElapsedMinutes()
  if hud then hud.showToast(string.format(L("pol.wanted"), string.rep("*", n)) .. "  " .. L("pol.why." .. why)) end
end
-- another system reports a crime seen by the police (a stolen car): raises the wanted level
function reportCrime(n, why) setWanted(n, why) end
local function crowd()
  if cp and go.IsAlive(cp.gameObject) then return cp end
  local o = go.Find("Game Managers")
  cp = o and o:GetComponent("CrowdPersuasion")
  return cp
end
local function spawnCop(pos)
  local o = combat.spawnFaction("pistol", pos.x, pos.y, pos.z, 100, L("cp.police"), "police", true)
  local lo = o and o:GetComponent("Looter")
  if lo then lo.targetsPlayer = true; lo.sight = 40 end
  if o then table.insert(copsSpawned, o) end
  return o
end
-- called by Combat on every attack: did it hit, or happen next to, a patrol officer?
function onAaronAttack(p, dir, range, melee, dmg, loud)
  if SceneManager.GetActiveScene().name ~= "Scene" then return end
  local c = crowd()
  if not c then return end
  local hitIdx = nil
  for i = 1, c.policeCount() do
    local o = c.policeObject(i)
    if o then
      local d = o.transform.position - p
      d = Vector3(d.x, 0, d.z)
      local dist = d.magnitude
      local facing = if dist > 0.01 then (d.x * dir.x + d.z * dir.z) / dist else 1
      if dist < range and (dist < 0.8 or facing > (if melee then 0.4 else 0.97)) then hitIdx = i; break end
      if loud and dist < 25 then setWanted(1, "shots") end
    end
  end
  if hitIdx then
    local o = c.policeObject(hitIdx)
    local pos = o.transform.position
    c.removePolice(hitIdx)
    local cop = spawnCop(pos)
    local lo = cop and cop:GetComponent("Looter")
    if lo then lo.takeHit(dmg, true, true) end
    setWanted(2, "assault")
    if not state.get("police.assaulted") then
      state.set("police.assaulted", true)
      if karma then karma.AddKarma(-15, "assaulted a police officer", false) end
      if fm then fm.add("community", -15, true) end
    end
  end
end
function update()
  if not state then return end
  local w = getWanted()
  if w <= 0 then return end
  if SceneManager.GetActiveScene().name ~= "Scene" then return end
  local p = go.Find("Player")
  if not p then return end
  local dt = Time.deltaTime
  -- officers killed: the heaviest mark
  for i = #copsSpawned, 1, -1 do
    local o = copsSpawned[i]
    local lo = o and go.IsAlive(o) and o:GetComponent("Looter")
    if not lo then table.remove(copsSpawned, i)
    elseif lo.isDead() then
      table.remove(copsSpawned, i)
      state.set("police.killed", (tonumber(state.get("police.killed") or 0) or 0) + 1)
      if cm then cm.setFlag("cop_killer") end
      if karma then karma.AddKarma(-30, "killed a police officer", false) end
      if fm then fm.add("community", -30, true) end
      setWanted(3, "killed")
    elseif (o.transform.position - p.transform.position).magnitude < 30 then lastSeenMin = tm.getElapsedMinutes() end
  end
  -- backup: while wanted 2+, more officers arrive (up to three in the fight)
  if w >= 2 then
    backupT -= dt
    if backupT <= 0 then
      backupT = if w >= 3 then 25 else 45
      if #copsSpawned < 3 then
        local a = math.random() * 6.28
        local q = p.transform.position + Vector3(math.cos(a) * 22, 0, math.sin(a) * 22)
        spawnCop(Vector3(q.x, 0.16, q.z))
        if hud then hud.showSubtitle(L("pol.backup"), 2.5) end
      end
    end
  end
  -- down but alive with police close: subdued and arrested rather than killed
  local hp = tonumber(state.get("health") or 100) or 100
  if hp > 0 and hp < 25 and #copsSpawned > 0 then
    for _, o in ipairs(copsSpawned) do
      if (o.transform.position - p.transform.position).magnitude < 20 then arrestNow(); return end
    end
  end
  -- level 1 fades after a day without being seen by the police
  if w == 1 and tm.getElapsedMinutes() - lastSeenMin > 1440 then state.set("police.wanted", 0); if hud then hud.showToast(L("pol.cleared")) end end
end
function noteSeen() lastSeenMin = tm.getElapsedMinutes() end
-- an arrest while wanted: level 2+ keeps Aaron in custody through the strike
function arrestNow()
  for _, o in ipairs(copsSpawned) do if go.IsAlive(o) then o:Destroy() end end
  copsSpawned = {}
  local w = getWanted()
  state.set("police.wanted", 0)
  local c = crowd()
  if w >= 2 then
    if pers then pers.onArrested(); pers.onArrested() end
    local s = go.transform:Find("Session UI/HUD/PanelController")
    local e = s and s.gameObject:GetComponent("EndingUI")
    state.set("police.custody", true)
    if e then e.show("custody") end
  elseif c then c.forceArrest() end
end
