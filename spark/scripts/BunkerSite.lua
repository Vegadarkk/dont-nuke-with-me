-- BunkerSite: the outside of Valve Vault 9. The two vehicle blast door leaves swing open when Aaron
-- comes near the apron knowing where the vault is, and close again when he walks away.
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Mikko's bunker (Valve Vault 9)
-- Inputs (inspector properties): leafL (GameObject), leafR (GameObject), apron (GameObject)
-- API (functions other scripts call): getAngle
-- Events / hooks: none
-- Talks to: ClueManager
-- Config keys read: none
-- Session keys (SessionState): none
-- ──────────────────────────────────────────────────
properties = {
  leafL = { type = GameObject },
  leafR = { type = GameObject },
  apron = { type = GameObject },
}
local ang = 0
local clues
function start()
  local s = go.Find("GameSession_Live")
  clues = s and s:GetComponent("ClueManager")
end
function getAngle() return ang end
function update()
  local p = go.Find("Player")
  if not p or not self.apron or not self.leafL or not self.leafR then return end
  local d = (p.transform.position - self.apron.transform.position).magnitude
  local want = if d < 7 and clues and clues.has("bunker_location") then 100 else 0
  ang = ang + math.clamp(want - ang, -70 * Time.deltaTime, 70 * Time.deltaTime)
  local a = math.rad(ang)
  self.leafL.transform.localPosition = Vector3(-3.5 + math.cos(a) * 1.25, 2.1, 0.08 + math.sin(a) * 1.25)
  self.leafL.transform.localEulerAngles = Vector3(0, -ang, 0)
  self.leafR.transform.localPosition = Vector3(1.5 - math.cos(a) * 1.25, 2.1, 0.08 + math.sin(a) * 1.25)
  self.leafR.transform.localEulerAngles = Vector3(0, ang, 0)
end
