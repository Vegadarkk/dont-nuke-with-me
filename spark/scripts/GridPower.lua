-- GridPower: the city's mains electricity. It is up until the strike and dead from the strike on (grid and EMP).
-- This script puts out every mains light of the scene (tags InteriorLight and LiteLight) when the grid dies; street
-- lamps go out through DayNightCycle. Lights with their own source stay: everything under "Valve Vault 9 Interior"
-- (generator / solar, VaultPower), everything under "Interior - Hospital" (backup generator, HospitalPower) and flashlights. Other rules read the same moment from TimeManager: the wall
-- charger (PhoneManager), elevators, plugged monitors (Interactable) and TVs (NewsTV).
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Strike & fallout
-- Inputs (inspector properties): none
-- API (functions other scripts call): isUp, mainsLights, litMains
-- Events / hooks: none
-- Talks to: TimeManager
-- Config keys read: none
-- Session keys (SessionState): none
-- ──────────────────────────────────────────────────
local tm
local lights = {}     -- { light, orig }: orig = authored intensity
local up = nil
local timer = 0

local function ownPower(t)
  if t.name == "Flashlight" then return true end
  local p = t
  for _ = 1, 12 do
    if p == nil or p.gameObject == nil then break end
    if p.name == "Valve Vault 9 Interior" or p.name == "Interior - Hospital" then return true end
    p = p.parent
  end
  return false
end
local function gather(tag)
  local n = go.GetGameObjectWithTagCount(tag)
  for i = 0, n - 1 do
    local o = go.GetGameObjectWithTagAt(tag, i)
    local l = o and o:GetComponent("Light")
    if l and not ownPower(o.transform) then table.insert(lights, { light = l, orig = l.intensity }) end
  end
end

function start()
  local s = go.Find("GameSession_Live")
  tm = s and s:GetComponent("TimeManager")
  gather("InteriorLight")
  gather("LiteLight")
end

function isUp() return tm == nil or tm.getStrikeMinutesLeft() > 0 end
function mainsLights() return #lights end
function litMains() local n = 0; for _, e in ipairs(lights) do if e.light.intensity > 0.01 then n += 1 end end; return n end

function update()
  timer -= Time.unscaledDeltaTime
  if timer > 0 then return end
  timer = 1
  local now = isUp()
  if now ~= up then
    up = now
    for _, e in ipairs(lights) do e.light.intensity = if now then e.orig else 0 end
  end
end
