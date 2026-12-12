-- ClueManager: clues the player has discovered, plus world flags (a cable plugged in...).
-- On the persistent Game Session, so they survive map changes.
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Clues & puzzles
-- Inputs (inspector properties): none
-- API (functions other scripts call): add, has, count, setFlag, getFlag, reset
-- Events / hooks: none
-- Talks to: none
-- Config keys read: none
-- Session keys (SessionState): none
-- ──────────────────────────────────────────────────
local clues, order, flags = {}, {}, {}

function add(id)
  if id == nil or id == "" or clues[id] then return false end
  clues[id] = true
  table.insert(order, id)
  Debug.Log("Clue discovered: " .. id)
  return true
end

function has(id) return clues[id] == true end
function count() return #order end
function setFlag(id) flags[id] = true end
function getFlag(id) return flags[id] == true end
function reset() clues, order, flags = {}, {}, {} end
