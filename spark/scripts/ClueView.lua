-- ClueView: a document close-up with a lockable compartment, for any building. The board shows a
-- detailed document (Localization <docKey>.t / .b, %s = a 4-digit code kept in SessionState codeKey);
-- clicking it reads it (docEffects once). The compartment (hs_box) opens per boxLock: none, code (type the
-- 4 digits + Enter), key (boxKey item in the bag) or pick (pick gun slow and silent / crowbar fast and loud,
-- timed by InteractionManager); a second click takes the contents (paid before the strike when price > 0,
-- otherwise theft: stealKarma, suspicion, stealFaction).
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Clues & puzzles
-- Inputs (inspector properties): ownerName, docKey, codeKey, docEffects, boxLock, boxKey, contents, price,
--   stealKarma, suspicion, stealFaction, docText (GameObject), boxLabel (GameObject)
-- API (functions other scripts call): getStatus, getCode
-- Events / hooks: InspectionView events hit:doc, hit:box
-- Talks to: InspectionView, InteractionManager, Inventory, MoneyManager, ClueManager, KarmaManager,
--   FactionManager, PersuasionManager, SessionState, TimeManager, Localization, Hud
-- Config keys read: none
-- Session keys (SessionState): cv.<owner>.read, cv.<owner>.open, cv.<owner>.taken, <codeKey>, knows.<codeKey>,
--   tool.<name> and state:<key> from contents/docEffects
-- ──────────────────────────────────────────────────
properties = {
  ownerName = { type = string, default = "" },
  docKey = { type = string, default = "" },
  codeKey = { type = string, default = "" },
  docEffects = { type = string, default = "" },   -- clue:<id>, flag:<id>, item:<id>:<n>, state:<key>
  boxLock = { type = string, default = "none" },  -- none | code | key | pick
  boxKey = { type = string, default = "" },
  contents = { type = string, default = "" },     -- cash:<n>, <item>:<n>, tool.<name>:1, clue:<id>, flag:<id>, state:<key>
  price = { type = int, default = 0 },
  stealKarma = { type = int, default = 0 },
  suspicion = { type = int, default = 0 },
  stealFaction = { type = string, default = "" }, -- <faction>:<trust change> when stolen before the strike
  docText = { type = GameObject },
  boxLabel = { type = GameObject },
}
local view, state, hud, loc, inv, money, clues, karma, tm, session
local typed = ""
local pending = false
local refreshT = 0
local function L(k) return if loc then loc.t(k) else k end
local function K(k) return "cv." .. self.ownerName .. "." .. k end
local function im() local gm = go.Find("Game Managers"); return gm and gm:GetComponent("InteractionManager") end
local function beforeStrike() return tm ~= nil and tm.getElapsedMinutes() < tm.strikeMin() end
function getCode()
  if self.codeKey == "" or not state then return "" end
  local c = state.get(self.codeKey)
  if not c then c = tostring(math.random(1000, 9999)); state.set(self.codeKey, c) end
  return tostring(c)
end
function getStatus()
  if not state then return "" end
  return (if state.get(K("read")) then "read" else "-") .. "|" .. (if state.get(K("open")) then "open" else "locked") .. "|" .. (if state.get(K("taken")) then "taken" else "full")
end
-- apply "kind:id[:n]" entries (contents or docEffects)
local function apply(list)
  local got = {}
  for e in string.gmatch(list, "[^,]+") do
    local a, b, c = string.match(e, "^([^:]+):?([^:]*):?(.*)$")
    if a == "cash" then if money then money.add(tonumber(b) or 0, "loot") end; table.insert(got, "$" .. b)
    elseif a == "clue" then if clues then clues.add(b) end
    elseif a == "flag" then if clues then clues.setFlag(b) end
    elseif a == "state" then if state then state.set(b, true) end
    elseif a == "item" then if inv then inv.add("aaron", b, tonumber(c) or 1) end; table.insert(got, L("item." .. b))
    elseif string.sub(a, 1, 5) == "tool." then if state then state.set(a, true) end; table.insert(got, L("cv." .. a))
    elseif a and a ~= "" then if inv then inv.add("aaron", a, tonumber(b) or 1) end; table.insert(got, (tonumber(b) or 1) .. " x " .. L("item." .. a)) end
  end
  return table.concat(got, ", ")
