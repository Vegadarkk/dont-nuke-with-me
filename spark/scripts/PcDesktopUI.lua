-- PcDesktopUI: Mikko's computer as a realistic desktop, shown over the monitor close-up (owner
-- "pc"). Lock screen (password 210987), desktop with taskbar and clock, and the NorthMail client:
-- folders, inbox list (unread in bold, classified flag), reading pane (From/To/Cc/Date/Subject,
-- body, signature), attachment chips that open documents, a scrollbar. Key mails give clues.
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Clues & puzzles
-- Inputs (inspector properties): none
-- API (functions other scripts call): none
-- Events / hooks: none
-- Talks to: ClueManager, InspectionView, Localization, TimeManager
-- Config keys read: none
-- Session keys (SessionState): none
-- ──────────────────────────────────────────────────
local MAILS = {
  { id = "order", folder = "inbox", from = "NORTHCOM-OPS <ops-k@northcom.mil>", to = "m.lindqvist@nwgas.net", cc = "", date = "14/09 21:47", unread = true, classified = true, att = { "doc_order" }, clue = "mikko_email" },
  { id = "it", folder = "inbox", from = "Service IT <helpdesk@nwgas.net>", to = "all-staff@nwgas.net", cc = "", date = "14/09 16:05", unread = true, att = {} },
  { id = "safety", folder = "inbox", from = "HSE Tacoma <hse@nwgas.net>", to = "all-staff@nwgas.net", cc = "", date = "13/09 09:12", unread = false, att = {} },
  { id = "hr", folder = "inbox", from = "Ressources humaines <rh@nwgas.net>", to = "m.lindqvist@nwgas.net", cc = "", date = "12/09 14:30", unread = false, att = {} },
  { id = "spam", folder = "inbox", from = "Croisières Soleil <promo@cruise-deals.biz>", to = "m.lindqvist@nwgas.net", cc = "", date = "12/09 03:58", unread = true, att = {} },
  { id = "union", folder = "inbox", from = "Section syndicale <union@nwgas.net>", to = "all-staff@nwgas.net", cc = "", date = "11/09 11:20", unread = false, att = {} },
  { id = "family", folder = "sent", from = "Mikko Lindqvist <m.lindqvist@nwgas.net>", to = "ops-k@northcom.mil", cc = "", date = "14/09 22:03", unread = false, att = {} },
  { id = "note", folder = "drafts", from = "Mikko Lindqvist <m.lindqvist@nwgas.net>", to = "(personne)", cc = "", date = "14/09 22:31", unread = false, att = { "doc_map" }, clue = "bunker_location", clue2 = "bunker_prep" },
}
local FOLDERS = { "inbox", "sent", "drafts", "archive" }
local root, lockG, deskG, winG, docG
local T = {}          -- texts by path
local view, clues, loc, tm, settings
local mode = "lock"
local typed, tries = "", 0
local folder = "inbox"
local selected = nil
local scroll = 0
local wasOpen = false
local APPS = { "mail", "scada", "docs", "browser", "sheet", "pdf", "calc", "chat", "intranet", "file_shift", "file_vault", "bin" }
local ICONS = { mail = "envelope", scada = "gauge", docs = "folder", browser = "compass", sheet = "table", pdf = "file-pdf", calc = "calculator", chat = "chats", intranet = "buildings", file_shift = "file-xls", file_vault = "file-pdf", bin = "trash" }
local CONTENT = { file_shift = "sheet_shift", file_vault = "pdf_vault", pdf = "pdf_vault", sheet = "sheet_shift" }
local appWin, startMenu = nil, nil
local app = ""
local lastClick, lastClickT = "", -1

local function L(k) return if loc then loc.t(k) else k end
local function txt(t, path) local o = t:Find(path); return o and o.gameObject:GetComponent("Text") end
local function shape(t, path) local o = t:Find(path); return o and o.gameObject:GetComponent("Shape") end
local function onClick(t, path, fn) local s = shape(t, path); if s then s:OnPointerDown(fn) end end

local function inFolder()
  local out = {}
  for _, m in ipairs(MAILS) do if m.folder == folder then table.insert(out, m) end end
  return out
end

local function setBody()
  local b = T.body
  local brt = b and b.gameObject:GetComponent("RectTransform")
  if brt then brt.anchoredPosition = Vector2(0, scroll) end
  local th = root.transform:Find("Desktop/MailWindow/Reading/Scrollbar/Thumb")
  if th then th.gameObject:GetComponent("RectTransform").anchoredPosition = Vector2(0, -math.clamp(scroll / 500, 0, 1) * 180) end
end

