-- MainMenu: the title screen. New game resets the run and loads Map 1.
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Session, saving & scenes
-- Inputs (inspector properties): none
-- API (functions other scripts call): none
-- Events / hooks: none
-- Talks to: PauseMenu, SaveSlot, SceneLoader, SessionBootstrap
-- Config keys read: none
-- Session keys (SessionState): none
-- ──────────────────────────────────────────────────
local session, loader, pause

local function button(path)
  local t = go.transform:Find(path)
  return t and t.gameObject:GetComponent("Button")
end

function start()
  session = go.Find("GameSession_Live")
  if not session then return end
  loader = session:GetComponent("SceneLoader")
  pause = session:GetComponent("PauseMenu")
  local boot = session:GetComponent("SessionBootstrap")
  local b = button("Panel/NewGame")
  if b then b:OnClick(function()
    if loader.isBusy() then return end
    boot.resetRun()
    -- a run that ended outside (death on an outing or in a siege) must not leak its shelter into this one
    if Save.Exists("outing_shelter") then Save.Delete("outing_shelter") end
    boot.startKit()
    loader.load("Map1_Station")
  end) end
  -- Continue: the single save-and-quit slot, deleted as it loads
  local slot = session:GetComponent("SaveSlot")
  local cb = button("Panel/Continue")
  if cb then
    cb.gameObject:SetActive(slot ~= nil and slot.exists())
    cb:OnClick(function()
      if loader.isBusy() then return end
      boot.resetRun()
      local scene = slot.loadAndDelete()
      if scene ~= "" then loader.load(scene) end
    end)
  end
  local st = button("Panel/Settings")
  if st then st:OnClick(function() pause.openSettings(true) end) end
  local rb = button("Panel/Reflex")
  if rb then rb:OnClick(function() openReflex() end) end
  local bo = button("Panel/Bonus")
  if bo then bo:OnClick(function() openBonus() end) end
end
-- Reflex Cards: unlocked by playing (Save "reflex_cards"), each with its source; locked ones show "?"
local CARDS = {
  { id = "flash", en = { "Flash", "Never look toward a flash: drop, cover your face, get behind solid cover." }, fr = { "Éclair", "Ne jamais regarder un éclair : à terre, visage couvert, derrière un abri solide." }, src = "Ready.gov / FEMA" },
  { id = "shelter", en = { "Get inside", "Get inside the nearest building, go to the basement or the middle, stay 24 h." }, fr = { "Rentrer", "Entrer dans le bâtiment le plus proche, au sous-sol ou au centre, y rester 24 h." }, src = "Ready.gov / FEMA" },
  { id = "decon", en = { "Decontaminate", "Remove outer clothes, shower or wipe skin and hair, no conditioner." }, fr = { "Se décontaminer", "Retirer les vêtements de dessus, se laver peau et cheveux, sans après-shampoing." }, src = "CDC" },
  { id = "ki", en = { "Potassium iodide", "Take KI only when officials say so; it protects the thyroid only." }, fr = { "Iodure de potassium", "Ne prendre de l'iodure que sur consigne officielle ; il ne protège que la thyroïde." }, src = "CDC" },
  { id = "kfm", en = { "Fallout meter", "A homemade KFM tells you how fast the dose rises and when to stay put." }, fr = { "Dosimètre KFM", "Un KFM fait maison montre la vitesse de la dose et quand rester à l'abri." }, src = "Kearny, Nuclear War Survival Skills (1987)" },
  { id = "kap", en = { "Air pump", "A Kearny air pump keeps a crowded shelter breathable and cool." }, fr = { "Pompe à air", "Une pompe de Kearny garde un abri bondé respirable et frais." }, src = "Kearny, Nuclear War Survival Skills (1987)" },
  { id = "co", en = { "Fire indoors", "Never burn charcoal indoors: carbon monoxide kills without warning. Cook by an open vent or outside." }, fr = { "Feu à l'intérieur", "Ne jamais brûler de charbon à l'intérieur : le monoxyde de carbone tue sans prévenir. Cuisiner près d'une aération ouverte ou dehors." }, src = "CDC" },
}
-- the cards screen is its own layer on the menu canvas (the game HUD is hidden on the menu), built from clones of the
-- Reflex button: a dark backdrop, a 3 x 2 grid of cards and a Retour button; Escape closes it too
local rcRoot = nil
local function tplBtn() local t = go.transform:Find("Panel/Reflex"); return t and t.gameObject end
local function clone(parent, name)
  local t = tplBtn(); if not t then return nil end
  local o = go.Instantiate(t); o.name = name
  o.transform:SetParent(parent, false)
  for i = 0, o.transform.childCount - 1 do local c = o.transform:GetChild(i).gameObject; local lt = c:GetComponent("LocalizedText"); if lt then lt.enabled = false end end
  return o
