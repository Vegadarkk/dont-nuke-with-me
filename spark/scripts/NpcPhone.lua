-- NpcPhone: lone street walkers on a phone call. Some walkers own a phone (chance, decided once per walker); when a
-- lone one with a phone chats it holds the phone to its ear (an arm with a phone box, raised from the shoulder),
-- says a conversation line, hangs up with a closing line, then lowers the arm and puts the phone away. Walkers
-- without a phone never speak conversation lines alone (CrowdPersuasion gives them solo context lines).
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: City life: crowd, traffic, ambience
-- Inputs (inspector properties): rigPrefab (GameObject: "NPC Phone Rig" prefab, Shoulder/UpperArm, Forearm, Hand, Phone)
-- API (functions other scripts call): hasPhone, onCall, startCall, callChance, activeCalls, totalCalls,
--   callsWithoutPhone, testCalls
-- Events / hooks: none
-- Talks to: CrowdPersuasion, Barks, BarkLines, GameConfig
-- Config keys read: GameConfig tune("street").phone
-- Session keys (SessionState): none
-- ──────────────────────────────────────────────────
properties = {
  rigPrefab = { type = GameObject },
}

local DEF = { chance = 0.45, callChance = 0.6, callSec = 6, secondLineAt = 3.5, raiseSec = 0.3, downAngle = 150 }
local P
local barks, lines, crowd
local calls, pool, phones = {}, {}, {}
local total, noPhone = 0, 0

local function cfg()
  if P == nil then
    local s = go.Find("GameSession_Live")
    local c = s and s:GetComponent("GameConfig")
    local st = c and c.tune("street")
    P = (st and st.phone) or DEF
  end
  return P
end
local function refs()
  if barks == nil then
    local s = go.Find("GameSession_Live")
    barks = s and s:GetComponent("Barks") or false
    lines = s and s:GetComponent("BarkLines") or false
  end
  if crowd == nil then crowd = go:GetComponent("CrowdPersuasion") or false end
end
local function tint(t, col) local mr = t and t.gameObject:GetComponent("MeshRenderer"); if mr then mr:SetTint(col) end end
local function newRig()
  if not self.rigPrefab then return nil end
  local r = go.Instantiate(self.rigPrefab)
  r.name = "NPC Phone Rig"
  local sleeve = Color(0.32, 0.34, 0.38, 1)
  tint(r.transform:Find("Shoulder/UpperArm"), sleeve)
  tint(r.transform:Find("Shoulder/Forearm"), sleeve)
  tint(r.transform:Find("Shoulder/Hand"), Color(0.86, 0.68, 0.55, 1))
  tint(r.transform:Find("Shoulder/Phone"), Color(0.05, 0.05, 0.06, 1))
  return r
end
local function release(c)
  if go.IsAlive(c.rig) then
    c.rig:SetActive(false)
    c.rig.transform:SetParent(go.transform, false)
    table.insert(pool, c.rig)
  end
end
local function say(o, text) if barks and text and text ~= "" and go.IsAlive(o) then barks.sayText(o, text, nil, false) end end

function hasPhone(o)
  if not o or not go.IsAlive(o) then return false end
  local k = o.entityId
  if phones[k] == nil then phones[k] = math.random() < cfg().chance end
  return phones[k]
end
function onCall(o)
  if not o or not go.IsAlive(o) then return false end
  local k = o.entityId
  for _, c in ipairs(calls) do if c.id == k then return true end end
  return false
end
function callChance() return cfg().callChance end

function startCall(o)
  if not o or not go.IsAlive(o) or not o.activeInHierarchy or onCall(o) then return false end
  refs()
  local rig = table.remove(pool) or newRig()
  if not rig then return false end
  local c0 = cfg()
  rig.transform:SetParent(o.transform, false)
  rig.transform.localPosition = Vector3(0, 0, 0)
  rig.transform.localEulerAngles = Vector3(0, 0, 0)
  local sh = rig.transform:Find("Shoulder")
  if sh then sh.localEulerAngles = Vector3(c0.downAngle, 0, 0) end
  rig:SetActive(true)
  local lang = if barks then barks.lang() else "en"
  local first, close = "", ""
  if lines then
    local pair = lines.pickConvo(lang)
    first = string.match(pair, "^(.-)|") or pair
    close = lines.pickPhone(lang)
  end
  if phones[o.entityId] ~= true then noPhone += 1 end
  table.insert(calls, { o = o, id = o.entityId, rig = rig, sh = sh, t = Time.time, close = close, said2 = false })
  total += 1
  say(o, first)
  return true
end

function update()
  if #calls == 0 then return end
  local c0 = cfg()
  local now = Time.time
  for i = #calls, 1, -1 do
    local c = calls[i]
    if not go.IsAlive(c.o) then
      table.remove(calls, i); release(c)
    else
      local e = now - c.t
      local a
      if e < c0.raiseSec then a = c0.downAngle * (1 - e / c0.raiseSec)
      elseif e < c0.callSec then a = 0
      else a = c0.downAngle * math.min(1, (e - c0.callSec) / c0.raiseSec) end
      if c.sh then c.sh.localEulerAngles = Vector3(a, 0, 0) end
      if not c.said2 and e >= c0.secondLineAt then c.said2 = true; say(c.o, c.close) end
      if e >= c0.callSec + c0.raiseSec then table.remove(calls, i); release(c) end
    end
  end
end

function activeCalls() return #calls end
function totalCalls() return total end
function callsWithoutPhone() return noPhone end
-- testing aid: "active|total|withoutPhone|pooled" plus each live call's shoulder angle and phone shown
function debugState()
  local parts = {}
  for _, c in ipairs(calls) do
    local ph = c.rig and c.rig.transform:Find("Shoulder/Phone")
    local shown = ph and ph.gameObject.activeInHierarchy
    table.insert(parts, string.format("%s:%d:%s", c.o.name, math.floor((if c.sh then c.sh.localEulerAngles.x else -1) + 0.5), if shown then "1" else "0"))
  end
  local pooledShown = 0
  for _, r in ipairs(pool) do if go.IsAlive(r) and r.activeInHierarchy then pooledShown += 1 end end
  return string.format("%d|%d|%d|%d|%d|%s", #calls, total, noPhone, #pool, pooledShown, table.concat(parts, ","))
end
-- testing aid: give the n walkers nearest Aaron a phone and start their calls; returns how many started
function testCalls(n)
  refs()
  if not crowd then return 0 end
  local p = go.Find("Player")
  if not p then return 0 end
  local pp = p.transform.position
  local list = {}
  for i = 1, crowd.walkerCount() do
    local o = crowd.walkerObj(i)
    if o and go.IsAlive(o) and o.activeInHierarchy and not onCall(o) then
      table.insert(list, { o = o, d = (o.transform.position - pp).magnitude })
    end
  end
  table.sort(list, function(a, b) return a.d < b.d end)
  local k = 0
  for _, it in ipairs(list) do
    if k >= n then break end
    phones[it.o.entityId] = true
    if startCall(it.o) then k += 1 end
  end
  return k
end
