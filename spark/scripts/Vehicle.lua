-- Vehicle: a car Aaron can drive (arcade handling). F next to the car: get in / get out (stopped).
-- Drive with Z/W forward, S brake/reverse, Q/A and D steer (arrows too). Trunk and hood stay usable on
-- foot (their points follow the car). The car brakes for anyone in front, stops against walls and cars,
-- and stays parked where Aaron leaves it (remembered per scene in SessionState).
-- EMP: after the strike the car is ok, "emp" (repairable) or "dead" (empFate). An emp car is fixed with
-- F: fuses & relays (car_fuse_relay) or a new battery (car_battery), or at the Car Garage without parts;
-- it takes 45 game minutes, is noisy and can fail without skill (Ray or Devon in the group helps).
-- Driving into the bunker's vehicle blast door (open) brings the car into Mikko's garage, and back out.
-- System: Vehicles
-- Inputs (inspector properties): vehicleId, keyItem, empFate, maxSpeed, accel, steer, vtype, owner, ownerX, ownerZ,
--   ownerFrom, ownerTo, consentClue, trustFaction, minTrust, ignition, fuelStart, forwardAxis
-- API (functions other scripts call): isDriving, getState, setState, getSpeed, getFuel, getTank, getTrunkSize, keyOk,
--   theftWitness
-- Config keys read: tune("vehicles"), tune("vehicleRules")
-- Talks to: PlayerController, Hud, Inventory, SessionState, TimeManager, StealthManager, Localization
-- Session keys (SessionState): veh.<id>.state, veh.<id>.pos, veh.<id>.scene, veh.<id>.fuel, veh.<id>.ignition,
--   veh.<id>.stolen, veh.<id>.reported, veh.<id>.copSaw, veh.active, veh.lastTheft
properties = {
  vehicleId = { type = string, default = "aaron_car" },
  keyItem = { type = string, default = "" },          -- item needed to start ("" = Aaron has the keys)
  empFate = { type = string, default = "emp" },       -- state after the strike: ok | emp | dead
  maxSpeed = { type = float, default = 13 },
  accel = { type = float, default = 6 },
  steer = { type = float, default = 75 },
  vtype = { type = string, default = "" },          -- GameConfig tune("vehicles") entry; "" = Aaron's car (no fuel, config trunk)
  owner = { type = string, default = "aaron" },     -- aaron, or whose it is (taking it before the strike is theft)
  ownerX = { type = float, default = 0 },           -- the owner's door, and the hours the owner is there (from = to: never)
  ownerZ = { type = float, default = 0 },
  ownerFrom = { type = float, default = 0 },
  ownerTo = { type = float, default = 0 },
  consentClue = { type = string, default = "" },    -- a clue that means the owner lends it (Ray: ray_met)
  trustFaction = { type = string, default = "" },   -- a faction that lends it at minTrust (or <faction>_allies)
  minTrust = { type = float, default = 0.5 },
  ignition = { type = bool, default = false },      -- its key may be left in the ignition (rolled once per run)
  fuelStart = { type = float, default = -1 },       -- litres at the start (-1 = half a tank)
  forwardAxis = { type = string, default = "x" },   -- the model's long axis: x (Aaron's car) or z
}
local REPAIR_MIN, REPAIR_SECONDS, BASE_CHANCE, SKILL_CHANCE = 45, 6, 0.6, 0.95
local GARAGE = Vector3(-88, 0, -31)                      -- Car Garage: repair without parts
local BLAST_OUT = { x0 = -121, x1 = -116.5, z0 = -152.6, z1 = -147.4 }   -- just past the outer blast door
local VAULT_SPOT, VAULT_YAW = Vector3(2.35, 0, 704.5), -90               -- inside Mikko's garage, facing in
local OUTSIDE_SPOT, OUTSIDE_YAW = Vector3(-110, 0, -150), 0
local driving, speed, yaw = false, 0, 0
local player, pc, cc, hud, inv, ss, tm, loc, stealth, session
local hintT, noiseT, repairT, saveT = 0, 0, 0, 0
local repairing = nil
local function refs()
  if not go.IsAlive(player) then player = go.Find("Player"); pc = player and player:GetComponent("PlayerController"); cc = player and player:GetComponent("CharacterController") end
  if not session then
    session = go.Find("GameSession_Live")
    if session then
      inv = session:GetComponent("Inventory"); ss = session:GetComponent("SessionState"); tm = session:GetComponent("TimeManager")
      loc = session:GetComponent("Localization"); stealth = session:GetComponent("StealthManager")
      local h = session.transform:Find("Session UI/HUD"); hud = h and h.gameObject:GetComponent("Hud")
    end
  end
