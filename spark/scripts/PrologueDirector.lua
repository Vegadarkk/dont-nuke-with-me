-- PrologueDirector: the night-shift round at the compressor station, as a control tutorial.
-- Steps are data: each has a text key and a condition. Reading the SCADA screen makes Mikko
-- leave with two agents in a black SUV; then his desk can be searched (work order, cigarette
-- pack note) and his "unplugged" monitor holds the bunker coordinates.
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Prologue
-- Inputs (inspector properties): mikko (GameObject), agent1 (GameObject), agent2 (GameObject),
--   suv (GameObject), cigPack (GameObject)
-- API (functions other scripts call): getStep, isMikkoGone
-- Events / hooks: none
-- Talks to: ClueManager, Hud, Localization, PhoneManager
-- Config keys read: none
-- Session keys (SessionState): none
-- ──────────────────────────────────────────────────
properties = {
  mikko = { type = GameObject },
  agent1 = { type = GameObject },
  agent2 = { type = GameObject },
  suv = { type = GameObject },
  cigPack = { type = GameObject },
}

-- condition kinds: moved, flags (all), clue, clues (all), event, phone
local STEPS = {
  { key = "obj.move",    cond = "moved" },
  { key = "obj.gauges",  cond = "flags", ids = { "gauge1", "gauge2", "gauge3" } },
  { key = "obj.scada",   cond = "clue", id = "scada" },
  { key = "obj.watch",   cond = "event", id = "mikko_gone" },
  { key = "obj.desk",    cond = "clues", ids = { "work_order", "cig_note", "pipeline_map" } },
  { key = "obj.monitor", cond = "clue", id = "bunker_location" },
  { key = "obj.phone",   cond = "phone" },
  { key = "obj.home",    cond = "never" },
}
local step = 1
local hud, clues, loc, phone, player
local startPos = nil
local events = {}
local seq = { phase = 0, t = 0 }
local walkers = {}
local PATH = { Vector3(-13.2, 0.1, -2.5), Vector3(-11, 0.1, -8), Vector3(11.5, 0.1, -9), Vector3(12.2, 0.1, -14) }   -- down the outside stairs, across the yard

local function L(k) return if loc then loc.t(k) else k end

local function done(s)
  if s.cond == "moved" then
    if not player or not startPos then return false end
    local p = player.transform.position
    return (p.x - startPos.x) ^ 2 + (p.z - startPos.z) ^ 2 > 9
  elseif s.cond == "flags" then
    for _, f in ipairs(s.ids) do if not clues.getFlag(f) then return false end end
    return true
  elseif s.cond == "clue" then return clues.has(s.id)
  elseif s.cond == "clues" then
    for _, c in ipairs(s.ids) do if not clues.has(c) then return false end end
    return true
  elseif s.cond == "event" then return events[s.id] == true
  elseif s.cond == "phone" then return phone ~= nil and phone.isOpen()
  end
  return false
end

local function anim(o, speed)
  local a = o:GetComponent("CharacterAnimator")
  if a then a:SetFloat("Speed", speed); a:SetFloat("MotionSpeed", if speed > 0 then 0.7 else 1); a:SetBool("Grounded", true) end
end

local function startSequence()
  seq.phase = 1
  walkers = {}
  for i, o in ipairs({ self.agent1, self.mikko, self.agent2 }) do
    if o then
      o:SetActive(true)
      table.insert(walkers, { o = o, wp = 1, off = (i - 2) * 0.8 })
      anim(o, 2)
    end
  end
  if hud then hud.showSubtitle(L("pro.mikko.sub"), 5) end
end

local function tickSequence(dt)
  if seq.phase == 1 then
    local arrived = 0
    for _, w in ipairs(walkers) do
      local t = PATH[w.wp] + Vector3(w.off, 0, 0)
      local p = w.o.transform.position
      -- navmesh corners towards the next waypoint (stairs, around the yard's objects)
      if w.pathFor ~= w.wp then
        w.pathFor = w.wp; w.corners = {}
        if Navigation.isReady then
          local np = Navigation.CalculatePath(p, t)
          if np and np.status ~= 2 and np.cornerCount > 1 then for i = 1, np.cornerCount - 1 do table.insert(w.corners, np:GetCorner(i)) end end
        end
      end
      while w.corners and #w.corners > 0 and Vector3(w.corners[1].x - p.x, 0, w.corners[1].z - p.z).magnitude < 0.3 do table.remove(w.corners, 1) end
      local aim = if w.corners and #w.corners > 0 then w.corners[1] else t
      local d = Vector3(t.x - p.x, 0, t.z - p.z)
      if d.magnitude < 0.3 then
        if w.wp < #PATH then w.wp = w.wp + 1 else arrived = arrived + 1; anim(w.o, 0) end
      else
        local da = Vector3(aim.x - p.x, aim.y - p.y, aim.z - p.z)
        local dir = Vector3(da.x, 0, da.z).normalized
        -- keep apart from the other two
        for _, o2 in ipairs(walkers) do
          if o2 ~= w then local v = p - o2.o.transform.position; v = Vector3(v.x, 0, v.z); if v.magnitude < 0.7 and v.magnitude > 0.01 then dir = (dir + v.normalized * 0.6).normalized end end
        end
        local step = math.min(1.4 * dt, Vector3(da.x, 0, da.z).magnitude + 0.01)
        w.o.transform.position = Vector3(p.x + dir.x * step, p.y + da.y * math.min(1, dt * 5), p.z + dir.z * step)
        w.o.transform:SetEulerAngles(0, math.deg(math.atan2(dir.x, dir.z)), 0)
      end
    end
    if arrived == #walkers then
      for _, w in ipairs(walkers) do w.o:SetActive(false) end
      seq.phase = 2; seq.t = 0
    end
  elseif seq.phase == 2 and self.suv then
    seq.t = seq.t + dt
    local sp = math.min(12, seq.t * 4)
    self.suv.transform.position = self.suv.transform.position + Vector3(0, 0, -sp * dt)
    if seq.t > 6 then
      self.suv:SetActive(false)
      seq.phase = 3
      events.mikko_gone = true
      -- the pack waits below the floor so the interaction system knows it from the start
      if self.cigPack then self.cigPack.transform.position = Vector3(9.4, 6.95, 1.9) end   -- on his desk, level 2
    end
  end
end

function start()
  local s = go.Find("GameSession_Live")
  if s then
    clues = s:GetComponent("ClueManager"); loc = s:GetComponent("Localization"); phone = s:GetComponent("PhoneManager")
    local h = s.transform:Find("Session UI/HUD")
    hud = h and h.gameObject:GetComponent("Hud")
  end
end

function update()
  local dt = Time.deltaTime
  if not go.IsAlive(player) then player = go.Find("Player"); if player then startPos = player.transform.position end end
  if not clues then return end
  if seq.phase == 0 and clues.has("scada") then startSequence() end
  if seq.phase > 0 and seq.phase < 3 then tickSequence(dt) end
  local s = STEPS[step]
  if s and done(s) and step < #STEPS then step = step + 1; s = STEPS[step] end
  if s and hud then hud.showObjective(string.format("%d/%d  ", step, #STEPS) .. L(s.key)) end
end

function getStep() return step end
function isMikkoGone() return events.mikko_gone == true end
