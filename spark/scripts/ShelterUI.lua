-- ShelterUI: at each shelter site: protection, room, requirements; choose it, dig the garden
-- bunker, and seal yourselves in before the strike (from Sept 20, noon).
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Shelter choice & move-in
-- Inputs (inspector properties): none
-- API (functions other scripts call): open
-- Events / hooks: none
-- Talks to: GameConfig, Inventory, ListPanel, Localization, PersuasionManager, ShelterManager, StrikeDirector,
--   TimeManager
-- Config keys read: none
-- Session keys (SessionState): none
-- ──────────────────────────────────────────────────
local lp, sm, inv, loc, tm, strike, pers, cfg
local sid = ""
local msg = ""

local function L(k) return if loc then loc.t(k) else k end

local function supplies()
  local w, f = 0, 0
  for _, c in ipairs({ "aaron", "trunk", "home", "shelter" }) do
    if c ~= "trunk" or inv.hasCar() then
      for entry in string.gmatch(inv.list(c), "[^,]+") do
        local id, n = string.match(entry, "([^:]+):(%d+)")
        if id and cfg then w = w + (cfg.item(id, "water") or 0) * tonumber(n); f = f + (cfg.item(id, "food") or 0) * tonumber(n) end
      end
    end
  end
  return w, f
end

local function canSeal() return sm.getChosen() == sid and strike.minutesLeft() < 15 * 60 and not sm.isSealed() end

local function refresh()
  local ok = sm.available(sid)
  lp.setSubtitle(if sm.getChosen() == sid then L("sh.chosen") elseif ok then L("sh.available") else L("sh.need." .. sm.requirement(sid)))
  lp.setRow(1, L("sh.pf"), "x" .. sm.pf(sid))
  lp.setRow(2, L("sh.cap"), tostring(sm.cap(sid)))
  lp.setRow(3, L("sh.group"), tostring(sm.groupSize()))
  local w, f = supplies()
  lp.setRow(4, L("sh.water"), string.format("%d L", w))
  lp.setRow(5, L("sh.food"), string.format("%d", f))
  lp.setRow(6, L("sh.strike"), string.format("%d h", math.max(0, math.floor(strike.minutesLeft() / 60))))
  lp.hideRowsFrom(7)
  lp.setInfo(L("sh.d." .. sid) .. (if msg ~= "" then "\n" .. msg else ""))
  lp.setButton(1, if ok and sm.getChosen() ~= sid then L("sh.choose") else "")
  lp.setButton(2, if sid == "garden_bunker" and not sm.isDug() and sm.canDig() then L("sh.dig") else "")
  lp.setButton(3, if canSeal() then L("sh.seal") else "")
  lp.setButton(4, L("shop.close"))
end

function open(id, title) sid = id; msg = ""; lp.open("shelter", title); refresh() end

function start()
  local s = go.Find("GameSession_Live")
  if s then sm = s:GetComponent("ShelterManager"); inv = s:GetComponent("Inventory"); loc = s:GetComponent("Localization"); tm = s:GetComponent("TimeManager"); strike = s:GetComponent("StrikeDirector"); pers = s:GetComponent("PersuasionManager"); cfg = s:GetComponent("GameConfig") end
  lp = go:GetComponent("ListPanel")
end

function update()
  if not lp or lp.getOwner() ~= "shelter" then return end
  local e = lp.consumeEvent()
  while e ~= "" do
    if e == "close" or e == "btn:4" then lp.close(); return end
    if e == "btn:1" and sm.choose(sid) then msg = L("sh.choseMsg") end
    if e == "btn:2" and sid == "garden_bunker" then if sm.dig() then msg = L("sh.dug") end end
    if e == "btn:3" and canSeal() then sm.choose(sid); sm.seal(); msg = L("sh.sealed"); lp.close(); return end
    refresh()
    e = lp.consumeEvent()
  end
end