end
local function label(o, text, size)
  for i = 0, o.transform.childCount - 1 do local tx = o.transform:GetChild(i).gameObject:GetComponent("Text"); if tx then tx.text = text; if size then tx.fontSize = size end; return end end
end
local function rect(o, ax, ay, w, h, x, y)
  local rt = o:GetComponent("RectTransform")
  rt.anchorMin = Vector2(ax, ay); rt.anchorMax = Vector2(ax, ay); rt.pivot = Vector2(0.5, 0.5)
  rt.sizeDelta = Vector2(w, h); rt.anchoredPosition = Vector2(x, y)
end
function closeReflex() if rcRoot then rcRoot:Destroy(); rcRoot = nil end end
function openReflex()
  closeReflex()
  local loc0 = session and session:GetComponent("Localization")
  local en = loc0 ~= nil and loc0.getLanguage() == "en"
  local got = Save.Read("reflex_cards") or {}
  rcRoot = clone(go.transform, "Reflex Cards Screen")
  if not rcRoot then return end
  local rt = rcRoot:GetComponent("RectTransform")
  rt.anchorMin = Vector2(0, 0); rt.anchorMax = Vector2(1, 1); rt.offsetMin = Vector2(0, 0); rt.offsetMax = Vector2(0, 0)
  rcRoot.transform:SetAsLastSibling()
  local sh = rcRoot:GetComponent("Shape"); if sh then sh.color = Color(0.05, 0.05, 0.06, 1); sh.borderWidth = 0 end
  label(rcRoot, "", 1)
  local b = rcRoot:GetComponent("Button"); if b then b.enabled = false end
  local title = clone(rcRoot.transform, "Title"); rect(title, 0.5, 1, 600, 60, 0, -70); label(title, if en then "REFLEX CARDS" else "CARTES RÉFLEXES", 28)
  local tsh = title:GetComponent("Shape"); if tsh then tsh.color = Color(0, 0, 0, 0); tsh.borderWidth = 0 end
  for i, c in ipairs(CARDS) do
    local col, row = (i - 1) % 3, math.floor((i - 1) / 3)
    local card = clone(rcRoot.transform, "Card " .. c.id)
    rect(card, 0.5, 0.5, 330, 170, (col - 1) * 350, 95 - row * 190)
    local csh = card:GetComponent("Shape")
    if got[c.id] then
      local t = if en then c.en else c.fr
      label(card, "<b>" .. t[1] .. "</b>\n" .. t[2] .. "\n<size=11><i>" .. c.src .. "</i></size>", 14)
    else
      label(card, "<color=#5a5a5a><size=40>?</size></color>", 14)
      if csh then csh.color = Color(0.12, 0.12, 0.13, 1) end
    end
  end
  local back = clone(rcRoot.transform, "Retour")
  rect(back, 0.5, 0, 260, 56, 0, 80); label(back, if en then "Back" else "Retour", 20)
  local bb = back:GetComponent("Button"); if bb then bb:OnClick(function() closeReflex() end) end
