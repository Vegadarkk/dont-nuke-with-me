-- Barks: NPC speech bubbles and NPC name labels drawn as a screen-space overlay on the HUD, so walls,
-- signs and awnings never hide them. Each sits above its speaker's head on a small dark backing,
-- they are stacked so two never overlap, clamped to the screen edges and fade with distance. Only the
-- 3 nearest bubbles show at once. The world-space name labels of NPCs (StandIn/Label or Label on
-- objects tagged Character or Enemy) are switched off and redrawn here.
-- System: NPC AI & barks
-- Inputs (inspector properties): bubble (legacy, unused), range (bubble distance), maxShown (bubbles at
--   once), speakerCooldown (s between two barks of one speaker), labelRange (name labels distance)
-- API (functions other scripts call): say, sayText, lang, ui, activeCount, totalShown, labelCount
-- Events / hooks: none
-- Talks to: BarkLines (text), Localization (language), HUD (clones its Toast as the label template)
-- Config keys read: none
-- Session keys (SessionState): none
properties = {
  bubble = { type = GameObject },
  range = { type = Float, default = 25 },
  maxShown = { type = Int, default = 3 },
  speakerCooldown = { type = Float, default = 5 },
  labelRange = { type = Float, default = 28 },
}
local bubbles = {}          -- { owner, text, untilT, started }
local labels = {}           -- { host, wt }
local free = {}             -- spare overlay widgets
local used = {}             -- widgets shown this layout
local cooldown = {}
local player, cam, camC
local lines, loc
local hud, hudRT, tpl
local lastAny, shown = 0, 0
local scanT, layT = 0, 0
local function refs()
  if not lines then lines = go:GetComponent("BarkLines") end
  if not loc then loc = go:GetComponent("Localization") end
  if not go.IsAlive(player) then player = go.Find("Player") end
  if not go.IsAlive(cam) then cam = go.Find("Camera"); camC = cam and cam:GetComponent("Camera") end
  if not hud then
    local h = go.transform:Find("Session UI/HUD")
    if h then hud = h; hudRT = h.gameObject:GetComponent("RectTransform"); local t = h:Find("Toast"); tpl = t and t.gameObject end
  end
end
function lang() refs(); local l = loc and loc.getLanguage() or "fr"; return if l == "en" then "en" else "fr" end
function ui(key) refs(); return if lines then lines.ui(key, lang()) else key end
function activeCount() local n = 0; for _, b in ipairs(bubbles) do if b.owner then n += 1 end end; return n end
function totalShown() return shown end
function labelCount() return #labels end

local function widget()
  local w = table.remove(free)
  if w and go.IsAlive(w.go) then return w end
  if not tpl or not hud then return nil end
  local g = go.Instantiate(tpl)
  g.name = "Overlay Label"
  g.transform:SetParent(hud, false)
  g.transform:SetAsFirstSibling()
  local rt = g:GetComponent("RectTransform")
  rt.anchorMin = Vector2(0, 0); rt.anchorMax = Vector2(0, 0); rt.pivot = Vector2(0.5, 0)
  local tt = g.transform:GetChild(0)
  local trt = tt.gameObject:GetComponent("RectTransform")
  trt.sizeDelta = Vector2(-10, -2)
  local tx = tt.gameObject:GetComponent("Text")
  g:SetActive(false)
  return { go = g, rt = rt, tx = tx, sh = g:GetComponent("Shape") }
end