local function renderMail()
  local wt = root.transform:Find("Desktop/MailWindow")
  T.title.text = "NorthMail — " .. L("pcm.folder." .. folder)
  for i, f in ipairs(FOLDERS) do
    local unread = 0
    for _, m in ipairs(MAILS) do if m.folder == f and m.unread then unread += 1 end end
    local t = txt(wt, "Folders/Folder" .. i .. "/Label")
    if t then t.text = L("pcm.folder." .. f) .. (if unread > 0 then "  (" .. unread .. ")" else ""); t.fontStyle = if f == folder then 1 else 0 end
    local s = shape(wt, "Folders/Folder" .. i)
    if s then s.color = if f == folder then Color(0.78, 0.86, 0.97, 1) else Color(1, 1, 1, 0) end
  end
  local list = inFolder()
  for i = 1, 8 do
    local row = wt:Find("MsgList/Msg" .. i)
    local m = list[i]
    if row then
      row.gameObject:SetActive(m ~= nil)
      if m then
        local from = txt(row, "From"); from.text = string.match(m.from, "^([^<]+)") or m.from; from.fontStyle = if m.unread then 1 else 0
        txt(row, "Date").text = m.date
        local subj = txt(row, "Subject"); subj.text = L("pcm.s." .. m.id); subj.fontStyle = if m.unread then 1 else 0
        txt(row, "Flag").text = (if m.classified then L("pcm.classified") .. "   " else "") .. (if #m.att > 0 then L("pcm.att") .. " " .. #m.att else "")
        row.gameObject:GetComponent("Shape").color = if m == selected then Color(0.86, 0.91, 0.99, 1) else Color(1, 1, 1, 0)
      end
    end
  end
  local rd = wt:Find("Reading")
  if selected then
    txt(rd, "Subject").text = L("pcm.s." .. selected.id)
    txt(rd, "Header").text = L("pcm.from") .. " " .. selected.from .. "\n" .. L("pcm.to") .. " " .. selected.to .. (if selected.cc ~= "" then "\n" .. L("pcm.cc") .. " " .. selected.cc else "") .. "\n" .. L("pcm.date") .. " " .. selected.date .. (if selected.classified then "   ·   " .. L("pcm.classified") else "")
    T.body.text = L("pcm.b." .. selected.id)
    for i = 1, 2 do
      local ch = rd:Find("Attach" .. i)
      local a = selected.att[i]
      ch.gameObject:SetActive(a ~= nil)
      if a then txt(ch, "Name").text = L("pcm.d." .. a) end
    end
  else
    txt(rd, "Subject").text = L("pcm.pick"); txt(rd, "Header").text = ""; T.body.text = ""
    for i = 1, 2 do rd:Find("Attach" .. i).gameObject:SetActive(false) end
  end
  setBody()
end

local function refresh()
  lockG:SetActive(mode == "lock")
  deskG:SetActive(mode ~= "lock")
  local h = if tm then tm.getHourFloat() else 3
  local clock = string.format("%02d:%02d", math.floor(h), math.floor((h % 1) * 60))
  if mode == "lock" then
    T.clock.text = clock
    T.date.text = L("pcm.lockDate")
    T.pass.text = if #typed > 0 then string.rep("●", #typed) else L("pcm.passPh")
    T.pass.color = if #typed > 0 then Color(0.1, 0.1, 0.12, 1) else Color(0.55, 0.57, 0.62, 1)
    T.hint.text = if tries > 0 then L("pcm.wrong") else L("pcm.hint")
  else
    T.tray.text = clock .. "\n" .. L("pcm.trayDate")
    winG:SetActive(mode == "mail")
    if mode == "mail" then renderMail() end
  end
end

local function select(m)
  selected = m
  scroll = 0
  if m.unread then m.unread = false end
  if m.clue and clues then clues.add(m.clue) end
  if m.clue2 and clues then clues.add(m.clue2) end
  refresh()
end

local function openDoc(id)
  docG:SetActive(true)
  txt(docG.transform, "DocTitle").text = L("pcm.d." .. id) .. "  —  " .. L("pcm.viewer")
  txt(docG.transform, "Page/DocBody").text = L("pcm.doc." .. id)
  if id == "doc_map" and clues then clues.add("pipeline_map") end
end

local function tryLogin()
  if typed == "210987" then mode = "desk"; typed = "" else tries += 1; typed = "" end
  refresh()
end

function start()
  local s = go.Find("GameSession_Live")
  if not s then return end
  clues = s:GetComponent("ClueManager"); loc = s:GetComponent("Localization"); tm = s:GetComponent("TimeManager")
  view = go:GetComponent("InspectionView")
  local r = go.transform.parent:Find("PcDesktop")
  if not r then return end
  root = r.gameObject
  local t = r
  lockG = t:Find("LockScreen").gameObject
  deskG = t:Find("Desktop").gameObject
  winG = t:Find("Desktop/MailWindow").gameObject
  docG = t:Find("DocViewer").gameObject
  T.clock = txt(t, "LockScreen/Clock"); T.date = txt(t, "LockScreen/Date"); T.pass = txt(t, "LockScreen/PassField/PassText"); T.hint = txt(t, "LockScreen/LockHint")
  T.tray = txt(t, "Desktop/Taskbar/TrayClock"); T.title = txt(t, "Desktop/MailWindow/TitleBar/Title"); T.body = txt(t, "Desktop/MailWindow/Reading/BodyViewport/Body")
  appWin = t:Find("Desktop/AppWindow").gameObject
  startMenu = t:Find("Desktop/StartMenu").gameObject
  local function openApp(a)
    startMenu:SetActive(false)
    if a == "mail" then mode = "mail"; app = ""; appWin:SetActive(false); refresh(); return end
    app = a
    local w = appWin.transform
    txt(w, "TitleBar/Title").text = L("pca." .. a)
    w:Find("TitleBar/AppIcon").gameObject:GetComponent("Icon").icon = ICONS[a] or "file"
    txt(w, "Body").text = L("pcapp." .. (CONTENT[a] or a))
    appWin:SetActive(true)
    if a == "scada" and clues then clues.add("scada") end
    if (a == "file_vault" or a == "pdf") and clues then clues.add("vault_inspection") end
  end
  for _, a in ipairs(APPS) do
    local tr = t:Find("Desktop/App_" .. a)
    if tr then
      txt(tr, "Label").text = L("pca." .. a)
      local sh = tr.gameObject:GetComponent("Shape")
      local aa = a
      -- double-click opens, single click selects
      sh:OnPointerDown(function()
        if lastClick == aa and Time.unscaledTime - lastClickT < 0.45 then openApp(aa); lastClick = "" else lastClick = aa; lastClickT = Time.unscaledTime end
      end)
      sh:OnPointerEnter(function() sh.color = Color(1, 1, 1, 0.18) end)
      sh:OnPointerExit(function() sh.color = Color(1, 1, 1, 0) end)
    end
  end
  for _, a in ipairs({ "mail", "browser", "sheet", "chat" }) do
    local pin = t:Find("Desktop/Taskbar/Pin_" .. a)
    if pin then
      local sh = pin.gameObject:GetComponent("Shape")
      local aa = a
      sh:OnPointerDown(function() openApp(aa) end)
      sh:OnPointerEnter(function() sh.color = Color(1, 1, 1, 0.15) end)
      sh:OnPointerExit(function() sh.color = Color(1, 1, 1, 0) end)
    end
  end
  for _, a in ipairs({ "mail", "scada", "docs", "browser", "sheet", "pdf", "calc", "chat", "intranet" }) do
    local it = t:Find("Desktop/StartMenu/Menu_" .. a)
    if it then
      txt(it, "Label").text = L("pca." .. a)
      local sh = it.gameObject:GetComponent("Shape")
      local aa = a
      sh:OnPointerDown(function() openApp(aa) end)
      sh:OnPointerEnter(function() sh.color = Color(1, 1, 1, 0.1) end)
      sh:OnPointerExit(function() sh.color = Color(1, 1, 1, 0) end)
    end
  end
  onClick(t, "Desktop/Taskbar/Start", function() startMenu:SetActive(not startMenu.activeSelf) end)
  onClick(t, "Desktop/StartMenu/Power", function() startMenu:SetActive(false); if view then view.close() end end)
  onClick(t, "Desktop/AppWindow/TitleBar/CloseBtn", function() appWin:SetActive(false); app = "" end)
  startMenu:SetActive(false)
  appWin:SetActive(false)
  onClick(t, "LockScreen/PassField/PassGo", tryLogin)
  onClick(t, "Desktop/MailWindow/TitleBar/CloseBtn", function() mode = "desk"; refresh() end)
  for i, f in ipairs(FOLDERS) do onClick(t, "Desktop/MailWindow/Folders/Folder" .. i, function() folder = f; selected = nil; refresh() end) end
  for i = 1, 8 do onClick(t, "Desktop/MailWindow/MsgList/Msg" .. i, function() local m = inFolder()[i]; if m then select(m) end end) end
  for i = 1, 2 do onClick(t, "Desktop/MailWindow/Reading/Attach" .. i, function() if selected and selected.att[i] then openDoc(selected.att[i]) end end) end
  onClick(t, "DocViewer/DocClose", function() docG:SetActive(false) end)
  docG:SetActive(false)
  root:SetActive(false)
end

function update()
  if not root or not view then return end
  local open = view.getOwner() == "pc" and view.isOpen()
  if open ~= wasOpen then wasOpen = open; root:SetActive(open); if open then refresh() end end
  if not open then return end
  if mode == "lock" then
    local changed = false
    for d = 0, 9 do if (Input.GetKeyDown(tostring(d)) or Input.GetKeyDown("Keypad" .. d)) and #typed < 16 then typed = typed .. d; changed = true end end
    if Input.GetKeyDown("Backspace") and #typed > 0 then typed = string.sub(typed, 1, #typed - 1); changed = true end
    if Input.GetKeyDown("Return") or Input.GetKeyDown("KeypadEnter") then tryLogin() elseif changed then refresh() end
  elseif mode == "mail" and selected then
    local d = 0
    if Input.GetKey("DownArrow") then d = 8 elseif Input.GetKey("UpArrow") then d = -8 end
    local w = Input.mouseScrollDelta.y
    if w ~= 0 then d = -w * 40 end
    if d ~= 0 then scroll = math.clamp(scroll + d, 0, 500); setBody() end
  end
end
