-- SaveSlot: one save-and-quit slot. Quitting to the menu from the station or the city writes it;
-- "Continue" on the title screen loads it and deletes it (no other saves).
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Session, saving & scenes
-- Inputs (inspector properties): none
-- API (functions other scripts call): exists, saveAndQuit, loadAndDelete
-- Events / hooks: none
-- Talks to: OutingDirector, ShelterSim, SiegeDirector
-- Config keys read: none
-- Session keys (SessionState): none
-- ──────────────────────────────────────────────────
local SLOT = "quit_slot"
local STATE_KEYS = { "shelter.day", "shelter.alive", "shelter.total", "shelter.avgDose", "shelter.deaths", "shelter.pf", "journey.leaveDay", "deb.waterDays", "deb.foodDays", "deb.meds" }
local s = {}
local function c(n) return go:GetComponent(n) end

function exists() return Save.Exists(SLOT) end

function saveAndQuit()
  local scene = SceneManager.GetActiveScene().name
  if scene ~= "Scene" and scene ~= "Map1_Station" and scene ~= "Shelter" and scene ~= "Journey" and scene ~= "Outing" and scene ~= "Siege" and string.sub(scene, 1, 4) ~= "Road" then return false end
  local st = c("SessionState")
  -- a dead Aaron cannot be saved: the run is over
  if (tonumber(st.get("health") or 100) or 100) <= 0 then return false end
  local keep = {}
  for _, k in ipairs(STATE_KEYS) do keep[k] = tonumber(st.get(k) or 0) or 0 end
  if scene == "Shelter" then local o = go.Find("Shelter Controller"); local sim = o and o:GetComponent("ShelterSim"); if sim then sim.saveState() end end
  -- outing and siege keep their own progress in the session state before it is written
  if scene == "Outing" then local o = go.Find("Outing Director"); local od = o and o:GetComponent("OutingDirector"); if od then od.saveState() end end
  if scene == "Siege" then local o = go.Find("Siege Director"); local sd = o and o:GetComponent("SiegeDirector"); if sd then sd.saveState() end end
  local inv, clue, pers, sm, bank = c("Inventory"), c("ClueManager"), c("PersuasionManager"), c("ShelterManager"), c("BankManager")
  local clues = {}
  for _, id in ipairs({ "scada", "work_order", "pipeline_map", "cig_note", "bunker_location", "ray_met" }) do if clue.has(id) then table.insert(clues, id) end end
  Save.Write(SLOT, {
    scene = scene, minutes = c("TimeManager").getElapsedMinutes(), money = c("MoneyManager").getBalance(),
    aaron = inv.list("aaron"), trunk = inv.list("trunk"), home = inv.list("home"), car = inv.hasCar(),
    clues = table.concat(clues, ","), convinced = pers.convincedList(), suspicion = pers.getSuspicion(),
    shelter = sm.getChosen(), dug = sm.isDug(), karma = c("KarmaManager").getValue(), carPawned = bank.isCarPawned(),
    sealed = sm.isSealed(), shelterInv = inv.list("shelter"), state = keep, vault = c("BunkerPrep").doneList(), all = st.dump(),
  })
  return true
end

local function fill(inv, cont, list)
  for entry in string.gmatch(list or "", "[^,]+") do
    local id, n = string.match(entry, "([^:]+):(%d+)")
    if id then inv.add(cont, id, tonumber(n)) end
  end
end

function loadAndDelete()
  if not exists() then return "" end
  local d = Save.Read(SLOT, { scene = "Scene", minutes = 0, money = 5000, aaron = "", trunk = "", home = "", car = true, clues = "", convinced = "", suspicion = 0, shelter = "", dug = false, karma = 0, carPawned = false, sealed = false, shelterInv = "", state = {}, vault = "", all = "" })
  Save.Delete(SLOT)
  local tm, money, inv = c("TimeManager"), c("MoneyManager"), c("Inventory")
  tm.skipMinutes(math.max(0, d.minutes - tm.getElapsedMinutes()))
  money.add(d.money - money.getBalance())
  fill(inv, "aaron", d.aaron); fill(inv, "trunk", d.trunk); fill(inv, "home", d.home)
  inv.setCarAvailable(d.car)
  for id in string.gmatch(d.clues, "[^,]+") do c("ClueManager").add(id) end
  for id in string.gmatch(d.convinced, "[^,]+") do c("PersuasionManager").forceConvinced(id) end
  c("PersuasionManager").addSuspicion(d.suspicion)
  if d.dug then c("ShelterManager").forceDug() end
  if d.shelter ~= "" then c("ShelterManager").choose(d.shelter) end
  c("KarmaManager").AddKarma(d.karma, "loaded", false)
  fill(inv, "shelter", d.shelterInv)
  for t in string.gmatch(d.vault, "[^,]+") do c("BunkerPrep").forceDone(t) end
  if d.sealed then c("ShelterManager").forceSealed() end
  local st = c("SessionState")
  st.loadDump(d.all)
  for k, v in pairs(d.state) do st.set(k, v) end
  local ph = c("PhoneManager"); if ph then ph.onLoaded() end
  if d.scene == "Shelter" then st.set("load.shelter", true) end
  if d.scene == "Journey" then st.set("load.journey", true) end
  return d.scene
end
