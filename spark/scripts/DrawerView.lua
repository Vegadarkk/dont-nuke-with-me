-- DrawerView: a locked desk drawer in close-up. A crowbar opens it loudly (noise ring, nearby
-- enemies hear it), the locksmith's pick gun opens it silently but slowly (timed by InteractionManager.startLock,
-- interrupted if seen). Inside: a notebook with a code.
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Clues & puzzles
-- Inputs (inspector properties): ownerName (string), codeKey (string), notebook (GameObject)
-- API (functions other scripts call): none
-- Events / hooks: none
-- Talks to: Hud, InspectionView, KarmaManager, Localization, SessionState, StealthManager
-- Config keys read: none
-- Session keys (SessionState): knows., open., tool.crowbar, tool.pickgun
-- ──────────────────────────────────────────────────
properties = {
  ownerName = { type = string, default = "pharm_drawer" },
  codeKey = { type = string, default = "code.pharmacy" },   -- where the code is kept in the session
  notebook = { type = GameObject },                         -- hs_notebook, shown once the drawer is open
}
local view, state, hud, loc, stealth, karma
local open = false
local pending = false   -- a timed pick or force is running (InteractionManager.startLock)
local function im() local gm = go.Find("Game Managers"); return gm and gm:GetComponent("InteractionManager") end
local function L(k) return if loc then loc.t(k) else k end
local function code()
  local c = state.get(self.codeKey)
  if not c then c = tostring(math.random(1000, 9999)); state.set(self.codeKey, c) end
  return tostring(c)
end
function start()
  local s = go.Find("GameSession_Live")
  if not s then return end
  state = s:GetComponent("SessionState"); loc = s:GetComponent("Localization"); stealth = s:GetComponent("StealthManager"); karma = s:GetComponent("KarmaManager")
  local h = s.transform:Find("Session UI/HUD")
  hud = h and h.gameObject:GetComponent("Hud")
  view = h and h:Find("PanelController").gameObject:GetComponent("InspectionView")
  open = state.get("open." .. self.ownerName) == true
  if self.notebook then self.notebook:SetActive(open) end
end
function update()
  if pending then
    local m = im(); local r = m and m.lockResult(self.ownerName) or "interrupted"
    if r == "picked" or r == "forced" then
      pending = false; open = true
      state.set("open." .. self.ownerName, true); if self.notebook then self.notebook:SetActive(true) end
      hud.showSubtitle(L(if r == "picked" then "drw.picked" else "drw.forced"), 3)
    elseif r ~= "running" then pending = false end
  end
  if not view or view.getOwner() ~= self.ownerName then return end
  local e = view.consumeEvent()
  while e ~= "" do
    if e == "hit:drawer" and not open then
      -- pick gun: slow and silent; crowbar: fast and loud (timed by InteractionManager, interrupted if seen)
      local kind = if state.get("tool.pickgun") then "pick" elseif state.get("tool.crowbar") then "force" else nil
      local m = im()
      if kind and m then
        local p = go.transform.position
        if m.startLock(kind, self.ownerName, p.x, p.y, p.z) then pending = true; view.close() end
      else hud.showSubtitle(L("drw.locked"), 3) end
    elseif e == "hit:notebook" and open then
      hud.showSubtitle(string.format(L("drw.code"), code()), 6)
      state.set("knows." .. self.codeKey, true)
    end
    e = view.consumeEvent()
  end
end
