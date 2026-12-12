-- NewsManager: short evolving headlines per day (keys news.<day><a|b|c> in Localization).
-- TVs, the phone's News app and the car radio read it.
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Week tension & news
-- Inputs (inspector properties): none
-- API (functions other scripts call): getLatestIndex, getHeadline, getHistory, queueRadio, consumeRadio
-- Events / hooks: none
-- Talks to: Localization, TimeManager
-- Config keys read: none
-- Session keys (SessionState): none
-- ──────────────────────────────────────────────────
local tm, loc
local radioPending = false
local ENTRIES = {
  {1, 6, "news.1a"}, {1, 12, "news.1b"}, {1, 19, "news.1c"},
  {2, 6, "news.2a"}, {2, 12, "news.2b"}, {2, 19, "news.2c"},
  {3, 6, "news.3a"}, {3, 12, "news.3b"}, {3, 20, "news.3c"},
  {4, 6, "news.4a"}, {4, 12, "news.4b"}, {4, 19, "news.4c"},
  {5, 6, "news.5a"}, {5, 12, "news.5b"}, {5, 19, "news.5c"},
  {6, 6, "news.6a"}, {6, 12, "news.6b"}, {6, 19, "news.6c"},
  {7, 3.5, "news.7a"}, {7, 9, "news.7b"}, {7, 15, "news.7c"}, {7, 21, "news.7d"},
}

function awake()
  tm = go:GetComponent("TimeManager")
  loc = go:GetComponent("Localization")
end

local function nowKey()
  if not tm then return 0 end
  return (tm.getDaysElapsed() + 1) * 100 + tm.getHourFloat()
end

function getLatestIndex()
  local k, idx = nowKey(), 0
  for i, e in ipairs(ENTRIES) do if e[1] * 100 + e[2] <= k then idx = i end end
  -- overnight on Sept 14 the previous evening's bulletin is replayed
  return idx
end

local function stamp(e)
  local h = math.floor(e[2])
  local m = math.floor((e[2] - h) * 60)
  return string.format("%02d/09  %02d:%02d", 13 + e[1], h, m)
end

function getHeadline()
  local i = getLatestIndex()
  if i == 0 then return if loc then loc.t("news.0") else "" end
  return if loc then loc.t(ENTRIES[i][3]) else ENTRIES[i][3]
end

function getHistory(maxItems)
  local i = getLatestIndex()
  local out = {}
  local n = 0
  while i >= 1 and n < (maxItems or 8) do
    table.insert(out, stamp(ENTRIES[i]) .. "\n" .. (if loc then loc.t(ENTRIES[i][3]) else ENTRIES[i][3]))
    i = i - 1; n = n + 1
  end
  if n == 0 then return if loc then loc.t("news.0") else "" end
  return table.concat(out, "\n\n")
end

function queueRadio() radioPending = true end
function consumeRadio()
  local r = radioPending
  radioPending = false
  return r
end
