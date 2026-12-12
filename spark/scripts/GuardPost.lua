-- GuardPost: a fixed post held by two or more guards (Looter NPCs with posted = true). They never stand like
-- statues: they look around, smoke, drink, check weapons, hold multi-line conversations (BarkLines exchanges;
-- some carry a clue Aaron gets by overhearing the whole talk within 14 m unseen) and one now and then walks off
-- to relieve himself for ~25 s (a stealth opening). Attention: chatting = short sight (x0.6) and narrow cone
-- (60 deg); alone = long sight (x1.25), wide cone (150 deg); normal = x1, 120 deg.
-- Inputs: faction, count, kind, label, hp, yaw, hostile, hostileAfterStrike, onlyAfterStrike, spacing.
-- API: guardCount(), phase(), talkCount(), cluesGiven()
-- Talks to: Combat (spawnFaction), Looter (posted guards), Barks/BarkLines, ClueManager, Hud, TimeManager.
properties = {
  faction = { type = String, default = "bikers" },
  count = { type = Int, default = 2 },
  kind = { type = String, default = "pistol" },
  label = { type = String, default = "Iron Raven" },
  hp = { type = Float, default = 90 },
  yaw = { type = Float, default = 180 },
  hostile = { type = Bool, default = false },
  hostileAfterStrike = { type = Bool, default = false },
  onlyAfterStrike = { type = Bool, default = false },
  spacing = { type = Float, default = 1.6 },
}
local guards = {}
local spawned, struck = false, false
local phase_ = "idle"
local t = 6
local ex, line, lineT, heardAll = 0, 1, 0, true
local awayG, awayT = nil, 0
local talks, clues = 0, 0
local given = {}
local session, combat, barks, lines, tm, player
local function refs()
  if not session then session = go.Find("GameSession_Live") end
  if session then
    combat = combat or session:GetComponent("Combat")
    barks = barks or session:GetComponent("Barks")
    lines = lines or session:GetComponent("BarkLines")
    tm = tm or session:GetComponent("TimeManager")
  end
  if not go.IsAlive(player) then player = go.Find("Player") end
end
function guardCount() local n = 0; for _, g in ipairs(guards) do if go.IsAlive(g.o) and not g.lo.isDead() then n += 1 end end; return n end
function phase() return phase_ end
function talkCount() return talks end
function cluesGiven() return clues end
local function spawn()
  local p = go.transform.position
  local right = Vector3(math.cos(math.rad(self.yaw)), 0, -math.sin(math.rad(self.yaw)))
  for i = 1, self.count do
    local off = (i - (self.count + 1) / 2) * self.spacing
    local q = p + right * off
    local o = combat.spawnFaction(self.kind, q.x, q.y, q.z, self.hp, self.label, self.faction, self.hostile or (self.hostileAfterStrike and struck))
    if o then
      local lo = o:GetComponent("Looter")
      lo.posted = true
      -- partners face half toward each other
      o.transform:SetEulerAngles(0, self.yaw + (if off < 0 then 35 elseif off > 0 then -35 else 0), 0)
      table.insert(guards, { o = o, lo = lo })
    end
  end
  spawned = true
end
local function calmGuards()
  local list = {}
  for _, g in ipairs(guards) do if go.IsAlive(g.o) and g.o.activeInHierarchy and not g.lo.isDead() and g.lo.isCalm() then table.insert(list, g) end end
  return list
