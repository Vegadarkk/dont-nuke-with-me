-- AsthmaManager: Diana's asthma outside the shelter. During the city week (once Hannah has
-- entrusted her to Aaron) and on outings she joins, attacks come from dust (wind), smoke (the
-- city burning in the last days) and stress (panic). An attack gives 15 real seconds: a puff of
-- the rescue inhaler (200 puffs a canister) or calming her (works half the time); untreated, she
-- loses 35 health, kept in the session for the shelter.
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Health conditions
-- Inputs (inspector properties): none
-- API (functions other scripts call): puffs, health, triggerAttack
-- Events / hooks: none
-- Talks to: Hud, Inventory, ListPanel, Localization, PersuasionManager, SessionState, TensionManager,
--   TimeManager, WeatherManager
-- Config keys read: none
-- Session keys (SessionState): diana.health, outing.diana, rescue.puffs
-- ──────────────────────────────────────────────────
local state, inv, pers, tm, ten, weather, loc, hud, lp
local t = 0
local attackT = -1
local lastMin = 0

local function L(k) return if loc then loc.t(k) else k end
local function dianaWith()
  local s = SceneManager.GetActiveScene().name
  if s == "Scene" then return pers ~= nil and pers.attitude("hannah") == "convinced" and tm.getStrikeMinutesLeft() > 0 end
  if s == "Outing" then return state.get("outing.diana") == true end
  return false
end
local function canisters() return inv.count("aaron", "rescue_inhaler") + inv.count("home", "rescue_inhaler") end
function puffs()
  local p = tonumber(state.get("rescue.puffs") or -1) or -1
  if p < 0 then p = if canisters() > 0 then 200 else 0 end
  return p
end
function health() return tonumber(state.get("diana.health") or 100) or 100 end

function start()
  state = go:GetComponent("SessionState"); inv = go:GetComponent("Inventory"); pers = go:GetComponent("PersuasionManager"); tm = go:GetComponent("TimeManager")
  ten = go:GetComponent("TensionManager"); weather = go:GetComponent("WeatherManager"); loc = go:GetComponent("Localization")
  local h = go.transform:Find("Session UI/HUD")
  hud = h and h.gameObject:GetComponent("Hud")
  local pc = h and h:Find("PanelController")
  lp = pc and pc.gameObject:GetComponent("ListPanel")
  lastMin = tm.getElapsedMinutes()
end

local function refresh()
  lp.setSubtitle("Diana"); lp.hideRowsFrom(1)
  lp.setInfo(string.format(L("asth.info"), math.ceil(attackT)))
  lp.setButton(1, string.format(L("asth.rescue"), puffs())); lp.setButton(2, L("asth.calm")); lp.setButton(3, ""); lp.setButton(4, "")
end
function triggerAttack()
  if attackT >= 0 or not lp then return end
  attackT = 15
  lp.open("asthma", L("asth.title")); refresh()
end
local function resolve(how)
  local ok = false
  if how == "rescue" and puffs() > 0 then
    ok = true
    local p = puffs() - 1
    if p <= 0 then if not inv.remove("aaron", "rescue_inhaler", 1) then inv.remove("home", "rescue_inhaler", 1) end; p = if canisters() > 0 then 200 else 0 end
    state.set("rescue.puffs", p)
  elseif how == "calm" then ok = math.random() < 0.5 end
  if not ok then state.set("diana.health", math.max(0, health() - 35)) end
  if hud then hud.showSubtitle(L(if ok then "asth.ok" else "asth.bad"), 3) end
  attackT = -1
  lp.close()
end

function update()
  if not state then return end
  if attackT >= 0 then
    attackT -= Time.unscaledDeltaTime
    local e = lp.consumeEvent()
    if e == "btn:1" then resolve("rescue") elseif e == "btn:2" or attackT <= 0 then resolve(if e == "btn:2" then "calm" else "none") else refresh() end
    return
  end
  local now = tm.getElapsedMinutes()
  local dm = now - lastMin
  lastMin = now
  if dm <= 0 or dm > 120 or not dianaWith() then return end
  -- risk per game hour: base, dust (wind), smoke (last days in the city), stress (panic), outside after the strike
  local s = SceneManager.GetActiveScene().name
  local perHour = 0.004
  if weather then perHour += math.max(0, weather.getWindSpeed() - 20) / 2000 end
  if s == "Scene" and tm.getDaysElapsed() >= 5 then perHour += 0.01 end
  if ten then perHour += ten.getPanic() / 10000 end
  if s == "Outing" then perHour += 0.05 end
  if math.random() < perHour * dm / 60 then triggerAttack() end
end
