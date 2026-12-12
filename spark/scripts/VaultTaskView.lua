-- VaultTaskView: one preparation station in Valve Vault 9, seen in close-up. Clicking the station's
-- hotspot (hs_do) does the task if Aaron brought what it needs, and says what is missing if not.
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Mikko's bunker (Valve Vault 9)
-- Inputs (inspector properties): taskId (string), ownerName (string), doneMarker (GameObject)
-- API (functions other scripts call): none
-- Events / hooks: none
-- Talks to: BunkerPrep, GameConfig, Hud, InspectionView, Localization
-- Config keys read: none
-- Session keys (SessionState): none
-- ──────────────────────────────────────────────────
properties = {
  taskId = { type = string, default = "farm" },
  ownerName = { type = string, default = "vault_farm" },
  doneMarker = { type = GameObject },     -- shown once the task is done (a lamp, a full tank...)
}
local view, prep, hud, loc, cfg
local wasOpen = false
local function L(k) return if loc then loc.t(k) else k end
local function names(list)
  local out = {}
  for id in string.gmatch(list, "[^,]+") do table.insert(out, cfg.item(id) or id) end
  return table.concat(out, ", ")
end
function start()
  local s = go.Find("GameSession_Live")
  if not s then return end
  prep = s:GetComponent("BunkerPrep"); loc = s:GetComponent("Localization"); cfg = s:GetComponent("GameConfig")
  local h = s.transform:Find("Session UI/HUD")
  hud = h and h.gameObject:GetComponent("Hud")
  view = h and h:Find("PanelController").gameObject:GetComponent("InspectionView")
  if self.doneMarker then self.doneMarker:SetActive(prep.isDone(self.taskId)) end
end
function update()
  if not view then return end
  local open = view.getOwner() == self.ownerName
  if open and not wasOpen and hud then
    local status = if prep.isDone(self.taskId) then L("vault.done") elseif prep.missing(self.taskId) ~= "" then L("vault.need") .. " " .. names(prep.missing(self.taskId)) else L("vault.ready")
    hud.showSubtitle(L("vault." .. self.taskId) .. "  ·  " .. status, 6)
  end
  wasOpen = open
  if not open then return end
  local e = view.consumeEvent()
  while e ~= "" do
    if e == "hit:do" then
      local r = prep.doTask(self.taskId)
      if r == "ok" and self.doneMarker then self.doneMarker:SetActive(true) end
      if hud then hud.showSubtitle(if r == "missing" then L("vault.need") .. " " .. names(prep.missing(self.taskId)) else L(if r == "ok" then "vault.r.ok." .. self.taskId else "vault.r." .. r), 5) end
    end
    e = view.consumeEvent()
  end
end
