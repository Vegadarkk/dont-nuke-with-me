-- LooterJobs: on the looter path, the looter boss waits near the airlock on every outing (J to
-- talk). Jobs: guide a raid on a survivor stash (his crew follows Aaron there and fights the
-- defenders; Aaron gets a share), or sell information on other survivors' shelters and caches
-- (paid at once; betraying people he knows costs more karma and is remembered). E to talk.
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Outings, looter jobs & sieges
-- Inputs (inspector properties): none
-- API (functions other scripts call): hasBoss, raidState, doRaid, giveInfo
-- Events / hooks: none
-- Talks to: ClueManager, Combat, FactionManager, Hud, Inventory, KarmaManager, ListPanel, Localization,
--   Looter, SessionState
-- Config keys read: none
-- Session keys (SessionState): lj.given.
-- ──────────────────────────────────────────────────
local INFO = {
  { id = "ray", betray = true, reward = { "canned_case:2", "ammo:1" } },
  { id = "hospital", betray = true, reward = { "painkillers:4", "first_aid:1" } },
  { id = "neighbors", betray = false, reward = { "canned_case:1", "water_jug:1" } },
  { id = "kearny", betray = false, reward = { "gasoline:1", "ammo:1" } },
}
local fm, cm, karma, inv, state, combat, hud, loc, lp
local boss, player
local nearBoss = false
local raid = nil       -- { spot, defenders, crew, t, done }
local hintT = 0

local function L(k) return if loc then loc.t(k) else k end
local function alive(o)
  if not (o and go.IsAlive(o) and o.activeInHierarchy) then return nil end
  local lo = o:GetComponent("Looter")
  if lo and not lo.isDead() then return lo end
  return nil
end

function start()
  local s = go.Find("GameSession_Live")
  if not s then return end
  fm = s:GetComponent("FactionManager"); cm = s:GetComponent("ClueManager"); karma = s:GetComponent("KarmaManager")
  inv = s:GetComponent("Inventory"); state = s:GetComponent("SessionState"); combat = s:GetComponent("Combat"); loc = s:GetComponent("Localization")
  local h = s.transform:Find("Session UI/HUD")
  hud = h and h.gameObject:GetComponent("Hud")
  local pc = h and h:Find("PanelController")
  lp = pc and pc.gameObject:GetComponent("ListPanel")
  if not (fm and fm.isLooterPath()) then return end
  local a = go.transform.parent:Find("Airlock")
  local p = (a and a.position or Vector3(0, 0, 0)) + Vector3(4, 0, 3)
  boss = combat.spawnSiege("pistol", p.x, p.y, p.z, 120, L("fac.recruiter"), "looters", true, false)
end

local function rows()
  local list = {}
  if not raid then table.insert(list, { kind = "raid" }) end
  for _, i in ipairs(INFO) do if not state.get("lj.given." .. i.id) then table.insert(list, { kind = "info", info = i }) end end
  return list
