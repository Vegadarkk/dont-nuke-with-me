-- MikkoRoom: Mikko's sealed inner room in Valve Vault 9 (quest chain step 2, "Mikko's safe").
-- The steel door opens once backup power is restored (VaultPower calls setPowered). The safe takes
-- a 4-digit code typed with the number keys + Enter in its close-up; the code is the valve tags
-- circled in Mikko's valve logbook, read in the order of the Kitsap branch on the wall pipeline map.
-- Inside: $800, 2 antibiotic courses, 1 box of 14 iodide tablets, Mikko's notebook, the sat phone
-- (dead battery) and a sealed note. Also turns the room labels toward the camera.
-- System: Mikko's bunker (Valve Vault 9) - quest chain
-- Inputs (inspector properties): door (GameObject), labels (GameObject)
-- API (functions other scripts call): isOpen, setPowered, openSafe, safeOpened
-- Events / hooks: InspectionView owner "vault_safe" (hit:open, number keys)
-- Talks to: ClueManager, GameConfig, Hud, InspectionView, Inventory, Localization, MoneyManager, SessionState
-- Config keys read: tune("mikko").safeCode
-- Session keys (SessionState): mikko.power, mikko.safe, mikko.safecode, quest.safe, quest.signal
properties = {
  door = { type = GameObject },
  labels = { type = GameObject },
}
local view, hud, loc, state, inv, money, clues, T
local doorY0 = 0
local opened = false
local camT
local typed = ""
local function L(k) return if loc then loc.t(k) else k end
local function F(k, a) return if loc then loc.f(k, a) else k end
local function sub(k, d) if hud then hud.showSubtitle(L(k), d or 4) end end
local function quest(id, v)
  if not state then return end
  local cur = state.get("quest." .. id)
  if cur == "done" or cur == v then return end
  state.set("quest." .. id, v)
  if hud then hud.showToast(F(if v == "done" then "quest.doneT" else "quest.new", L("quest." .. id))) end
end
local function setOpen(v)
  opened = v
  if self.door then
    local p = self.door.transform.localPosition
    self.door.transform.localPosition = Vector3(p.x, if v then doorY0 + 2.4 else doorY0, p.z)
    local c = self.door:GetComponent("BoxCollider")
    if c then c.enabled = not v end
  end
end
function start()
  local s = go.Find("GameSession_Live")
  if not s then return end
  loc = s:GetComponent("Localization"); state = s:GetComponent("SessionState"); inv = s:GetComponent("Inventory")
  money = s:GetComponent("MoneyManager"); clues = s:GetComponent("ClueManager")
  local cfg = s:GetComponent("GameConfig"); T = cfg and cfg.tune("mikko")
  local h = s.transform:Find("Session UI/HUD")
  hud = h and h.gameObject:GetComponent("Hud")
  view = h and h:Find("PanelController").gameObject:GetComponent("InspectionView")
  if self.door then doorY0 = self.door.transform.localPosition.y end
  if state and state.get("mikko.power") == "1" then setOpen(true) end
  local cam = go.Find("Camera"); camT = cam and cam.transform
end
function isOpen() return opened end
function safeOpened() return state ~= nil and state.get("mikko.safe") == "1" end
function setPowered(v) if v and not opened then setOpen(true) end end
local function code() return tostring((T and T.safeCode) or "2947") end
function openSafe()
  if not opened then sub("vault.safe.locked", 5); return "locked" end
  if safeOpened() then sub("vault.safe.empty", 4); return "empty" end
  if state.get("mikko.safecode") ~= "1" then sub("vault.safe.code", 5); return "code" end
  state.set("mikko.safe", "1")
  if inv then
    inv.add("aaron", "antibiotics", 2); inv.add("aaron", "ki_pills", 1)
    inv.add("aaron", "mikko_notebook", 1); inv.add("aaron", "sat_phone", 1)
  end
  if money then money.add(800, "mikko_safe") end
  if clues then clues.add("mikko_safe"); clues.add("mikko_note") end
  quest("safe", "done"); quest("signal", "found")
  if hud then hud.showCard(L("mikko.note.t"), L("mikko.note.b"), L("vault.safe.ok"), "ok") end
  return "ok"
end
function update()
  if view and view.getOwner() == "vault_safe" then
    if opened and not safeOpened() and state.get("mikko.safecode") ~= "1" then
      local changed = false
      for d = 0, 9 do if (Input.GetKeyDown(tostring(d)) or Input.GetKeyDown("Keypad" .. d)) and #typed < 4 then typed = typed .. d; changed = true end end
      if Input.GetKeyDown("Backspace") and #typed > 0 then typed = string.sub(typed, 1, #typed - 1); changed = true end
      if changed and hud then hud.showSubtitle(L("pad.dial") .. " " .. typed .. string.rep("_", 4 - #typed), 3) end
      if Input.GetKeyDown("Return") or Input.GetKeyDown("KeypadEnter") then
        if typed == code() then state.set("mikko.safecode", "1"); sub("pad.open", 3); openSafe()
        else sub("pad.wrong", 2) end
        typed = ""
      end
    end
    local e = view.consumeEvent()
    while e ~= "" do
      if e == "hit:open" then openSafe() end
      e = view.consumeEvent()
    end
  else
    typed = ""
  end
  if self.labels and camT then
    local r = camT.rotation
    for i = 0, self.labels.transform.childCount - 1 do self.labels.transform:GetChild(i).rotation = r end
  end
end
