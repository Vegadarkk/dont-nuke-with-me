-- ListPanel: one reusable list screen (title, 10 rows, info line, 4 buttons) driven by other
-- scripts: stores, bank, inventory, conversations, shelter management. The owner fills rows
-- and reads events with consumeEvent(): "row:<i>", "btn:<i>", "inc", "dec", "up", "down", "close".
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Interaction & close-ups
-- Inputs (inspector properties): none
-- API (functions other scripts call): openText, isTextMode, open, close, isOpen, getOwner, setTitle,
--   setSubtitle, setInfo, setRow, hideRowsFrom, setButton, getSelected, setSelected
-- Events / hooks: consumeEvent
-- Talks to: SessionState
-- Config keys read: none
-- Session keys (SessionState): uiClosedAt, uiOpen
-- ──────────────────────────────────────────────────
local panel, titleT, subT, infoT
local rows, btns = {}, {}
local owner = ""
local selected = 1
local events = {}
local state = nil
local pad = nil
local skip = 0
-- text mode: radio alerts, news, messages and notes read as one large text with a coloured header
local textView, tvHeader, tvTitle, tvMeta, tvBody, tvBodyRT, tvViewRT
-- EAS decoder look (kind "eas"): full width, black, dark-red header, white bold caps, a crawl line
local tvBg, crawlGo, crawlT, crawlRT, crawlMaskRT, panelRT
local panelOrig, bgOrig, titleCol, metaCol, bodyCol = nil, nil, nil, nil, nil
local bodyStyle = 0
local okCol, okLabelCol = nil, nil
local crawlX, easOn = 0, false
local function easStyle(on, crawl)
  if not textView then return end
  if not panelRT then
    panelRT = textView.transform.parent.gameObject:GetComponent("RectTransform")
    panelOrig = panelRT.sizeDelta
    bgOrig = if tvBg then tvBg.color else nil
    titleCol, metaCol, bodyCol = tvTitle.color, tvMeta.color, tvBody.color
    bodyStyle = tvBody.fontStyle
  end
  easOn = on
  if on then
    panelRT.sizeDelta = Vector2(math.max(panelOrig.x, 1720), panelOrig.y)
    if tvBg then tvBg.color = Color(0.02, 0.02, 0.02, 0.98) end
    tvHeader.color = Color(0.55, 0.02, 0.02, 1)
    tvTitle.color = Color(1, 1, 1, 1); tvMeta.color = Color(1, 0.86, 0.82, 1); tvBody.color = Color(1, 1, 1, 1)
    tvBody.fontStyle = 17   -- bold + caps, like a decoder screen
    local okS = btns[4] and btns[4].obj:GetComponent("Shape")
    if okS then if not okCol then okCol = okS.color end; okS.color = Color(0.7, 0.05, 0.04, 1) end
    if btns[4] and btns[4].label then if not okLabelCol then okLabelCol = btns[4].label.color end; btns[4].label.color = Color(1, 1, 1, 1) end
    if crawlGo and crawl and crawl ~= "" then crawlGo:SetActive(true); crawlT.text = crawl; crawlX = crawlMaskRT.rect.width
    elseif crawlGo then crawlGo:SetActive(false) end
  else
    panelRT.sizeDelta = panelOrig
    if tvBg and bgOrig then tvBg.color = bgOrig end
    tvTitle.color = titleCol; tvMeta.color = metaCol; tvBody.color = bodyCol
    tvBody.fontStyle = bodyStyle
    local okS = btns[4] and btns[4].obj:GetComponent("Shape")
    if okS and okCol then okS.color = okCol end
    if btns[4] and btns[4].label and okLabelCol then btns[4].label.color = okLabelCol end
    if crawlGo then crawlGo:SetActive(false) end
  end
end
local textMode = false
local scrollY = 0
local HEADER = { eas = Color(0.72, 0.09, 0.09, 1), news = Color(0.12, 0.33, 0.62, 1), sms = Color(0.16, 0.45, 0.3, 1), note = Color(0.55, 0.38, 0.12, 1) }