end
local function refresh()
  local list = rows()
  lp.setSubtitle(L("lj.sub"))
  for i, r in ipairs(list) do lp.setRow(i, if r.kind == "raid" then L("lj.raid") else L("lj.info." .. r.info.id), if r.kind == "info" and r.info.betray then L("lj.betray") else "") end
  lp.hideRowsFrom(#list + 1)
  lp.setInfo(L("lj.intro"))
  lp.setButton(1, L("lj.do")); lp.setButton(2, ""); lp.setButton(3, ""); lp.setButton(4, L("talk.leave"))
end

local function give(items) for _, e in ipairs(items) do local id, n = string.match(e, "([^:]+):(%d+)"); inv.add("aaron", id, tonumber(n)) end end

local function startRaid()
  -- the stash: the loot spot farthest from the airlock, held by two armed survivors
  local spots = go.transform.parent:Find("Loot Spots")
  local a = go.transform.parent:Find("Airlock").position
  local best, bestD = nil, -1
  for i = 0, spots.childCount - 1 do local t = spots:GetChild(i); local d = (t.position - a).magnitude; if d > bestD then best, bestD = t, d end end
  local sp = best.position
  raid = { spot = best, defenders = {}, crew = {}, done = false }
  for i = 1, 2 do table.insert(raid.defenders, combat.spawnSiege(if i == 1 then "pistol" else "melee", sp.x + i, sp.y, sp.z + 1.5, 70, L("lj.defender"), "community", true, false)) end
  local p = player.transform.position
  for i = 1, 3 do
    local o = combat.spawnFaction(if i == 2 then "pistol" else "melee", p.x - 1.5 + i, p.y, p.z - 1.5, 60, L("cb.looter"), "looters", false)
    local lo = o and o:GetComponent("Looter")
    if lo then lo.followPlayer = true; lo.sight = 14 end
    table.insert(raid.crew, o)
  end
  if hud then hud.showSubtitle(L("lj.raidGo"), 4) end
end

local function raidTick(dt)
  if not raid or raid.done then return end
  local up = 0
  for _, d in ipairs(raid.defenders) do if alive(d) then up += 1 end end
  local crew = 0
  for _, c in ipairs(raid.crew) do if alive(c) then crew += 1 end end
  hintT -= dt
  if hintT <= 0 and hud and up > 0 then
    hintT = 6
    hud.showToast(string.format(L("lj.guide"), math.floor((raid.spot.position - player.transform.position).magnitude)))
  end
  if up == 0 then
    raid.done = true
    give({ "canned_case:2", "water_jug:1", "ammo:1" })
    fm.add("looters", 15); fm.add("community", -15, true)
    if karma then karma.AddKarma(-8, "guided a looter raid", false) end
    if hud then hud.showSubtitle(L("lj.raidOk"), 4) end
    for _, c in ipairs(raid.crew) do local lo = alive(c); if lo then lo.followPlayer = false end end
  elseif crew == 0 then
    raid.done = true
    fm.add("looters", -5, true)
    if hud then hud.showSubtitle(L("lj.raidFail"), 4) end
  end
end

function hasBoss() return boss ~= nil end
function raidState() if not raid then return "none" end; return if raid.done then "done" else "on" end
function doRaid() if not raid then startRaid() end end
function giveInfo(id)
  for _, i in ipairs(INFO) do
    if i.id == id and not state.get("lj.given." .. id) then
      state.set("lj.given." .. id, true)
      give(i.reward)
      fm.helpLooters(10)
      if i.betray then if karma then karma.AddKarma(-10, "sold out people he knows", false) end; cm.setFlag("betrayed_" .. id) end
      if hud then hud.showSubtitle(L("lj.infoGiven." .. id), 4) end
    end
  end
end

function update()
  if not boss then return end
  if not go.IsAlive(player) then player = go.Find("Player"); if not player then return end end
  raidTick(Time.deltaTime)
  if lp and lp.isOpen() and lp.getOwner() == "ljobs" then
    local e = lp.consumeEvent()
    if e == "btn:4" then lp.close()
    elseif e == "btn:1" or string.sub(e, 1, 4) == "row:" then
      local list = rows()
      local sel = if string.sub(e, 1, 4) == "row:" then tonumber(string.sub(e, 5)) or 1 else lp.getSelected()
      lp.setSelected(sel)
      if e == "btn:1" then
        local r = list[sel]
        if r and r.kind == "raid" then lp.close(); startRaid()
        elseif r then giveInfo(r.info.id); refresh() end
      end
    end
    return
  end
  local d = (boss.transform.position - player.transform.position).magnitude
  local n = d < 2.5
  if n ~= nearBoss then nearBoss = n; if hud then if n then hud.showPrompt(L("lj.prompt")) else hud.hidePrompt() end end end
  if n and Input.GetKeyDown("e") and lp then lp.open("ljobs", L("fac.recruiter")); refresh() end
end