end
local function refresh()
  if self.docText then
    local wt = self.docText:GetComponent("WorldText")
    local body = L(self.docKey .. ".b")
    if self.codeKey ~= "" then body = string.format(body, getCode()) end
    if wt then wt.text = "<b>" .. L(self.docKey .. ".t") .. "</b>\n\n" .. body end
  end
  if self.boxLabel then
    local wt = self.boxLabel:GetComponent("WorldText")
    local s
    if state.get(K("taken")) then s = L("cv.empty")
    elseif state.get(K("open")) then s = if self.price > 0 and beforeStrike() then string.format(L("cv.forSale"), self.price) else L("cv.open")
    elseif self.boxLock == "code" then s = L("cv.code") .. "  " .. typed .. string.rep("_", 4 - #typed)
    elseif self.boxLock == "key" then s = L("cv.keyLock")
    elseif self.boxLock == "pick" then s = L("cv.locked")
    else s = L("cv.closed") end
    if wt then wt.text = s end
  end
end
function start()
  session = go.Find("GameSession_Live")
  if not session then return end
  state = session:GetComponent("SessionState"); loc = session:GetComponent("Localization"); inv = session:GetComponent("Inventory")
  money = session:GetComponent("MoneyManager"); clues = session:GetComponent("ClueManager"); karma = session:GetComponent("KarmaManager")
  tm = session:GetComponent("TimeManager")
  local h = session.transform:Find("Session UI/HUD")
  hud = h and h.gameObject:GetComponent("Hud")
  view = h and h:Find("PanelController").gameObject:GetComponent("InspectionView")
  refresh()
end
local function say(t, s) if hud then hud.showSubtitle(t, s or 3) end end
local function openBox() state.set(K("open"), true); say(L("cv.opened")); refresh() end
local function take()
  if self.price > 0 and beforeStrike() then
    if not money or money.getBalance() < self.price then say(L("cv.noMoney")); return end
    money.spend(self.price)
  elseif beforeStrike() then
    if karma and self.stealKarma ~= 0 then karma.AddKarma(self.stealKarma, "took from " .. self.ownerName, false) end
    local pers = session:GetComponent("PersuasionManager"); if pers and self.suspicion > 0 then pers.addSuspicion(self.suspicion) end
    local f, n = string.match(self.stealFaction, "^([^:]+):(-?%d+)$")
    local fm = session:GetComponent("FactionManager"); if f and fm then fm.add(f, tonumber(n), false) end
  end
  state.set(K("taken"), true)
  say(string.format(L("cv.took"), apply(self.contents)), 4)
  refresh()
end
function update()
  if pending then
    local m = im(); local r = m and m.lockResult("cv_" .. self.ownerName) or "interrupted"
    if r == "picked" or r == "forced" then pending = false; openBox()
    elseif r ~= "running" then pending = false end
  end
  if not view or view.getOwner() ~= self.ownerName then typed = ""; return end
  refreshT -= Time.unscaledDeltaTime
  if refreshT <= 0 then refreshT = 1; refresh() end
  -- the code lock: digits + Enter while the close-up is open
  if self.boxLock == "code" and not state.get(K("open")) then
    local changed = false
    for d = 0, 9 do if (Input.GetKeyDown(tostring(d)) or Input.GetKeyDown("Keypad" .. d)) and #typed < 4 then typed = typed .. d; changed = true end end
    if Input.GetKeyDown("Backspace") and #typed > 0 then typed = string.sub(typed, 1, #typed - 1); changed = true end
    if Input.GetKeyDown("Return") or Input.GetKeyDown("KeypadEnter") then
      if typed == getCode() then typed = ""; openBox() else typed = ""; say(L("cv.wrong"), 2) end
      changed = true
    end
    if changed then refresh() end
  end
  local e = view.consumeEvent()
  while e ~= "" do
    if e == "hit:doc" then
      if not state.get(K("read")) then
        state.set(K("read"), true)
        if self.codeKey ~= "" then state.set("knows." .. self.codeKey, true) end
        local got = apply(self.docEffects)
        if got ~= "" then say(string.format(L("cv.took"), got), 4) else say(L(self.docKey .. ".s"), 5) end
      else say(L(self.docKey .. ".s"), 5) end
    elseif e == "hit:box" then
      if state.get(K("taken")) then say(L("cv.empty"), 2)
      elseif state.get(K("open")) then take()
      elseif self.boxLock == "none" then openBox()
      elseif self.boxLock == "code" then say(L("cv.typeCode"), 3)
      elseif self.boxLock == "key" then
        if inv and inv.count("aaron", self.boxKey) > 0 then openBox() else say(string.format(L("cv.needKey"), L("item." .. self.boxKey)), 3) end
      elseif self.boxLock == "pick" then
        local kind = if state.get("tool.pickgun") then "pick" elseif state.get("tool.crowbar") then "force" else nil
        local m = im()
        local p = go.transform.position
        if kind and m and m.startLock(kind, "cv_" .. self.ownerName, p.x, p.y, p.z) then pending = true; view.close()
        else say(L("cv.needTool"), 3) end
      end
    end
    e = view.consumeEvent()
  end
end