function sayText(obj, text, seconds, urgent)
  refs()
  if not obj or not go.IsAlive(obj) or not obj.activeInHierarchy or text == nil or text == "" then return false end
  local ref = player or cam
  if ref then
    local d = (obj.transform.position - ref.transform.position).magnitude
    if d > (if player then self.range else self.range * 2) then return false end
  end
  local id = obj.entityId
  local now = Time.unscaledTime
  if not urgent and (cooldown[id] or 0) > now then return false end
  if not urgent and now - lastAny < 0.6 then return false end
  for i = #bubbles, 1, -1 do if bubbles[i].owner == obj then table.remove(bubbles, i) end end
  table.insert(bubbles, { owner = obj, text = text, started = now, untilT = now + (seconds or math.clamp(1.6 + #text * 0.06, 2.2, 4.5)) })
  while #bubbles > 8 do table.remove(bubbles, 1) end
  cooldown[id] = now + self.speakerCooldown
  lastAny = now
  shown += 1
  return true
end
function say(obj, faction, state, urgent)
  refs()
  if not lines then return false end
  local t = lines.pick(faction, state, lang())
  if t == "" then return false end
  return sayText(obj, t, nil, urgent)
end

local function addHost(h)
  local own = h.transform:Find("Label")
  local stand = h.transform:Find("StandIn/Label")
  local main = own or stand
  local wt = main and main.gameObject:GetComponent("WorldText")
  if not wt then return false end
  if own then own.gameObject:SetActive(false) end
  if stand then stand.gameObject:SetActive(false) end
  table.insert(labels, { host = h, wt = wt })
  return true
end
-- street walkers and police are not tagged: CrowdPersuasion registers them when it spawns them
function registerLabel(h)
  if not h or not go.IsAlive(h) then return end
  for _, l in ipairs(labels) do if l.host == h then return end end
  addHost(h)
end
-- label discovery walks the tagged objects a few per frame (each tag lookup scans the whole scene)
local SCAN_TAGS = { "Character", "Enemy" }
local scTag, scTi, scIdx, scN = nil, 0, 0, 0
local function scanStart() scTag = ""; scTi = 0; scIdx = 0; scN = 0 end
local function scanStep()
  if not scTag then return end
  local budget = 4
  while budget > 0 do
    if scIdx >= scN then
      scTi += 1
      if scTi > #SCAN_TAGS then
        scTag = nil
        for i = #labels, 1, -1 do if not go.IsAlive(labels[i].host) or not go.IsAlive(labels[i].wt.gameObject) then table.remove(labels, i) end end
        return
      end
      scTag = SCAN_TAGS[scTi]; scIdx = 0; scN = go.GetGameObjectWithTagCount(scTag)
    else
      local h = go.GetGameObjectWithTagAt(scTag, scIdx)
      scIdx += 1; budget -= 1
      if h then
        local known = false
        for _, l in ipairs(labels) do if l.host == h then known = true; break end end
        if not known then addHost(h) end
      end
    end
  end
end

local dbgItems, dbgPlaced, dbgSkip = 0, 0, ""
function debugLayout() return string.format("items=%d placed=%d %s", dbgItems, dbgPlaced, dbgSkip) end
-- line of sight camera -> head, cached per speaker and refreshed 4 times a second
local visCache = {}
local function visible(host, head, pp)
  if (host.transform.position - pp).magnitude < 3.5 then return true end   -- inside Aaron's see-through bubble
  local now = Time.unscaledTime
  local e = visCache[host]
  if e and now < e.t then return e.v end
  local from = cam.transform.position
  local dir = head - from
  local dist = dir.magnitude
  local v = true
  if dist > 0.5 then
    local hit = Physics.Raycast(from, dir.normalized, dist - 0.35)
    if hit and hit.collider and not hit.collider.transform:IsChildOf(host.transform) then v = false end
  end
  visCache[host] = { t = now + 0.25, v = v }
  return v
end
local function strip(s) return (string.gsub(s or "", "<[^>]+>", "")) end

local WHITE = Color(1, 1, 1, 1)
local function SORT(a, b) if a.bubble ~= b.bubble then return a.bubble == true end; return a.d < b.d end
local function labelText(l) local raw = l.wt.text; if raw ~= l.raw then l.raw = raw; l.txt = (string.gsub(raw or "", "<[^>]+>", "")) end; return l.txt end
local function layout()
  -- widgets keep their slot; each property is written only when it changes (UI rebuilds are the expensive part)
  local nUsed = 0
  local function hideRest() for i = nUsed + 1, #used do local u = used[i]; if u.on then u.go:SetActive(false); u.on = false end end end
  if not camC or not hudRT or not tpl then hideRest(); return end
  local k = hudRT.rect.width / math.max(1, camC.pixelWidth)
  local W, H = hudRT.rect.width, hudRT.rect.height
  local pp = (player or cam).transform.position
  local now = Time.unscaledTime
  local items = {}
  -- bubbles: the 3 nearest live ones
  local live = {}
  for i = #bubbles, 1, -1 do
    local b = bubbles[i]
    if now > b.untilT or not go.IsAlive(b.owner) or not b.owner.activeInHierarchy then table.remove(bubbles, i)
    else b.d = (b.owner.transform.position - pp).magnitude; table.insert(live, b) end
  end
  table.sort(live, function(a, b) return a.d < b.d end)
  for i = 1, math.min(#live, self.maxShown) do
    local b = live[i]
    local a = math.clamp(1 - (b.d - 18) / math.max(1, self.range - 18), 0.45, 1)
    table.insert(items, { pos = b.owner.transform.position + Vector3(0, 2.55, 0), text = b.text, fs = 15, d = b.d, a = a, bubble = true, host = b.owner })
  end
  -- name labels within range, nearest first
  for _, l in ipairs(labels) do
    local h = l.host
    if h.activeInHierarchy then
      local d = (h.transform.position - pp).magnitude
      if d < self.labelRange then
        local a = math.clamp(1 - (d - 10) / math.max(1, self.labelRange - 10), 0.2, 1)
        local c = l.wt.color
        table.insert(items, { pos = h.transform.position + Vector3(0, 2.05, 0), text = labelText(l), fs = 12, d = d, a = a, col = c, host = h })
      end
    end
  end
  table.sort(items, SORT)
  local placed = {}
  dbgItems = #items; dbgSkip = ""
  for _, it in ipairs(items) do
    local sp = camC:WorldToScreenPoint(it.pos)
    local onScreen = sp.z > 0 and sp.x >= 0 and sp.x <= camC.pixelWidth and sp.y >= 0 and sp.y <= camC.pixelHeight
    local seen = onScreen and visible(it.host, it.pos, pp)
    local asSub = false
    if not seen then
      -- a hidden or off-screen speaker: small subtitle near the bottom edge, only within 15 m; labels hide
      if it.bubble and it.d < 15 then asSub = true; it.fs = 12; it.a = 0.9 end
    end
    if (seen or asSub) and it.text ~= "" then
      local x, y = sp.x * k, sp.y * k
      if asSub then x, y = W / 2, 96 end
      local w = math.min(420, 18 + #it.text * it.fs * 0.62)
      local hh = it.fs + 8
      x = math.clamp(x, w / 2 + 4, W - w / 2 - 4)
      y = math.clamp(y, 4, H - hh - 4)
      for _ = 1, 10 do
        local moved = false
        for _, p in ipairs(placed) do
          if math.abs(x - p.x) < (w + p.w) / 2 + 3 and y < p.y + p.h + 2 and y + hh > p.y - 2 then y = p.y + p.h + 2; moved = true end
        end
        if not moved then break end
      end
      y = math.min(y, H - hh - 4)
      table.insert(placed, { x = x, y = y, w = w, h = hh })
      dbgPlaced = #placed
      nUsed += 1
      local wd = used[nUsed]
      if not wd then wd = widget(); used[nUsed] = wd end
      if wd then
        if not wd.on then wd.go:SetActive(true); wd.on = true end
        if not wd.x or math.abs(wd.x - x) > 0.5 or math.abs(wd.y - y) > 0.5 then wd.rt.anchoredPosition = Vector2(x, y); wd.x = x; wd.y = y end
        if wd.w ~= w or wd.h ~= hh then wd.rt.sizeDelta = Vector2(w, hh); wd.w = w; wd.h = hh end
        local c = it.col or WHITE
        local cr = if it.bubble then 1 else c.r
        local cg = if it.bubble then 0.97 else c.g
        local cb = if it.bubble then 0.9 else c.b
        local aq = math.floor(it.a * 20 + 0.5) / 20
        if wd.tx then
          if wd.text ~= it.text then wd.tx.text = it.text; wd.text = it.text end
          if wd.fs ~= it.fs then wd.tx.fontSize = it.fs; wd.fs = it.fs end
          if wd.cr ~= cr or wd.cg ~= cg or wd.cb ~= cb or wd.aq ~= aq then wd.tx.color = Color(cr, cg, cb, aq); wd.cr = cr; wd.cg = cg; wd.cb = cb end
        end
        if wd.sh and (wd.aq ~= aq or wd.bub ~= it.bubble) then
          wd.sh.color = if it.bubble then Color(0.05, 0.07, 0.1, 0.82 * aq) else Color(0.04, 0.05, 0.07, 0.55 * aq)
          wd.sh.borderWidth = if it.bubble then 1 else 0
        end
        wd.aq = aq; wd.bub = it.bubble
      end
    end
  end
  hideRest()
end

function update()
  refs()
  local dt = Time.unscaledDeltaTime
  scanT -= dt
  if scanT <= 0 and not scTag then scanT = 3; scanStart() end
  if scTag then scanStep() end
  layT -= dt
  if layT <= 0 then layT = 1 / 20; layout() end
end
