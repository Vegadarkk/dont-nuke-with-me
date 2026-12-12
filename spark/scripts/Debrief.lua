-- Debrief: the end-of-game summary (lives saved) and a comparison of the player's choices with
-- real advice (FEMA, Ready.gov, CDC, Kearny's Nuclear War Survival Skills), with the game's
-- simplifications flagged.
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Endings & debrief
-- Inputs (inspector properties): none
-- API (functions other scripts call): livesSaved, savedGroup, savedOthers, savedOthersList, summary, epilogue, lines
-- Events / hooks: none
-- Talks to: ClueManager, FactionManager, KarmaManager, Localization, PersuasionManager, SessionState,
--   ShelterManager
-- Config keys read: none
-- Session keys (SessionState): none
-- ──────────────────────────────────────────────────
local state, sm, pers, loc, karma

local function L(k) return if loc then loc.t(k) else k end
function awake()
  state = go:GetComponent("SessionState"); sm = go:GetComponent("ShelterManager"); pers = go:GetComponent("PersuasionManager")
  loc = go:GetComponent("Localization"); karma = go:GetComponent("KarmaManager")
end
local function n(k) return tonumber(state.get(k) or 0) or 0 end
-- Lives saved = the group that reached the triage center + everyone else Aaron got through it (GameConfig tune("score")):
-- convinced contacts who prepared on their own, strangers warned in the street, the radio contact he kept supplied.
-- savedOthersList() -> "label|count;label|count"
function savedOthersList()
  local cfg = go:GetComponent("GameConfig")
  local T = (cfg and cfg.tune("score")) or {}
  local cm = go:GetComponent("ClueManager")
  local out = {}
  local function add(label, c) if c > 0 then table.insert(out, label .. "|" .. tostring(math.floor(c))) end end
  -- once the shelter phase has begun, convinced people with a place are in the group (counted there if they make it)
  local sheltered = n("shelter.total") > 0
  local bikers = false
  for id in string.gmatch(pers.convincedList(), "[^,]+") do
    local child = pers.childOf(id)
    if id == "bikers" then bikers = true
    elseif not sheltered then
      add(if pers.isStranger(id) then L("deb.o.stranger") else (pers.personName(id) .. (if child ~= "" then " + " .. child else "")), pers.members(id) + (if child ~= "" then 1 else 0))
    elseif child ~= "" and not pers.joinsShelter(id) then
      add(pers.personName(id) .. " (" .. L("deb.atPost") .. ")", T.post or 1)
    end
  end
  if bikers or (cm and cm.getFlag("bikers_allies")) then add(L("deb.o.bikers"), T.bikers or 8) end
  if cm and cm.has("ray_met") and not cm.getFlag("betrayed_ray") and not (sheltered and sm.hasRay(sm.getChosen())) then add(L("deb.o.ray"), T.ray or 1) end
  add(L("deb.o.warned"), n("crowd.warned") * (T.warned or 1))
  if state.get("saved.radio") then add(L("deb.o.radio"), T.radio or 2) end
  return table.concat(out, ";")
end
function savedOthers() local t = 0; for c in string.gmatch(savedOthersList(), "|(%d+)") do t += tonumber(c) or 0 end; return t end
function savedGroup() return n("journey.saved") end
function livesSaved() return savedGroup() + savedOthers() end
function summary()
  local chosen = sm.getChosen()
  return string.format(L("deb.sum"), livesSaved(), savedGroup(), math.max(n("shelter.total"), 1), savedOthers(), if chosen ~= "" then L("sh.n." .. chosen) else "-", n("shelter.day"), math.floor(n("shelter.avgDose") + n("journey.dose")))
end
-- epilogue: what happened to the people of this run and the choices that mattered ("|" separated)
function epilogue(kind)
  local out = {}
  local st = go:GetComponent("SessionState")
  local cm = go:GetComponent("ClueManager")
  local fm = go:GetComponent("FactionManager")
  local km = go:GetComponent("KarmaManager")
  local function get(k) return st and st.get(k) end
  local dead = {}
  for e in string.gmatch(get("group.fates") or "", "[^;]+") do
    local name, cause, d = string.match(e, "([^|]+)|([^|]+)|([^|]+)")
    if name then dead[name] = true; table.insert(out, if cause == "road" then string.format(L("epi.diedRoad"), name) else string.format(L("epi.died"), name, tonumber(d) or 0, L("epi.cause." .. cause))) end
  end
  -- jailed through the strike (second arrest) or held for attacking the police
  if kind == "jailed" then table.insert(out, L("epi.jailed")) elseif kind == "custody" then table.insert(out, L("epi.custody")) end
  local alive = {}
  -- Aaron himself is dead in these endings
  if kind == "dead_combat" or kind == "dead_road" or kind == "dead_shelter" then dead["Aaron"] = true end
  for name in string.gmatch(get("group.alive") or "", "[^,]+") do if not dead[name] then table.insert(alive, name) end end
  local reached = kind == "arrived" or kind == "looter_alone" or kind == "looter_prison" or kind == "perfect"
  if kind == "perfect" then table.insert(out, L("epi.perfect1")); table.insert(out, L("epi.perfect2")) end
  if #alive > 0 then table.insert(out, string.format(L(if reached then "epi.aliveArrived" else "epi.aliveEnd"), table.concat(alive, ", "))) end
  local looter = fm ~= nil and fm.isLooterPath()
  local dianaAlive = false
  for _, n in ipairs(alive) do if n == "Diana" then dianaAlive = true end end
  if pers.attitude("hannah") == "convinced" then
    table.insert(out, L("epi.hannah"))
    if reached and dianaAlive then table.insert(out, L(if looter then "epi.dianaCold" else "epi.dianaReunited")) end
    if dead["Diana"] then table.insert(out, L("epi.dianaLost")) end
  end
  local thD = n("thyroid.Diana")
  if dianaAlive and n("ki.days") > 0 and thD < 400 then table.insert(out, L("epi.kiGood")) elseif dianaAlive and thD >= 400 then table.insert(out, L("epi.kiBad")) end
  if cm and cm.getFlag("cop_killer") then table.insert(out, L("epi.copKiller")) end
  if get("reflex.flash") then table.insert(out, L("epi.reflexFlash")) end
  if cm and cm.getFlag("betrayed_ray") then table.insert(out, L("epi.rayBetrayed")) elseif cm and cm.has("ray_met") then table.insert(out, L("epi.ray")) end
  if cm and cm.getFlag("betrayed_hospital") then table.insert(out, L("epi.hospitalBetrayed")) end
  if sm.getChosen() == "valve_vault" then table.insert(out, L("epi.vault")) end
  local warned = n("crowd.warned")
  if warned > 0 then table.insert(out, string.format(L("epi.warned"), warned)) end
  if cm and cm.getFlag("bikers_allies") then table.insert(out, L("epi.bikers")) elseif cm and cm.getFlag("bikers_burned") then table.insert(out, L("epi.bikersBurned")) end
  if looter then table.insert(out, L("epi.looters")) end
  local k = if km then km.getValue() else 0
  table.insert(out, L(if k >= 30 then "epi.karmaHigh" elseif k <= -30 then "epi.karmaLow" else "epi.karmaMid"))
  return table.concat(out, "|")
end
function lines()
  local out = {}
  local function add(ok, key, ...) table.insert(out, (if ok then "[+] " else "[-] ") .. string.format(L(key), ...)) end
  if go:GetComponent("SessionState") and go:GetComponent("SessionState").get("ending.kind") == "perfect" then table.insert(out, "[+] " .. L("deb.perfect")) end
  local pf = n("shelter.pf")
  add(pf >= 40, "deb.pf", pf)
  add(n("deb.waterDays") >= 14, "deb.water", n("deb.waterDays"))
  add(n("deb.foodDays") >= 14, "deb.food", n("deb.foodDays"))
  local leave = n("journey.leaveDay")
  add(leave >= 14, "deb.leave", leave)
  add(n("deb.meds") > 0, "deb.meds")
  add(pers.convincedPeople() > 0, "deb.people", pers.convincedPeople())
  -- who was saved outside the group, by name and head count
  local others = savedOthersList()
  if others ~= "" then table.insert(out, "[+] " .. string.format(L("deb.others"), (string.gsub(string.gsub(others, "|", " "), ";", ", ")))) end
  add(pers.getArrests() == 0, "deb.arrest", pers.getArrests())
  add(n("crowd.warned") >= 5, "deb.warned", n("crowd.warned"))
  add(n("journey.dose") < 100, "deb.trip", math.floor(n("journey.dose")))
  local fmD = go:GetComponent("FactionManager")
  if fmD then
    add(not fmD.isLooterPath(), "deb.looters")
    add(fmD.get("community") >= 0, "deb.community", math.floor(fmD.get("community")))
    local cmD = go:GetComponent("ClueManager")
    if cmD and (cmD.getFlag("betrayed_ray") or cmD.getFlag("betrayed_hospital")) then add(false, "deb.betray") end
  end
  local th = n("thyroid.Diana")
  if th > 0 or n("ki.days") > 0 then add(n("ki.days") > 0 and th < 400, "deb.thyroid", th, n("ki.days")) end
  local ssD = go.Find("GameSession_Live"):GetComponent("SessionState")
  if ssD and ssD.get("strike.seen") then
    local dz = tonumber(ssD.get("strike.dazzled") or 0) or 0
    if dz > 0 then table.insert(out, string.format(L("deb.dazzled"), dz)) end
    if ssD.get("strike.injury") == "glass" then table.insert(out, L("deb.glass")) end
    table.insert(out, L("deb.flash1")); table.insert(out, L("deb.flash2")); table.insert(out, L("deb.flash3"))
  end
  if ssD and ssD.get("sewers.used") then table.insert(out, L("deb.sewers")); table.insert(out, L("deb.sewersRain")); table.insert(out, L("deb.sewersLeave")) end
  local shortT = ssD and ssD.get("trip.short") or ""
  if shortT ~= "" then table.insert(out, string.format(L("deb.tripShort"), shortT)) end
  table.insert(out, L("deb.ki"))
  table.insert(out, L("deb.simpl"))
  return table.concat(out, "|")
end
