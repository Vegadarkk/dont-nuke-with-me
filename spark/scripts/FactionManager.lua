-- FactionManager: Aaron's standing with each faction (-100..100), kept in the session.
-- Standing drives trade prices, ambushes in a faction's zone and how often looters attack the
-- shelter. Siding with the looters' takeover is a full path: a pariah to every other survivor
-- (no trades, no help, no refugees, karma down) but looters stop attacking the shelter.
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Karma & factions
-- Inputs (inspector properties): none
-- API (functions other scripts call): get, add, list, isLooterPath, joinLooters, helpLooters, trust,
--   priceMult, refusesTrade, ambushChance, attackMult
-- Events / hooks: none
-- Talks to: ClueManager, Hud, KarmaManager, Localization, SessionState
-- Config keys read: none
-- Session keys (SessionState): fac.
-- ──────────────────────────────────────────────────
local FACTIONS = { "bikers", "looters", "neighbors", "medics", "community" }
local START = { bikers = 0, looters = -20, neighbors = 0, medics = 0, community = 0 }
local state, karma, cm, hud, loc

local function L(k) return if loc then loc.t(k) else k end
function start()
  state = go:GetComponent("SessionState"); karma = go:GetComponent("KarmaManager"); cm = go:GetComponent("ClueManager"); loc = go:GetComponent("Localization")
  local h = go.transform:Find("Session UI/HUD")
  hud = h and h.gameObject:GetComponent("Hud")
end

function get(id)
  local v = state and state.get("fac." .. id)
  if v == nil then return START[id] or 0 end
  return tonumber(v) or 0
end
function add(id, n, quiet)
  if not state then return end
  state.set("fac." .. id, math.clamp(get(id) + n, -100, 100))
  if not quiet and hud and math.abs(n) >= 10 then hud.showToast(string.format(L(if n > 0 then "fac.up" else "fac.down"), L("fac.n." .. id))) end
end
function list()
  local out = {}
  for _, id in ipairs(FACTIONS) do table.insert(out, id .. ":" .. math.floor(get(id))) end
  return table.concat(out, ",")
end

function isLooterPath() return cm ~= nil and cm.getFlag("looter_path") end
-- joining the looters' takeover of the city
function joinLooters()
  if isLooterPath() then return end
  cm.setFlag("looter_path")
  add("looters", 70, true)
  for _, id in ipairs({ "community", "neighbors", "medics" }) do add(id, -80, true) end
  add("bikers", -50, true)
  if karma then karma.AddKarma(-30, "joined the looters", false) end
  if hud then hud.showToast(L("fac.joined")) end
end
-- guiding a raid / selling information about other survivors
function helpLooters(n)
  add("looters", n or 10, true); add("community", -(n or 10), true)
  if karma then karma.AddKarma(-5, "helped a looter raid", false) end
end

-- 0..1 trust for trades and help (community and zone groups also weigh karma)
function trust(id)
  if isLooterPath() and id ~= "looters" then return 0 end
  local k = if karma then karma.getValue() else 0
  local w = if id == "looters" or id == "bikers" then 0 else k / 100
  return math.clamp(0.4 + get(id) / 100 + w * 0.5, 0, 1)
end
-- price multiplier on what a faction asks: 0.8 (friends) .. 1.6 (enemies)
function priceMult(id) return 1.6 - trust(id) * 0.8 end
function refusesTrade(id) return (isLooterPath() and id ~= "looters") or get(id) <= -60 end
function ambushChance(id) return math.clamp(0.3 - get(id) / 200, 0, 0.6) end
-- looter attacks on the shelter: never on the looter path, up to 3x when they hate us
function attackMult()
  if isLooterPath() then return 0 end
  return math.clamp(1 - get("looters") / 50, 0.3, 3)
end
