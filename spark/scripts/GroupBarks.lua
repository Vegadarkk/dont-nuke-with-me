-- GroupBarks: Aaron's people in the shelter comment now and then on hunger (no ready food), cold (generator
-- off), fear (first days, iodine alert) or say something calm. Speech bubbles through Barks (faction "group").
-- Talks to: ShelterSim (stocks, generator, day), BunkerRooms (the "Member i" objects), Barks.
local t = 15
function update()
  t -= Time.unscaledDeltaTime   -- real seconds, whatever the shelter speed
  if t > 0 then return end
  t = 25 + math.random() * 20
  local s = go.Find("GameSession_Live")
  local b = s and s:GetComponent("Barks")
  local sim = go:GetComponent("ShelterSim")
  local br = go:GetComponent("BunkerRooms")
  if not b or not sim then return end
  local root = br and br.people
  local picks = {}
  for i = 2, math.min(8, sim.memberCount()) do   -- member 1 is Aaron
    local m = root and root.transform:Find("Member " .. i)
    local o = if m then m.gameObject else go.Find("Member " .. i)
    if o and o.activeInHierarchy then table.insert(picks, o) end   -- dead or absent members are hidden
  end
  if #picks == 0 then return end
  local topic = "calm"
  if sim.pool_("foodReady") <= 0 then topic = "hunger"
  elseif not sim.isGenOn() then topic = "cold"
  elseif sim.getDay() <= 3 or sim.kiAlertActive() then topic = "fear" end
  if b.say(picks[math.random(1, #picks)], "group", topic, false) then Debug.Log("GroupBarks: " .. topic) end
end
