-- PersuasionManager: convincing people with evidence. Each person needs enough evidence points;
-- showing confidential documents to strangers raises suspicion, hostile people report Aaron.
-- Suspicion at 100 = arrest: 24 game-hours in a police cell. Data tables below are tunable.
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Persuasion, police & arrest
-- Inputs (inspector properties): none
-- API (functions other scripts call): evidenceList, hasEvidence, personName, attitude, points, need, members,
--   illness, skill, childOf, wasShown, isStranger, present, getSuspicion, evidencePoints, evidenceSus,
--   addSuspicion, getArrests, convincedList, convincedPeople, favorUsed, useFavor, forceConvinced, reset
-- Events / hooks: onArrested
-- Talks to: ClueManager, KarmaManager, TensionManager, TimeManager
-- Config keys read: none
-- Session keys (SessionState): none
-- ──────────────────────────────────────────────────
local PEOPLE = {
  -- story cast (members = people who come to the shelter with Aaron)
  hannah = { name = "Hannah", rel = "family", need = 4, hostile = 0, members = 1, child = "Diana", illness = "asthma", leaveNeed = 8 },  -- ER nurse, stays at her post; entrusts Diana (8)
  claire = { name = "Claire Bennett", rel = "friend", need = 4, hostile = 0, members = 1, skill = "scout" },  -- meteorologist: wind forecasts, radiation meter
  devon  = { name = "Devon", rel = "friend", need = 3, hostile = 0.05, members = 1, skill = "engineer" },     -- pickup truck, picks the group up
  -- the Iron Ravens MC: distrust the government; evidence that "they are hiding it" counts double, pleading counts for nothing
  bikers = { name = "Iron Ravens MC", rel = "faction", need = 5, hostile = 0.15, members = 0, bonus = { scada = 2, work_order = 2, convoy = 2, gas_cut = 2 } },
  stranger_bus  = { name = "?", rel = "stranger", need = 6, hostile = 0.35, members = 1 },
  stranger_park = { name = "?", rel = "stranger", need = 6, hostile = 0.35, members = 3 },
  stranger_mall = { name = "?", rel = "stranger", need = 5, hostile = 0.25, members = 2 },
  stranger_street = { name = "?", rel = "stranger", need = 5, hostile = 0.2, members = 1 },
}
local EVIDENCE = {   -- points, suspicion if shown to a stranger
  plea = { pts = 1, sus = 0, family = true },
  scada = { pts = 2, sus = 12 }, work_order = { pts = 3, sus = 18 }, pipeline_map = { pts = 1, sus = 6 },
  bunker_location = { pts = 1, sus = 4 }, gas_cut = { pts = 2, sus = 0 }, convoy = { pts = 1, sus = 0 },
}
local ORDER = { "plea", "scada", "work_order", "pipeline_map", "bunker_location", "gas_cut", "convoy" }
local state = {}   -- [id] = { att = "unaware"|"skeptic"|"convinced"|"hostile", pts, shown = {} }
local suspicion = 0
local arrests = 0
local clues, ten, tm, karma

function awake()
  clues = go:GetComponent("ClueManager"); ten = go:GetComponent("TensionManager"); tm = go:GetComponent("TimeManager"); karma = go:GetComponent("KarmaManager")
end
local function st(id)
  if not state[id] then state[id] = { att = "unaware", pts = 0, shown = {} } end
  return state[id]
end
function evidenceList() return table.concat(ORDER, ",") end
function hasEvidence(ev)
  if ev == "plea" then return true end
  if ev == "gas_cut" then return ten ~= nil and ten.isGasCut() end
  if ev == "convoy" then return (tm ~= nil and tm.getDaysElapsed() >= 2) or (clues ~= nil and clues.has("rumor_convoy")) end
  return clues ~= nil and clues.has(ev)