end
function isReflexOpen() return rcRoot ~= nil end
-- Bonus: real free survival guides as external links (plain text, no logos, no endorsement)
local GUIDES = {
  { en = { "Cresson H. Kearny, Nuclear War Survival Skills (1987 updated edition)", "Oregon Institute of Science and Medicine. Shelters, KFM fallout meter, KAP air pump, water and food." },
    fr = { "Cresson H. Kearny, Nuclear War Survival Skills (édition mise à jour 1987)", "Oregon Institute of Science and Medicine. Abris, dosimètre KFM, pompe KAP, eau et vivres." },
    url = "https://www.oism.org/nwss/", credit = "Copyright © 1986 by Cresson H. Kearny. The copyrighted material may be reproduced without obtaining permission from anyone." },
  { en = { "Ready.gov (FEMA): Nuclear Explosion", "What to do before, during and after a nuclear explosion: get inside, stay inside, stay tuned." },
    fr = { "Ready.gov (FEMA) : Nuclear Explosion", "Que faire avant, pendant et après une explosion nucléaire : rentrer, rester à l'abri, s'informer." },
    url = "https://www.ready.gov/nuclear-explosion" },
  { en = { "CDC: Radiation Emergencies", "Sheltering, decontamination, potassium iodide and health effects of radiation." },
    fr = { "CDC : Radiation Emergencies", "Mise à l'abri, décontamination, iodure de potassium et effets de la radiation sur la santé." },
    url = "https://www.cdc.gov/radiation-emergencies/" },
}
local bnRoot = nil
function closeBonus() if bnRoot then bnRoot:Destroy(); bnRoot = nil end end
function isBonusOpen() return bnRoot ~= nil end
function openBonus()
  closeBonus()
  local loc0 = session and session:GetComponent("Localization")
  local en = loc0 ~= nil and loc0.getLanguage() == "en"
  bnRoot = clone(go.transform, "Bonus Screen")
  if not bnRoot then return end
  local rt = bnRoot:GetComponent("RectTransform")
  rt.anchorMin = Vector2(0, 0); rt.anchorMax = Vector2(1, 1); rt.offsetMin = Vector2(0, 0); rt.offsetMax = Vector2(0, 0)
  bnRoot.transform:SetAsLastSibling()
  local sh = bnRoot:GetComponent("Shape"); if sh then sh.color = Color(0.05, 0.05, 0.06, 1); sh.borderWidth = 0 end
  label(bnRoot, "", 1)
  local b0 = bnRoot:GetComponent("Button"); if b0 then b0.enabled = false end
  local function plain(o) local s = o:GetComponent("Shape"); if s then s.color = Color(0, 0, 0, 0); s.borderWidth = 0 end; local bt = o:GetComponent("Button"); if bt then bt.enabled = false end end
  local title = clone(bnRoot.transform, "Title"); rect(title, 0.5, 1, 700, 60, 0, -60); label(title, if en then "BONUS — FREE SURVIVAL GUIDES" else "BONUS — GUIDES DE SURVIE GRATUITS", 26); plain(title)
  for i, gd in ipairs(GUIDES) do
    local t = if en then gd.en else gd.fr
    local row = clone(bnRoot.transform, "Guide " .. i)
    rect(row, 0.5, 1, 900, 96, 0, -150 - (i - 1) * 112)
    local txt = "<b>" .. t[1] .. "</b>\n" .. t[2] .. "\n<size=11><color=#e8a33a>" .. gd.url .. "</color></size>"
    if gd.credit then txt = txt .. "\n<size=11>" .. gd.credit .. "</size>" end
    label(row, txt, 14)
    local url = gd.url
    local bt = row:GetComponent("Button"); if bt then bt.enabled = false end   -- scripts cannot open web pages: the address is shown to type in
  end
  local note = clone(bnRoot.transform, "Disclaimer"); rect(note, 0.5, 0, 900, 50, 0, 160); plain(note)
  label(note, if en then "Not affiliated with or endorsed by these organizations. Addresses of their official pages." else "Ce jeu n'est ni affilié à ces organismes ni approuvé par eux. Adresses de leurs pages officielles.", 12)
  local back = clone(bnRoot.transform, "Retour Bonus"); rect(back, 0.5, 0, 260, 56, 0, 80); label(back, if en then "Back" else "Retour", 20)
  local bb = back:GetComponent("Button"); if bb then bb:OnClick(function() closeBonus() end) end
end
function reflexCount() local got = Save.Read("reflex_cards") or {}; local n = 0; for _, c in ipairs(CARDS) do if got[c.id] then n += 1 end end; return n end
function update()
  if rcRoot and Input.GetKeyDown("Escape") then closeReflex() end
  if bnRoot and Input.GetKeyDown("Escape") then closeBonus() end
end