end
local function L(en, fr) return if loc and loc.getLanguage() == "en" then en else fr end
local function K(k) return "veh." .. self.vehicleId .. "." .. k end
local function cfgT(n) local c = session and session:GetComponent("GameConfig"); return c and c.tune(n) end
local function V() if self.vtype == "" then return nil end; local t = cfgT("vehicles"); return t and t[self.vtype] end
local function rules() return cfgT("vehicleRules") or {} end
local function fwdVec() return if self.forwardAxis == "z" then go.transform.forward else go.transform.right end
local function sideVec() return if self.forwardAxis == "z" then go.transform.right else go.transform.forward end
local function half() local v = V(); return if v then v.half else 2.3 end
local function topSpeed() local v = V(); return if v then v.maxSpeed else self.maxSpeed end
local function beforeStrike() return tm ~= nil and tm.getStrikeMinutesLeft() > 0 end
local function has(item) return inv ~= nil and (inv.count("aaron", item) + inv.count("trunk", item)) > 0 end
local function take(item) if inv.count("aaron", item) > 0 then inv.remove("aaron", item, 1) else inv.remove("trunk", item, 1) end end
function getState()
  refs()
  local s = ss and ss.get(K("state"))
  if s == nil then
    if tm and tm.getStrikeMinutesLeft() <= 0 then
      local v = V()
      s = if v then v.emp else self.empFate
      if s == "risk" then s = if math.random() < (rules().empRisk or 0.7) then "emp" else "dead" end   -- modern electronics
      if ss then ss.set(K("state"), s) end
    else s = "ok" end
  end
  return s
