-- NewsTV: a screen showing the current headline (NewsManager). Read aloud as a subtitle when
-- Aaron walks up to it (subtitles setting permitting).
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Week tension & news
-- Inputs (inspector properties): screenText (GameObject), hearRadius (float), label (string)
-- API (functions other scripts call): none
-- Events / hooks: none
-- Talks to: Hud, NewsManager
-- Config keys read: none
-- Session keys (SessionState): none
-- ──────────────────────────────────────────────────
properties = {
  screenText = { type = GameObject },
  hearRadius = { type = float, default = 5.0 },
  label = { type = string, default = "TV" },
}

local news, hud, wt, player, tmN
local timer = 0
local lastShown = ""
local near = false

function start()
  local s = go.Find("GameSession_Live")
  news = s and s:GetComponent("NewsManager")
  tmN = s and s:GetComponent("TimeManager")
  local h = s and s.transform:Find("Session UI/HUD")
  hud = h and h.gameObject:GetComponent("Hud")
  wt = self.screenText and self.screenText:GetComponent("WorldText")
end

local thrT = 0   -- runs 5 times a second (performance)
function update()
  thrT -= Time.unscaledDeltaTime
  if thrT > 0 then return end
  thrT = 0.2
  timer = timer - (0.2 * Time.timeScale)
  if timer > 0 or not news then return end
  timer = 1
  if tmN and tmN.getStrikeMinutesLeft() <= 0 then   -- no mains power after the strike: the screen is dark
    if wt and wt.text ~= "" then wt.text = "" end
    near = false
    return
  end
  local headline = news.getHeadline()
  if wt and wt.text ~= headline then wt.text = headline end
  if not go.IsAlive(player) then player = go.Find("Player"); if not player then return end end
  local p, q = player.transform.position, go.transform.position
  local isNear = (p.x - q.x) ^ 2 + (p.z - q.z) ^ 2 < self.hearRadius ^ 2 and math.abs(p.y - q.y) < 3
  if isNear and (not near or headline ~= lastShown) and hud then
    lastShown = headline
    hud.showSubtitle(self.label .. " : " .. headline, 7, false)
  end
  near = isNear
end
