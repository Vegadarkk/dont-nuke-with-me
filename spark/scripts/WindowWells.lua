-- WindowWells: the three window wells of Hannah's basement (the "house basement" shelter). In each
-- well's close-up (InspectionView owners "hh_well1".."hh_well3", hotspot hs_seal) Aaron seals it with
-- 1 plywood sheet plus 2 sandbags, or plywood plus dirt banked with a shovel from the yard. Each
-- sealed well adds wellSealPF to the shelter's protection factor (ShelterManager.pf).
-- System: Shelters
-- Inputs (inspector properties): boards (parent of "Sealed 1".."Sealed 3", shown once sealed)
-- API (functions other scripts call): sealedCount
-- Events / hooks: InspectionView event hit:seal
-- Talks to: GameConfig, Hud, InspectionView, Inventory, Localization, SessionState
-- Config keys read: wellSealPF
-- Session keys (SessionState): hh.well.1, hh.well.2, hh.well.3
properties = {
  boards = { type = GameObject },
}
local view, hud, loc, state, inv, cfg
local last = ""
local function L(k) return if loc then loc.t(k) else k end
local function F(k, ...) return if loc then loc.f(k, ...) else k end
local function sub(t, d) if hud then hud.showSubtitle(t, d or 5) end end
function sealedCount()
  local n = 0
  for i = 1, 3 do if state and state.get("hh.well." .. i) == "1" then n += 1 end end
  return n
end
local function refresh()
  if not self.boards or not state then return end
  for i = 1, 3 do
    local b = self.boards.transform:Find("Sealed " .. i)
    if b then b.gameObject:SetActive(state.get("hh.well." .. i) == "1") end
  end
end
function start()
  local s = go.Find("GameSession_Live")
  if not s then return end
  loc = s:GetComponent("Localization"); state = s:GetComponent("SessionState"); inv = s:GetComponent("Inventory"); cfg = s:GetComponent("GameConfig")
  local h = s.transform:Find("Session UI/HUD")
  hud = h and h.gameObject:GetComponent("Hud")
  view = h and h:Find("PanelController").gameObject:GetComponent("InspectionView")
  refresh()
end
local function seal(i, how)
  state.set("hh.well." .. i, "1")
  refresh()
  local per = (cfg and cfg.num("wellSealPF")) or 10
  sub(F("well.sealed." .. how, tostring(sealedCount()), tostring(sealedCount() * per)), 7)
end
function update()
  if not view or not state then return end
  local owner = view.getOwner()
  local i = tonumber(string.match(owner, "^hh_well(%d)$") or "")
  if owner ~= last then
    last = owner
    if i then sub(L(if state.get("hh.well." .. i) == "1" then "well.done" else "well.how"), 7) end
  end
  if not i then return end
  local e = view.consumeEvent()
  while e ~= "" do
    if e == "hit:seal" then
      if state.get("hh.well." .. i) == "1" then sub(L("well.done"))
      elseif inv.count("aaron", "plywood_sheet") < 1 then sub(L("well.noply"))
      elseif inv.count("aaron", "sandbag") >= 2 then inv.remove("aaron", "plywood_sheet", 1); inv.remove("aaron", "sandbag", 2); seal(i, "bags")
      elseif inv.count("aaron", "shovel") >= 1 then inv.remove("aaron", "plywood_sheet", 1); seal(i, "dirt")
      else sub(L("well.nofill")) end
    end
    e = view.consumeEvent()
  end
end