local function txt(t, p) local o = t:Find(p); return o and o.gameObject:GetComponent("Text") end
local function push(e) table.insert(events, e) end

function start()
  local s = go.Find("GameSession_Live")
  state = s and s:GetComponent("SessionState")
  local p = go.transform.parent:Find("ListPanel")
  if not p then return end
  panel = p.gameObject
  titleT, subT, infoT = txt(p, "Title"), txt(p, "Subtitle"), txt(p, "Info")
  for i = 1, 10 do
    local r = p:Find("Row" .. i)
    if r then
      local idx = i
      rows[i] = { obj = r.gameObject, shape = r.gameObject:GetComponent("Shape"), l = txt(r, "Left"), r = txt(r, "Right") }
      rows[i].shape:OnPointerDown(function() selected = idx; push("row:" .. idx) end)
    end
  end
  for i = 1, 4 do
    local b = p:Find("Btn" .. i)
    if b then
      local idx = i
      btns[i] = { obj = b.gameObject, label = txt(b, "Label") }
      b.gameObject:GetComponent("Shape"):OnPointerDown(function() push(if textMode and idx == 4 then "btn:1" else "btn:" .. idx) end)
    end
  end
  local tv = p:Find("TextView")
  if tv then
    textView = tv.gameObject
    tvHeader = tv:Find("TV Header").gameObject:GetComponent("Shape")
    tvTitle = txt(tv, "TV HeaderTitle"); tvMeta = txt(tv, "TV Meta")
    local vp = tv:Find("TV Viewport")
    tvViewRT = vp.gameObject:GetComponent("RectTransform")
    tvBody = txt(vp, "TV Body"); tvBodyRT = tvBody.gameObject:GetComponent("RectTransform")
    local bg = tv:Find("TV Bg"); tvBg = bg and bg.gameObject:GetComponent("Shape")
    local cm = tv:Find("TV CrawlMask")
    if cm then
      crawlGo = cm.gameObject; crawlMaskRT = cm.gameObject:GetComponent("RectTransform")
      crawlT = txt(cm, "TV Crawl"); crawlRT = crawlT.gameObject:GetComponent("RectTransform")
      crawlGo:SetActive(false)
    end
    textView:SetActive(false)
  end
  panel:SetActive(false)
  pad = Gamepad.get(1)
end
local function setListParts(on)
  if titleT then titleT.gameObject:SetActive(on) end
  if subT then subT.gameObject:SetActive(on) end
  if infoT then infoT.gameObject:SetActive(on) end
end
-- kind: "eas", "news", "sms" or "note". OK (bottom-right) sends "btn:1" to the owner;
-- an owner of "text" is closed by the panel itself.
function openText(o, kind, header, meta, body, crawl)
  open(o, "")
  textMode = true
  easStyle(kind == "eas", crawl)
  setListParts(false)
  if textView then
    textView:SetActive(true)
    tvHeader.color = HEADER[kind] or HEADER.note
    if kind == "eas" then tvHeader.color = Color(0.55, 0.02, 0.02, 1) end
    tvTitle.text = header or ""; tvMeta.text = meta or ""; tvBody.text = body or ""
    scrollY = 0
    tvBodyRT.anchoredPosition = Vector2(0, 0)
    local h = tvBody:GetPreferredValues(body or "", tvViewRT.rect.width, 0).y
    tvBodyRT.sizeDelta = Vector2(0, math.max(tvViewRT.rect.height, h + 10))
  end
  setButton(4, "OK")
end
function isTextMode() return textMode end

