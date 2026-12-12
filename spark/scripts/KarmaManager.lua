-- KarmaManager: hidden moral score, -100..+100, never shown as a number.
-- Later it changes shelter-attack odds and group morale. Each change plays a small
-- angel or devil badge near the HUD (KarmaFx) and is logged.
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Karma & factions
-- Inputs (inspector properties): none
-- API (functions other scripts call): AddKarma, getValue, getChangeCount, reset
-- Events / hooks: none
-- Talks to: KarmaFx
-- Config keys read: none
-- Session keys (SessionState): none
-- ──────────────────────────────────────────────────
local value = 0
local changes = 0
local fx = nil

function AddKarma(amount, reason, witnessedByGroup)
  if amount == 0 then return value end
  value = math.clamp(value + amount, -100, 100)
  changes = changes + 1
  Debug.Log(string.format("Karma %+d (%s)%s -> %d", amount, reason or "?", if witnessedByGroup then " [witnessed]" else "", value))
  if not fx then
    local t = go.transform:Find("Session UI/HUD/KarmaBadge")
    fx = t and t.gameObject:GetComponent("KarmaFx")
  end
  if fx then fx.play(if amount > 0 then 1 else -1) end
  return value
end

function getValue() return value end
function getChangeCount() return changes end
function reset() value = 0; changes = 0 end