end
-- fuel (typed vehicles only; Aaron's car has none): litres in the tank, kept in SessionState
function getFuel()
  refs()
  local v = V()
  if not v then return -1 end
  local f = ss and tonumber(ss.get(K("fuel")))
  if f == nil then
    f = if self.fuelStart >= 0 then self.fuelStart else v.tank * 0.5
    if ss then ss.set(K("fuel"), f) end
  end
  return f
end
local function setFuel(f) if ss then ss.set(K("fuel"), f) end end
function getTank() local v = V(); return if v then v.tank else 0 end
function getTrunkSize() local v = V(); if v then return v.trunkW, v.trunkV end; return 0, 0 end
-- keys: Aaron's own, a found key item, keys left in the ignition, or the owner lends them (Ray, the bikers)
local function ignitionKey()
  if not self.ignition then return false end
  local k = ss and ss.get(K("ignition"))
  if k == nil then
    k = math.random() < (rules().ignitionChance or 0.3)
    if ss then ss.set(K("ignition"), k) end
  end
  return k == true
end
local function lent()
  if self.consentClue ~= "" then local cm = session and session:GetComponent("ClueManager"); if cm and cm.has(self.consentClue) then return true end end
  if self.trustFaction ~= "" then
    local fmx = session and session:GetComponent("FactionManager"); local cm = session and session:GetComponent("ClueManager")
    if (cm and cm.getFlag(self.trustFaction .. "_allies")) or (fmx and fmx.trust(self.trustFaction) >= self.minTrust) then return true end
  end
  return false
end
function keyOk() refs(); if self.keyItem == "" then return true end; return has(self.keyItem) or ignitionKey() or lent() end
local function ownerThere()
  if self.ownerFrom == self.ownerTo or not tm then return false end
  local h = tm.getHourFloat()
  local inHours = if self.ownerFrom < self.ownerTo then (h >= self.ownerFrom and h < self.ownerTo) else (h >= self.ownerFrom or h < self.ownerTo)
  local p = go.transform.position
  return inHours and Vector2(p.x - self.ownerX, p.z - self.ownerZ).magnitude < ((rules().theft or {}).ownerRange or 30)
end
local function crowdP() local gm = go.Find("Game Managers"); return gm and gm:GetComponent("CrowdPersuasion") end
-- taking a car that is not Aaron's before the strike (after it, abandoned cars are free to take)
function theftWitness()
  refs()
  if not beforeStrike() or self.owner == "aaron" or lent() then return "" end
  local th = rules().theft or {}
  local pers = session:GetComponent("PersuasionManager"); local pfc = session:GetComponent("PoliceForce")
  local cp = crowdP()
  local seen = ""
  if cp and cp.policeDistance() < (th.copRange or 15) then
    seen = "cop"
    if pers then pers.addSuspicion(th.copSuspicion or 20) end
    if pfc then pfc.reportCrime(1, "car_theft") end
  elseif ownerThere() then
    seen = "owner"
    if pers then pers.addSuspicion(th.ownerSuspicion or 30) end
    if ss then ss.set(K("reported"), true) end
  end
  if ss then ss.set(K("stolen"), true); ss.set("veh.lastTheft", self.vehicleId .. ":" .. (if seen == "" then "unseen" else seen)) end
  if hud and seen == "cop" then hud.showToast(L("A police officer saw you take the car!", "Un policier vous a vu prendre la voiture !")) end
  if hud and seen == "owner" then hud.showToast(L("The owner saw you: the car is reported stolen.", "Le propriétaire vous a vu : la voiture est signalée volée.")) end
  return seen
end
local function trunkHere() local w, v = getTrunkSize(); if inv then inv.useTrunk(self.vehicleId, w, v) end end
-- a locked car door opened with the pick gun (slow, silent) or the crowbar (fast, loud): the trunk is reachable,
-- the engine still needs the key (no hotwiring)
local doorPending = false
local function imRef() local gm = go.Find("Game Managers"); return gm and gm:GetComponent("InteractionManager") end
function doorOpen() return ss ~= nil and ss.get(K("doorOpen")) == true end

function setState(s) refs(); if ss then ss.set(K("state"), s) end end
function isDriving() return driving end
function getSpeed() return speed end
-- Ray or Devon with Aaron: Devon convinced (PersuasionManager), or either listed in the group saved when the shelter run starts
local function skilled()
  local pm = session and session:GetComponent("PersuasionManager")
  if pm and pm.joinsShelter("devon") then return true end
  local d = Save.Read("outing_shelter")
  for _, n in ipairs((d and d.members) or {}) do if string.find(n, "^Ray") or string.find(n, "^Devon") then return true end end
  return false
end
local function hint(t) if hud then hud.showSubtitle(t, 0.7, false) end end
local function ownHit(hit) return hit and hit.collider and hit.collider.transform:IsChildOf(go.transform) end
local function isPerson(c)
  local o = c.gameObject
  for _ = 1, 3 do
    if not o then break end
    if o.tag == "Character" or o.tag == "Enemy" or o.name == "Passerby" or o.name == "Police" then return true end
    o = o.transform.parent and o.transform.parent.gameObject
  end
  return false
end
local function groundY(at)
  local hit = Physics.Raycast(at + Vector3(0, 3, 0), Vector3(0, -1, 0), 8)
  if hit and not ownHit(hit) and not isPerson(hit.collider) then return hit.point.y end
  return nil
end
local function place(pos, yw)
  yaw = yw
  go.transform.position = pos
  go.transform.eulerAngles = Vector3(0, yaw, 0)
end
local function save()
  if not ss then return end
  local p = go.transform.position
  ss.set(K("pos"), string.format("%.2f,%.2f,%.2f,%.1f", p.x, p.y, p.z, yaw))
  ss.set(K("scene"), SceneManager.GetActiveScene().name)
end
function start()
  refs()
  yaw = go.transform.eulerAngles.y
  local p = ss and ss.get(K("pos"))
  if p and ss.get(K("scene")) == SceneManager.GetActiveScene().name then
    local x, y, z, w = string.match(p, "([^,]+),([^,]+),([^,]+),([^,]+)")
    if x then place(Vector3(tonumber(x), tonumber(y), tonumber(z)), tonumber(w)) end
  end
end
local function getIn()
  driving = true; speed = 0
  trunkHere()   -- the car Aaron uses carries "the trunk"
  if ss then ss.set("veh.active", self.vehicleId) end
  theftWitness()
  if pc then pc.setLocked(true) end
  if cc then cc.enabled = false end
  hint(L("Driving: Z/W forward, S brake, Q/D steer, F get out", "Conduite : Z avancer, S freiner, Q/D tourner, F descendre"))
end
local function getOut()
  local side = sideVec()
  local p = go.transform.position
  local spot = p + side * 1.7
  if Physics.Raycast(p + Vector3(0, 0.8, 0), side, 2.2) then spot = p - side * 1.7 end
  driving = false; speed = 0
  player.transform.position = Vector3(spot.x, p.y + 0.3, spot.z)
  if cc then cc.enabled = true end
  if pc then pc.setLocked(false) end
  save()
end
local function startRepair(atGarage)
  local part = nil
  if not atGarage then part = if has("car_fuse_relay") then "car_fuse_relay" elseif has("car_battery") then "car_battery" else nil end
  repairing = { t = 0, part = part, garage = atGarage }
  if pc then pc.setLocked(true) end
end
local function finishRepair()
  local r = repairing; repairing = nil
  if pc then pc.setLocked(false) end
  if tm then tm.skipMinutes(REPAIR_MIN) end
  local ok = math.random() < (if skilled() or r.garage then SKILL_CHANCE else BASE_CHANCE)
  if ok then
    if r.part then take(r.part) end
    setState("ok")
    if hud then hud.showToast(L("The engine turns over. The car runs.", "Le moteur tousse puis démarre. La voiture roule.")) end
  else
    if r.part == "car_fuse_relay" and math.random() < 0.5 then take(r.part) end
    if hud then hud.showToast(L("Still dead. Something else is fried (a mechanic would know).", "Toujours rien. Autre chose a grillé (un mécano saurait).")) end
  end
end
function update()
  refs()
  if not player or not pc then return end
  local dt = Time.deltaTime
  if dt <= 0 then return end
  if repairing then
    repairing.t += dt
    noiseT -= dt
    if noiseT <= 0 then noiseT = 1; if stealth then stealth.emitNoise(go.transform.position, 18, true) end end
    hint(L("Repairing... ", "Réparation... ") .. math.floor(repairing.t / REPAIR_SECONDS * 100) .. " %")
    if repairing.t >= REPAIR_SECONDS then finishRepair() end
    return
  end
  if not driving then
    local d = (player.transform.position - go.transform.position).magnitude
    if d > 3.2 then return end
    hintT -= dt
    local st = getState()
    local keyOk = keyOk()
    local atGarage = (go.transform.position - GARAGE).magnitude < 14
    local fuel = getFuel()
    local gasL = rules().gasLitres or 20
    local text
    local trunkHelp = if V() then L("  ·  T: load trunk  ·  Y: unload", "  ·  T : charger le coffre  ·  Y : décharger") else ""
    if doorPending then
      local m = imRef(); local r = m and m.lockResult("veh_" .. self.vehicleId) or "interrupted"
      if r == "picked" or r == "forced" then doorPending = false; if ss then ss.set(K("doorOpen"), true) end; theftWitness()
      elseif r ~= "running" then doorPending = false end
    end
    local tools = ss ~= nil and (ss.get("tool.pickgun") or ss.get("tool.crowbar"))
    if not keyOk and V() and not doorOpen() and tools then text = if ss.get("tool.pickgun") then loc.t("veh.pickDoor") else loc.t("veh.forceDoor")
    elseif not keyOk and doorOpen() then text = loc.t("veh.doorOpen") .. trunkHelp
    elseif not keyOk then text = L("Locked. No key.", "Verrouillée. Pas de clé.")
    elseif st == "ok" and fuel == 0 and has("gasoline") then text = L("Empty tank. F: pour a jerrycan", "Réservoir vide. F : verser un jerrican")
    elseif st == "ok" and fuel == 0 then text = L("Empty tank: needs gasoline", "Réservoir vide : il faut de l'essence")
    elseif st == "ok" then text = L("F: drive", "F : conduire") .. trunkHelp
    elseif st == "emp" then
      if atGarage or has("car_fuse_relay") or has("car_battery") then text = L("Won't start (EMP). F: repair (45 min, noisy)", "Ne démarre pas (IEM). F : réparer (45 min, bruyant)")
      else text = L("Won't start (EMP): needs fuses & relays or a battery, or a garage", "Ne démarre pas (IEM) : il faut fusibles et relais ou une batterie, ou un garage") end
    else text = L("Dead: the EMP fried its electronics", "Morte : l'IEM a grillé son électronique") end
    local v = V()
    if v then text = string.format("%s  ·  %s %.0f/%d L  ·  ", v.name, L("fuel", "essence"), fuel, v.tank) .. text end
    if hintT <= 0 then hintT = 0.5; hint(text) end
    local tDown, yDown = Input.GetKeyDown("t"), Input.GetKeyDown("y")
    if not keyOk and v and tools and not doorOpen() and not doorPending and Input.GetKeyDown("f") then
      local m = imRef(); local p = go.transform.position
      if m and m.startLock(if ss.get("tool.pickgun") then "pick" else "force", "veh_" .. self.vehicleId, p.x, p.y, p.z) then doorPending = true end
      return
    end
    if (keyOk or doorOpen()) and v and inv and (tDown or yDown) then
      trunkHere()
      local from = if tDown then "aaron" else "trunk"
      local to = if tDown then "trunk" else "aaron"
      local moved = 0
      for entry in string.gmatch(inv.list(from), "[^,]+") do
        local iid, n = string.match(entry, "([^:]+):(%d+)")
        if iid and not string.find(iid, "^key_") and inv.move(from, to, iid, tonumber(n)) then moved += tonumber(n) end
      end
      if hud then hud.showSubtitle(string.format(L("%d moved. Trunk: %.0f/%.0f kg, %.0f/%.0f L", "%d déplacés. Coffre : %.0f/%.0f kg, %.0f/%.0f L"), moved, inv.weight("trunk"), inv.maxWeight("trunk"), inv.volume("trunk"), inv.maxVolume("trunk")), 3) end
    end
    if Input.GetKeyDown("f") and keyOk and v and st == "ok" and fuel == 0 and has("gasoline") then
      take("gasoline"); setFuel(math.min(v.tank, gasL))
      if hud then hud.showToast(string.format(L("+%d L of gasoline", "+%d L d'essence"), gasL)) end
      return
    end
    if Input.GetKeyDown("f") and keyOk and not (v and fuel == 0) then
      if st == "ok" then getIn()
      elseif st == "emp" and (atGarage or has("car_fuse_relay") or has("car_battery")) then startRepair(atGarage and not (has("car_fuse_relay") or has("car_battery"))) end
    end
    return
  end
  -- driving
  local az = loc == nil or loc.getLanguage() ~= "en"
  local f, h = 0, 0
  if Input.GetKey("w") or Input.GetKey("z") or Input.GetKey("UpArrow") then f += 1 end
  if Input.GetKey("s") or Input.GetKey("DownArrow") then f -= 1 end
  if Input.GetKey("d") or Input.GetKey("RightArrow") then h += 1 end
  if Input.GetKey("a") or Input.GetKey("q") or Input.GetKey("LeftArrow") then h -= 1 end
  local fuelNow = getFuel()
  if fuelNow == 0 and f > 0 then f = 0 end   -- out of fuel: coast to a stop
  local target = if f > 0 then topSpeed() elseif f < 0 then (if speed > 0.5 then 0 else -4) else 0
  local rate = if f == 0 then 3 elseif (target - speed) * speed < 0 then 12 else self.accel
  speed += math.clamp(target - speed, -rate * dt, rate * dt)
  yaw += h * self.steer * dt * math.clamp(speed / 5, -1, 1)
  go.transform.eulerAngles = Vector3(0, yaw, 0)
  local fwd = fwdVec()
  local dir = if speed >= 0 then fwd else fwd * -1
  local hl = half()
  local pos = go.transform.position
  if math.abs(speed) > 0.05 then
    -- people ahead: brake to a stop; walls and cars: bump and stop
    local origin = pos + Vector3(0, 0.7, 0) + dir * (hl + 0.05)
    local look = Physics.Raycast(origin, dir, 4 + math.abs(speed) * 0.4)
    if look and not ownHit(look) then
      if isPerson(look.collider) then speed = math.clamp(speed, -1, 1) * 0.5
      elseif look.distance < math.abs(speed) * dt + 0.4 then speed = 0 end
    end
    local np = pos + dir * math.abs(speed) * dt
    local gy1, gy2 = groundY(np + fwd * hl), groundY(np - fwd * hl)
    local gy = if gy1 and gy2 then (gy1 + gy2) / 2 else (gy1 or gy2 or np.y)
    go.transform.position = Vector3(np.x, gy, np.z)
    -- fuel: L/100 km of the vehicle type
    local v = V()
    if v and fuelNow > 0 then setFuel(math.max(0, fuelNow - math.abs(speed) * dt * v.use / 100000)) end
    noiseT -= dt
    if noiseT <= 0 then
      noiseT = 1
      if stealth then stealth.emitNoise(np, if v then v.noise else 12, true) end
      -- a car reported stolen, driven past a police officer before the strike
      if ss and ss.get(K("reported")) and beforeStrike() and not ss.get(K("copSaw")) then
        local cp = crowdP()
        local pfc = session:GetComponent("PoliceForce")
        if cp and cp.policeDistance() < ((rules().theft or {}).copRange or 15) then
          ss.set(K("copSaw"), true)
          if pfc then pfc.reportCrime(1, "car_theft") end
        end
      end
    end
  end
  pos = go.transform.position
  player.transform.position = pos + Vector3(0, 0.3, 0)
  -- Mikko's garage through the vehicle blast door, and back out
  if pos.x > BLAST_OUT.x0 and pos.x < BLAST_OUT.x1 and pos.z > BLAST_OUT.z0 and pos.z < BLAST_OUT.z1 and speed < 0 == false then
    local v = go.Find("Valve Vault 9 Interior"); if v then v:SetActive(true) end
    place(VAULT_SPOT, VAULT_YAW); speed = 0
    local gy = groundY(VAULT_SPOT); if gy then go.transform.position = Vector3(VAULT_SPOT.x, gy, VAULT_SPOT.z) end
    if hud then hud.showToast(L("Mikko's garage", "Garage de Mikko")) end
  elseif pos.z > 690 and pos.z < 700.8 and pos.x > -1 and pos.x < 6 then
    place(OUTSIDE_SPOT, OUTSIDE_YAW); speed = 0
    local gy = groundY(OUTSIDE_SPOT); if gy then go.transform.position = Vector3(OUTSIDE_SPOT.x, gy, OUTSIDE_SPOT.z) end
  end
  if Input.GetKeyDown("f") and math.abs(speed) < 1 then getOut() end
end
