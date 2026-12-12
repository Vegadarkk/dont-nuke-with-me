-- PathBudget: a global budget of navigation path searches (Navigation.CalculatePath), at most
-- maxPerFrame per frame across all NPCs. Callers that get "false" keep their old path and ask again
-- next frame, so requests queue up instead of piling into one frame.
-- System: Performance
-- Inputs (inspector properties): maxPerFrame
-- API (functions other scripts call): take, usedThisFrame
-- Events / hooks: none
-- Talks to: Looter, CrowdPersuasion (they call take)
-- Config keys read: none
-- Session keys (SessionState): none
properties = {
  maxPerFrame = { type = Int, default = 2 },
}
local used, stamp = 0, -1
function take()
  if Time.time ~= stamp then stamp = Time.time; used = 0 end
  if used >= self.maxPerFrame then return false end
  used += 1
  return true
end
function usedThisFrame() if Time.time ~= stamp then return 0 end; return used end