function open(o, title)
  owner = o
  if textMode then textMode = false; setListParts(true); if textView then textView:SetActive(false) end end
  if easOn then easStyle(false) end
  events = {}
  selected = 1
  if titleT then titleT.text = title end
  if subT then subT.text = "" end
  if infoT then infoT.text = "" end
  for i = 1, 10 do if rows[i] then rows[i].obj:SetActive(false) end end
  for i = 1, 4 do if btns[i] then btns[i].obj:SetActive(false) end end
  if panel then panel:SetActive(true) end
  if state then state.set("uiOpen", true) end
  skip = 2   -- ignore the key press that opened the panel
end

function close()
  owner = ""
  if textMode then textMode = false; setListParts(true); if textView then textView:SetActive(false) end end
  if panel then panel:SetActive(false) end
  if state then state.set("uiOpen", false); state.set("uiClosedAt", Time.unscaledTime) end
end

function isOpen() return owner ~= "" end
function getOwner() return owner end
function setTitle(t) if titleT then titleT.text = t end end
function setSubtitle(t) if subT then subT.text = t end end
function setInfo(t) if infoT then infoT.text = t end end
function setRow(i, left, right)
  local r = rows[i]
  if not r then return end
  r.obj:SetActive(true)
  r.l.text = left or ""
  r.r.text = right or ""
end
function hideRowsFrom(i) for k = i, 10 do if rows[k] then rows[k].obj:SetActive(false) end end end
function setButton(i, label)
  local b = btns[i]
  if not b then return end
  b.obj:SetActive(label ~= nil and label ~= "")
  b.label.text = label or ""
end
function getSelected() return selected end
function setSelected(i) selected = i end
function consumeEvent()
  if #events == 0 then return "" end
  return table.remove(events, 1)
end

function update()
  if owner == "" then return end
  if skip > 0 then skip = skip - 1; return end
  if not pad then pad = Gamepad.get(1) end
  if Input.GetKeyDown("UpArrow") or (pad and pad:wasPressed("dpadUp")) then push("up") end
  if Input.GetKeyDown("DownArrow") or (pad and pad:wasPressed("dpadDown")) then push("down") end
  if Input.GetKeyDown("RightArrow") or Input.GetKeyDown("d") or (pad and pad:wasPressed("dpadRight")) then push("inc") end
  if Input.GetKeyDown("LeftArrow") or Input.GetKeyDown("q") or Input.GetKeyDown("a") or (pad and pad:wasPressed("dpadLeft")) then push("dec") end
  if Input.GetKeyDown("Return") or Input.GetKeyDown("e") or (pad and pad:wasPressed("south")) then push("btn:1") end
  if Input.GetKeyDown("Escape") or (pad and pad:wasPressed("east")) then push("close") end
  if textMode and not tvBodyRT then textMode = false end
  if easOn and crawlGo and crawlGo.activeSelf then
    -- the EAS crawl runs right to left, like a TV crawl
    crawlX -= 150 * Time.unscaledDeltaTime
    local w = crawlT:GetPreferredValues(crawlT.text).x
    if crawlX < -w then crawlX = crawlMaskRT.rect.width end
    crawlRT.anchoredPosition = Vector2(crawlX, 0)
  end
  if textMode then
    -- long texts scroll with the wheel or the arrows
    local maxY = math.max(0, tvBodyRT.sizeDelta.y - tvViewRT.rect.height)
    local d = -Input.mouseScrollDelta.y * 60
    if Input.GetKey("DownArrow") then d += 600 * Time.unscaledDeltaTime end
    if Input.GetKey("UpArrow") then d -= 600 * Time.unscaledDeltaTime end
    if d ~= 0 then scrollY = math.clamp(scrollY + d, 0, maxY); tvBodyRT.anchoredPosition = Vector2(0, scrollY) end
    if owner == "text" and #events > 0 then
      local e = events[#events]
      if e == "btn:1" or e == "close" then close() end
    end
    return
  end
  for i = 1, 10 do
    local r = rows[i]
    if r and r.obj.activeSelf then
      r.shape.color = if i == selected then Color(0.94, 0.66, 0.19, 0.28) else Color(1, 1, 1, 0.05)
    end
  end
end
