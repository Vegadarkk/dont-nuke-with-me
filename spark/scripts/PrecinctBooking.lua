-- PrecinctBooking: what an arrest does in the South Precinct. Aaron's belongings go into a property
-- bag, a patrol car brings him into the sally port, he is booked (photo, prints), spends the night
-- in a holding cell, and is released in the lobby with his property bag returned.
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Persuasion, police & arrest
-- Inputs (inspector properties): sallyPoint (GameObject), bookingPoint (GameObject), cellPoint (GameObject),
--   releasePoint (GameObject)
-- API (functions other scripts call): getPhase, propertyBag, arrest
-- Events / hooks: none
-- Talks to: Hud, Inventory, Localization, PlayerController, SessionState, TimeManager
-- Config keys read: none
-- Session keys (SessionState): police.property
-- ──────────────────────────────────────────────────
properties = {
  sallyPoint = { type = GameObject },
  bookingPoint = { type = GameObject },
  cellPoint = { type = GameObject },
  releasePoint = { type = GameObject },
}
local inv, state, tm, hud, loc
local seq = nil
local function L(k) return if loc then loc.t(k) else k end
function start()
  local s = go.Find("GameSession_Live")
  if not s then return end
  inv = s:GetComponent("Inventory"); state = s:GetComponent("SessionState"); tm = s:GetComponent("TimeManager"); loc = s:GetComponent("Localization")
  local h = s.transform:Find("Session UI/HUD"); hud = h and h.gameObject:GetComponent("Hud")
end
local function player() return go.Find("Player") end
local function put(pt)
  local p = player()
  if not p or not pt then return end
  local cc = p:GetComponent("CharacterController")
  if cc then cc.enabled = false end
  p.transform.position = pt.transform.position + Vector3(0, 0.1, 0)
  if cc then cc.enabled = true end
end
local function lock(v) local p = player(); local pc = p and p:GetComponent("PlayerController"); if pc then pc.setLocked(v) end end
function getPhase() return if seq then seq.p else 0 end
function propertyBag() return if state then (state.get("police.property") or "") else "" end
function arrest()
  if not inv then return end
  local list = inv.list("aaron")
  if state then state.set("police.property", list) end
  for e in string.gmatch(list, "[^,]+") do local id, n = string.match(e, "([^:]+):(%d+)"); if id then inv.remove("aaron", id, tonumber(n)) end end
  put(self.sallyPoint); lock(true)
  if hud then hud.showSubtitle(L("pd.sally"), 3) end
  seq = { t = 0, p = 1 }
end
-- second arrest: straight to a holding cell and kept there (the "jailed" ending follows)
function jail() seq = nil; put(self.cellPoint); lock(true) end
function update()
  if not seq then return end
  seq.t += Time.unscaledDeltaTime
  if seq.p == 1 and seq.t >= 2.5 then seq.p = 2; put(self.bookingPoint); if hud then hud.showSubtitle(L("pd.booking"), 3) end
  elseif seq.p == 2 and seq.t >= 5.5 then seq.p = 3; put(self.cellPoint); if tm then tm.skipMinutes(24 * 60) end; if hud then hud.showSubtitle(L("pd.cell"), 3) end
  elseif seq.p == 3 and seq.t >= 8.5 then
    put(self.releasePoint); lock(false)
    local list = propertyBag()
    for e in string.gmatch(list, "[^,]+") do local id, n = string.match(e, "([^:]+):(%d+)"); if id then inv.add("aaron", id, tonumber(n)) end end
    if state then state.set("police.property", "") end
    if hud then hud.showSubtitle(L("pd.release"), 5) end
    seq = nil
  end
end