end
function personName(id) return PEOPLE[id] and PEOPLE[id].name or id end
function attitude(id) return st(id).att end
function points(id) return st(id).pts end
function need(id) return PEOPLE[id] and PEOPLE[id].need or 99 end
function members(id) return PEOPLE[id] and PEOPLE[id].members or 0 end
function illness(id) return PEOPLE[id] and PEOPLE[id].illness or "" end
function skill(id) return PEOPLE[id] and PEOPLE[id].skill or "" end
function childOf(id) return PEOPLE[id] and PEOPLE[id].child or "" end
function canPushFurther(id) local p, s = PEOPLE[id], st(id); return p ~= nil and p.leaveNeed ~= nil and s.att == "convinced" and s.pts < p.leaveNeed end
function joinsShelter(id) local p, s = PEOPLE[id], st(id); return p ~= nil and p.leaveNeed ~= nil and s.att == "convinced" and s.pts >= p.leaveNeed end
function wasShown(id, ev) return st(id).shown[ev] == true end
function isStranger(id) return PEOPLE[id] ~= nil and PEOPLE[id].rel == "stranger" end
-- present one piece of evidence; returns a result key: shown, convinced, hostile, already, none
function present(id, ev)
  local p, s, e = PEOPLE[id], st(id), EVIDENCE[ev]
  if not p or not e then return "none" end
  if s.att == "hostile" then return s.att end
  -- convinced people are done, except Hannah: more evidence (leaveNeed) makes her leave her post too
  local pushing = s.att == "convinced" and p.leaveNeed ~= nil and s.pts < p.leaveNeed
  if s.att == "convinced" and not pushing then return s.att end
  if s.shown[ev] then return "already" end
  if not hasEvidence(ev) then return "none" end
  s.shown[ev] = true
  local pts = e.pts * ((p.bonus and p.bonus[ev]) or 1)
  if ev == "plea" and (p.rel == "stranger" or p.rel == "faction") then pts = 0 end
  if id == "bikers" and ev == "bunker_location" and clues then clues.setFlag("bikers_know_shelter") end
  s.pts = s.pts + pts
  if pushing then return if s.pts >= p.leaveNeed then "leaves" else "stay" end
  if p.rel == "stranger" then suspicion = suspicion + e.sus end
  if s.pts >= p.need then
    s.att = "convinced"
    if karma then karma.AddKarma(3, "convinced " .. id, false) end
    return "convinced"
  end
  if p.hostile > 0 and math.random() < p.hostile then
    s.att = "hostile"
    if id == "bikers" then if clues then clues.setFlag("bikers_burned") end else suspicion = suspicion + 35 end
    return "hostile"
  end
  s.att = "skeptic"
  return "shown"
end
function getSuspicion() return math.clamp(suspicion, 0, 100) end
function evidencePoints(ev) local e = EVIDENCE[ev]; return if e then e.pts else 0 end
function evidenceSus(ev) local e = EVIDENCE[ev]; return if e then e.sus else 0 end
function addSuspicion(v) suspicion = math.max(0, suspicion + v) end
function getArrests() return arrests end
function onArrested() arrests = arrests + 1; suspicion = 30 end
function convincedList()
  local out = {}
  for id, s in pairs(state) do if s.att == "convinced" then table.insert(out, id) end end
  table.sort(out)
  return table.concat(out, ",")
end
function convincedPeople()
  local n = 0
  for id, s in pairs(state) do if s.att == "convinced" then n = n + PEOPLE[id].members end end
  return n
end
local decay = 0
function update()
  decay = decay + Time.deltaTime
  if decay >= 1 then decay = 0; suspicion = math.max(0, suspicion - 0.04) end   -- about -2.4 per game hour
end
local favors = {}
function favorUsed(id) return favors[id] == true end
function useFavor(id) if favors[id] or st(id).att ~= "convinced" then return false end; favors[id] = true; return true end
function forceConvinced(id, pts) if PEOPLE[id] then st(id).att = "convinced"; st(id).pts = pts or PEOPLE[id].need end end
function reset() state = {}; suspicion = 0; arrests = 0 end
