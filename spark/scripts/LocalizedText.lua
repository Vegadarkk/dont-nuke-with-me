-- LocalizedText: shows Localization's string for 'key' on this object's Text,
-- and follows language changes.
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Localization
-- Inputs (inspector properties): key (string)
-- API (functions other scripts call): refreshNow
-- Events / hooks: none
-- Talks to: Localization
-- Config keys read: none
-- Session keys (SessionState): none
-- ──────────────────────────────────────────────────
properties = {
  key = { type = string, default = "" },
}

local loc, txt
local ver = -1

local function refresh()
  if loc and txt and self.key ~= "" then txt.text = loc.t(self.key) end
  if loc then ver = loc.getVersion() end
end

function start()
  local s = go.Find("GameSession_Live")
  loc = s and s:GetComponent("Localization")
  txt = go:GetComponent("Text") or go:GetComponent("WorldText")
  refresh()
end

function onEnable()
  if loc then refresh() end
end

-- Localization calls this on every LocalizedText when the language changes
function refreshNow()
  if not loc then
    local s = go.Find("GameSession_Live")
    loc = s and s:GetComponent("Localization")
  end
  refresh()
end
