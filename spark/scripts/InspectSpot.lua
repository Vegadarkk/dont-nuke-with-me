-- InspectSpot: on an interaction point; E opens the inspection view at camPose.
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Interaction & close-ups
-- Inputs (inspector properties): camPose (GameObject), ownerName (string)
-- API (functions other scripts call): enter
-- Events / hooks: none
-- Talks to: InspectionView
-- Config keys read: none
-- Session keys (SessionState): none
-- ──────────────────────────────────────────────────
properties = {
  camPose = { type = GameObject },        -- where the close-up camera stands, looking at the subject
  ownerName = { type = string, default = "" },
}
function enter()
  local s = go.Find("GameSession_Live")
  local pcT = s and s.transform:Find("Session UI/HUD/PanelController")
  local view = pcT and pcT.gameObject:GetComponent("InspectionView")
  if not view or not self.camPose then return end
  local p, e = self.camPose.transform.position, self.camPose.transform.eulerAngles
  view.open(self.ownerName, p.x, p.y, p.z, e.x, e.y, e.z)
end