end
local function attention(list, mul, cone) for _, g in ipairs(list) do g.lo.setAttention(mul, cone) end end
local function lang() return if barks then barks.lang() else "fr" end
local accT, plrGP = 0, nil
function update()
  -- 10 Hz near Aaron, 1 Hz beyond 60 m (a slow routine; no per-frame work)
  accT += Time.deltaTime
  if not go.IsAlive(plrGP) then plrGP = go.Find("Player") end
  local far = plrGP ~= nil and (plrGP.transform.position - go.transform.position).magnitude > 60
  if accT < (if far then 1 else 0.1) then return end
  refs()
  if not combat or not tm then return end
  local dt = accT; accT = 0
  local nowStruck = tm.getStrikeMinutesLeft() <= 0
  if not spawned then
    struck = nowStruck
    if self.onlyAfterStrike and not struck then return end
    spawn()
    return
  end
  if nowStruck and not struck then
    struck = true
    if self.hostileAfterStrike then for _, g in ipairs(guards) do if go.IsAlive(g.o) then g.lo.setHostile(true) end end end
  end
  local calm = calmGuards()
  if #calm < guardCount() or #calm == 0 then
    -- someone is alerted or gone: the routine stops
    if awayG then awayG.lo.setAway(0, 0, false); awayG = nil end
    phase_ = "idle"; t = 8
    attention(calm, 1, 120)
    return
  end
  t -= dt
  if phase_ == "idle" then
    attention(calm, if #calm >= 2 then 1 else 1.25, if #calm >= 2 then 120 else 150)
    if t > 0 then return end
    local r = math.random()
    local n = if lines then lines.exchangeCount(self.faction) else 0
    if #calm >= 2 and n > 0 and (r < 0.55 or talks == 0) then
      ex = math.random(1, n); line = 1; lineT = 0; heardAll = true
      phase_ = "talk"; talks += 1
      attention(calm, 0.6, 60)
    elseif #calm >= 2 and r < 0.8 then
      awayG = calm[math.random(1, #calm)]
      local here = go.transform.position
      local dest = here + Vector3(math.random() * 8 - 4, 0, 0) - Vector3(math.sin(math.rad(self.yaw)), 0, math.cos(math.rad(self.yaw))) * 9
      if Navigation.isReady then local sp = Navigation.SamplePosition(dest, 4); if sp then dest = sp.position end end
      awayG.lo.setAway(dest.x, dest.z, true)
      if barks then barks.say(awayG.o, "action", "relieve", false) end
      phase_ = "away"; awayT = 22 + math.random() * 8
    else
      local g = calm[math.random(1, #calm)]
      local acts = { "smoke", "drink", "weapon" }
      if barks then barks.say(g.o, "action", acts[math.random(1, 3)], false) end
      t = 12 + math.random() * 10
    end
  elseif phase_ == "talk" then
    attention(calm, 0.6, 60)
    lineT -= dt
    if lineT > 0 then return end
    local total = lines.exchangeLength(self.faction, ex)
    if line > total then
      -- the whole talk overheard, unseen, within 14 m: a clue
      local clue = lines.exchangeClue(self.faction, ex)
      if clue ~= "" and heardAll and not given[clue] then
        given[clue] = true; clues += 1
        local cm = session:GetComponent("ClueManager"); if cm then cm.setFlag(clue) end
        local hud = session:GetComponent("Hud")
        if hud then hud.showToast(barks.ui("overheard") .. lines.exchangeLine(self.faction, ex, 1, lang()):match("|(.*)$")) end
      end
      phase_ = "idle"; t = 18 + math.random() * 18
      attention(calm, 1, 120)
      return
    end
    local raw = lines.exchangeLine(self.faction, ex, line, lang())
    local spk, text = raw:match("^(%d)|(.*)$")
    local g = calm[math.clamp(tonumber(spk) or 1, 1, #calm)]
    if g and barks then barks.sayText(g.o, text, 3.3, true) end
    if player then
      local d = (player.transform.position - go.transform.position).magnitude
      local seen = false
      for _, c in ipairs(calm) do if c.lo.getMeter() > 0.5 then seen = true end end
      if d > 14 or seen then heardAll = false end
    end
    line += 1; lineT = 3.6
  elseif phase_ == "away" then
    local others = {}
    for _, g in ipairs(calm) do if g ~= awayG then table.insert(others, g) end end
    attention(others, 1.25, 150)   -- alone: more watchful
    if awayG then awayG.lo.setAttention(0.5, 70) end
    awayT -= dt
    if awayT <= 0 then
      if awayG then awayG.lo.setAway(0, 0, false); if barks then barks.say(awayG.o, "action", "back", false) end end
      awayG = nil; phase_ = "idle"; t = 15 + math.random() * 10
    end
  end
end
