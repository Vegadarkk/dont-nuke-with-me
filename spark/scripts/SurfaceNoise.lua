-- SurfaceNoise: put on the collider of a noisy floor (gravel, broken glass, metal grating).
-- Aaron's footsteps on it are louder by 'multiplier' (see PlayerController).
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Stealth
-- Inputs (inspector properties): multiplier (float)
-- API (functions other scripts call): none
-- Events / hooks: none
-- Talks to: none
-- Config keys read: none
-- Session keys (SessionState): none
-- ──────────────────────────────────────────────────
properties = {
  multiplier = { type = float, default = 1.6 },
}
