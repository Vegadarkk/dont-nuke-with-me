-- PumpView: the fire engine's pump panel. Its tank holds about 2,000 L of clean but untreated
-- water. With the truck key, the pump fills Aaron's empty containers; chlorine tablets (one per
-- 80 L) make it safe after a 30-minute wait. Untreated water can also be boiled in the shelter.
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Clues & puzzles
-- Inputs (inspector properties): none
-- API (functions other scripts call): none
-- Events / hooks: none
-- Talks to: Hud, InspectionView, Inventory, Localization, SessionState, TimeManager
-- Config keys read: none
-- Session keys (SessionState): fire.tank, key.firetruck
-- ──────────────────────────────────────────────────
properties = { ownerName = { type = string, default = "fire_pump" }, tankLitres = { type = Float, default = 2000 } }
local view, state, hud, loc, inv, tm
local function L(k) return if loc then loc.t(k) else k end
local function setup()
  local s = go.Find("GameSession_Live")
  if not s then return end
  state = s:GetComponent("SessionState"); loc = s:GetComponent("Localization"); inv = s:GetComponent("Inventory"); tm = s:GetComponent("TimeManager")
  local h = s.transform:Find("Session UI/HUD")
  hud = h and h.gameObject:GetComponent("Hud")
  view = h and h:Find("PanelController").gameObject:GetComponent("InspectionView")
end

function start() setup() end
local function tank() return tonumber(state.get("fire.tank") or self.tankLitres) or 0 end
function update()
  if not view or view.getOwner() ~= self.ownerName then return end
  local e = view.consumeEvent()
  while e ~= "" do
    if e == "hit:pump" then
      if not state.get("key.firetruck") then hud.showSubtitle(L("pump.nokey"), 3)
      else
        local n = math.min(inv.count("aaron", "empty_container"), math.floor(tank() / 20))
        if n <= 0 then hud.showSubtitle(if tank() < 20 then L("pump.emptyTank") else L("pump.noContainer"), 3)
        else
          inv.remove("aaron", "empty_container", n); inv.add("aaron", "raw_water", n)
          state.set("fire.tank", tank() - n * 20)
          hud.showSubtitle(string.format(L("pump.filled"), n * 20, tank()), 4)
        end
      end
    elseif e == "hit:chlorine" then
      local raw = inv.count("aaron", "raw_water")
      if raw <= 0 then hud.showSubtitle(L("pump.noRaw"), 3)
      else
        local tabsNeeded = math.ceil(raw / 4)
        local tabs = math.min(inv.count("aaron", "chlorine_tabs"), tabsNeeded)
        if tabs <= 0 then hud.showSubtitle(L("pump.noTabs"), 3)
        else
          local treated = math.min(raw, tabs * 4)
          inv.remove("aaron", "chlorine_tabs", tabs); inv.remove("aaron", "raw_water", treated); inv.add("aaron", "water_jug", treated)
          tm.skipMinutes(30)
          hud.showSubtitle(string.format(L("pump.treated"), treated * 20, tabs), 5)
        end
      end
    end
    e = view.consumeEvent()
  end
end
