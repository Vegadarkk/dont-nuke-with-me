-- BunkerRooms: when the group shelters in Valve Vault 9, the shelter scene shows Mikko's bunker instead
-- of the generic room. Members stand in the room of their task (rest = dormitory, cook = kitchen,
-- purify = cistern, guard = garage, care = infirmary, craft = workbench) and each system's room label
-- shows its live state (generator, batteries, cistern, stores, infirmary, filters, hydroponics, radio).
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Mikko's bunker (Valve Vault 9)
-- Inputs (inspector properties): bunker (GameObject), genericRoom (GameObject), people (GameObject)
-- API (functions other scripts call): isActive, memberRoom
-- Events / hooks: none
-- Talks to: BunkerPrep, Localization, SessionState, ShelterManager, ShelterSim
-- Config keys read: none
-- Session keys (SessionState): none
-- ──────────────────────────────────────────────────
properties = {
  bunker = { type = GameObject },
  genericRoom = { type = GameObject },
  people = { type = GameObject },
}
local active = false
local sim, prep, loc
local anchors, labels, lights = {}, {}, {}
local t = 1
local function L(k) return if loc then loc.t(k) else k end
function isActive() return active end
function start()
  local s = go.Find("GameSession_Live")
  if not s or not self.bunker then return end
  local sm = s:GetComponent("ShelterManager")
  if not sm or sm.getChosen() ~= "valve_vault" then return end
  sim = go:GetComponent("ShelterSim"); prep = s:GetComponent("BunkerPrep"); loc = s:GetComponent("Localization")
  active = true
  local st = s:GetComponent("SessionState"); if st then st.set("bunker.view", "1") end
  self.bunker:SetActive(true)
  if self.genericRoom then self.genericRoom:SetActive(false) end
  local b = self.bunker.transform
  local mk = b:Find("Mikko Bunker")
  local a = mk and mk:Find("Anchors")
  if a then for i = 0, a.childCount - 1 do local c = a:GetChild(i); anchors[string.sub(c.gameObject.name, 8)] = c end end
  local lg = mk and mk:Find("Room Labels")
  if lg then for i = 0, lg.childCount - 1 do local c = lg:GetChild(i); labels[string.sub(c.gameObject.name, 7)] = c.gameObject:GetComponent("WorldText") end end
  for _, id in ipairs({ "farm", "cistern", "infirmary", "garage", "armory", "power" }) do
    local st = b:Find("Station " .. id)
    local dl = st and st:Find("Done Light")
    if dl then dl.gameObject:SetActive(prep ~= nil and prep.isDone(id)) end
  end
  local cam = go.Find("Camera")
  if cam then
    -- long side across the screen, to the left of the dashboard
    local c = b.position + Vector3(0, -2, 52)
    cam.transform.position = c + Vector3(64, 74, 0)
    cam.transform:LookAt(c)
    local cc = cam:GetComponent("Camera")
    if cc then cc.orthographic = false; cc.fieldOfView = 46 end
    -- neighbouring labels on the east row alternate heights so their two lines never overlap
    local RAISE = { shaft = 2.2, cistern = 1.6, sanitary = 1.6, air = 1.6, dorm = 0, kitchen = 1.6, armory = 1.6 }
    if lg then for i = 0, lg.childCount - 1 do local l = lg:GetChild(i); local k = string.sub(l.gameObject.name, 7); local up = RAISE[k]; if up and up > 0 and not l.gameObject:GetComponent("RectTransform") then end; if up and up > 0 then l.localPosition = l.localPosition + Vector3(0, up, 0) end; l.rotation = cam.transform.rotation; l.localScale = Vector3(0.13, 0.13, 0.13); local w = l.gameObject:GetComponent("WorldText"); if w then w.fontSize = 64; w.enableAutoSizing = false; w.textWrappingMode = TextWrappingModes.Normal end; local rt = l.gameObject:GetComponent("RectTransform"); if rt then rt.sizeDelta = Vector2(60, 50) end end end
  end
end
local function status(k)
  if not sim then return "" end
  local hs = function(id) return prep and not prep.isDone(id) end
  if k == "generator" then return (if hs("power") then L("bk.s.broken") .. " · " else "") .. (if sim.isGenOn() then "ON" else "OFF") .. string.format(" · %d L", sim.pool_("fuel"))
  elseif k == "battery" then return string.format("%d", sim.pool_("power"))
  elseif k == "cistern" then return (if hs("cistern") then L("bk.s.broken") .. " · " else "") .. string.format("%d L · %d %s", sim.pool_("water"), sim.daysOf("water"), L("bk.days"))
  elseif k == "storage" then return string.format("%d %s", sim.daysOf("food"), L("bk.days"))
  elseif k == "infirmary" then return string.format("%d · %d", sim.pool_("meds"), sim.pool_("inhaler"))
  elseif k == "air" then return string.format("%d / %d", sim.pool_("filter"), sim.pool_("dirty"))
  elseif k == "hydro" then return L(if hs("farm") then "bk.s.broken" else "bk.s.on")
  elseif k == "armory" then return L(if hs("armory") then "bk.s.empty" else "bk.s.on")
  elseif k == "garage" then return L(if hs("garage") then "bk.s.broken" else "bk.s.ready")
  end
  return ""
end
function memberRoom(i)
  local line = sim and sim.memberLine(i) or ""
  local p = string.split(line, "|")
  return p[5] or ""
end
function update()
  if not active then return end
  t += Time.deltaTime
  if t < 1 then return end
  t = 0
  for k, wt in pairs(labels) do
    if wt then local s = status(k); wt.text = L("bk.r." .. k) .. (if s ~= "" then "\n" .. s else "") end
  end
  if self.people and sim then
    for i = 1, math.min(8, sim.memberCount()) do
      local m = self.people.transform:Find("Member " .. i)
      local an = anchors[memberRoom(i)] or anchors["rest"]
      if m and an then
        local ang = i * 2.1
        m.position = an.position + Vector3(math.cos(ang) * 0.9, 0, math.sin(ang) * 0.9)
      end
    end
  end
end
