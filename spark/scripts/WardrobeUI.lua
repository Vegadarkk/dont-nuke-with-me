-- WardrobeUI: Aaron's character screen (U). Two tabs on the list panel: Wardrobe (clothes and
-- hair, cosmetic, changed only at home or in a shelter) and Equipment (gear in the bag with its
-- durability: wear / take off, repair with a kit). A clothing store opens it in shop mode.
-- The doll on the left shows both layers; a button hides the equipment visuals.
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Character look & gear
-- Inputs (inspector properties): none
-- API (functions other scripts call): canChange, open, openShop, close, isOpen
-- Events / hooks: none
-- Talks to: Equipment, GameConfig, Hud, Inventory, ListPanel, Localization, MoneyManager, SessionState
-- Config keys read: none
-- Session keys (SessionState): armor
-- ──────────────────────────────────────────────────
local state, eq, cfg, loc, hud, lp, money, inv
local doll, parts, dollNote, dollTitle = nil, {}, nil, nil
local tab = ""
local rows = {}
local refreshT = 0
local OUT_SLOTS = { "head", "top", "bottom", "shoes", "hair", "beard", "hairColor" }
local HAIR = { short = { 76, 28, 150 }, buzz = { 72, 14, 156 }, long = { 86, 64, 132 } }
local BEARD = { stubble = { 50, 16, 92 }, full = { 60, 34, 88 } }
local HOME = Vector3(-37, 0, 11.75)
local function L(k) return if loc then loc.t(k) else k end
local function col(s) local r, g, b = string.match(s, "([%d%.]+),([%d%.]+),([%d%.]+)"); return Color(tonumber(r) or 1, tonumber(g) or 1, tonumber(b) or 1, 1) end

function start()
  state = go:GetComponent("SessionState"); eq = go:GetComponent("Equipment"); cfg = go:GetComponent("GameConfig"); loc = go:GetComponent("Localization")
  money = go:GetComponent("MoneyManager"); inv = go:GetComponent("Inventory")
  local h = go.transform:Find("Session UI/HUD")
  hud = h and h.gameObject:GetComponent("Hud")
  lp = h and h:Find("PanelController").gameObject:GetComponent("ListPanel")
  local d = h and h:Find("Doll")
  doll = d and d.gameObject
  if d then
    for i = 0, d.childCount - 1 do local c = d:GetChild(i); parts[c.name] = c end
    dollNote = d:Find("DollNote").gameObject:GetComponent("Text")
    dollTitle = d:Find("DollTitle").gameObject:GetComponent("Text")
    doll:SetActive(false)
  end
end

function canChange()
  local scene = SceneManager.GetActiveScene().name
  if scene == "Shelter" then return true end
  if scene ~= "Scene" then return false end
  local p = go.Find("Player")
  if not p then return false end
  local q = p.transform.position
  return (q.x - HOME.x) ^ 2 + (q.z - HOME.z) ^ 2 < 900
end

local function updateDoll()
  if not doll then return end
  local spec = {}
  for entry in string.gmatch(eq.visualSpec(), "[^;]+") do
    local name, variant, c = string.match(entry, "([^=]+)=([^:]+):(.*)")
    if name then spec[name] = { v = variant, c = c } end
  end
  for name, t in pairs(parts) do
    if name ~= "Head" and name ~= "DollNote" and name ~= "DollTitle" then
      local e = spec[name]
      t.gameObject:SetActive(e ~= nil)
      if e then
        local sh = t.gameObject:GetComponent("Shape")
        if sh then sh.color = col(e.c) end
        local dims = if name == "Hair" then HAIR[e.v] elseif name == "Beard" then BEARD[e.v] else nil
        if dims then local rt = t.gameObject:GetComponent("RectTransform"); rt.sizeDelta = Vector2(dims[1], dims[2]); rt.anchoredPosition = Vector2(0, dims[3]) end
      end
    end
  end
  if dollTitle then dollTitle.text = L("wd.doll") end
  if dollNote then dollNote.text = if eq.isHidden() then L("wd.equipHidden") else string.format(L("wd.armor"), math.floor(tonumber(state.get("armor") or 0) or 0)) end
end

local function equipList()
  local out = {}
  for entry in string.gmatch(inv.list("aaron"), "[^,]+") do
    local id = string.match(entry, "([^:]+):")
    if id and cfg.equipSlot(id) ~= "" then table.insert(out, id) end
  end
  return out
end

local function refresh()
  rows = {}
  local i = 1
  if tab == "wardrobe" then
    lp.setTitle(L("wd.title"))
    for _, slot in ipairs(OUT_SLOTS) do
      lp.setRow(i, L("wd.slot." .. slot), L("cl." .. eq.outfit(slot)))
      rows[i] = { kind = "slot", id = slot }; i += 1
    end
    lp.setInfo(L(if canChange() then "wd.info.change" else "wd.info.noChange"))
    lp.setButton(1, L("wd.change")); lp.setButton(3, L("wd.tab.equip"))
  elseif tab == "equip" then
    lp.setTitle(L("wd.equipTitle"))
    -- the bulletproof vest is an equipment row like the others now (torso slot; its condition is the armor)
    for _, id in ipairs(equipList()) do
      if i > 10 then break end
      lp.setRow(i, L("item." .. id), string.format(L(if eq.isWorn(id) then "wd.wornDur" else "wd.dur"), math.floor(eq.durability(id))))
      rows[i] = { kind = "equip", id = id }; i += 1
    end
    if inv.count("aaron", "repair_kit") > 0 then
      for _, id in ipairs(equipList()) do
        if i > 10 then break end
        if cfg.repairable(id) and eq.durability(id) < 100 then lp.setRow(i, string.format(L("wd.repairRow"), L("item." .. id)), string.format(L("wd.kits"), inv.count("aaron", "repair_kit"))); rows[i] = { kind = "repair", id = id }; i += 1 end
      end
    end
    if i == 1 then lp.setRow(1, L("wd.noEquip"), ""); rows[1] = { kind = "none" }; i = 2 end
    lp.setInfo(L("wd.info.equip"))
    lp.setButton(1, L("wd.wear")); lp.setButton(3, L("wd.tab.wardrobe"))
  elseif tab == "shop" then
    lp.setTitle(L("wd.shopTitle"))
    for _, slot in ipairs({ "head", "top", "bottom", "shoes" }) do
      for id in string.gmatch(cfg.clothIds(slot), "[^,]+") do
        if i <= 10 and not eq.owns(id) then lp.setRow(i, L("cl." .. id), "$" .. tostring(cfg.clothPrice(id))); rows[i] = { kind = "buy", id = id }; i += 1 end
      end
    end
    if i == 1 then lp.setRow(1, L("wd.allOwned"), ""); rows[1] = { kind = "none" }; i = 2 end
    lp.setInfo(L("wd.info.shop"))
    lp.setButton(1, L("wd.buy")); lp.setButton(3, L("wd.tab.wardrobe"))
  end
  lp.hideRowsFrom(i)
  lp.setSubtitle(string.format(L("wd.sub"), money and math.floor(money.getBalance()) or 0))
  lp.setButton(2, L(if eq.isHidden() then "wd.showEquip" else "wd.hideEquip"))
  lp.setButton(4, L("wd.close"))
  updateDoll()
end

function open(t)
  if not lp then return end
  tab = t or "wardrobe"
  lp.open("wardrobe", L("wd.title"))
  lp.setSelected(1)
  if doll then doll:SetActive(true) end
  refresh()
end
function openShop() open("shop") end
function close() if lp and lp.getOwner() == "wardrobe" then lp.close() end; if doll then doll:SetActive(false) end; tab = "" end
function isOpen() return tab ~= "" end

local function act()
  local r = rows[lp.getSelected()]
  if not r then return end
  if r.kind == "slot" then
    if not canChange() then if hud then hud.showSubtitle(L("wd.info.noChange"), 3) end; return end
    eq.cycleOutfit(r.id)
  elseif r.kind == "equip" then eq.toggle(r.id)
  elseif r.kind == "repair" then if eq.repair(r.id) and hud then hud.showSubtitle(string.format(L("wd.repaired"), L("item." .. r.id)), 2.5) end
  elseif r.kind == "buy" then
    local price = cfg.clothPrice(r.id)
    if money.getBalance() < price then if hud then hud.showSubtitle(L("wd.noMoney"), 2.5) end; return end
    money.add(-price); eq.giveCloth(r.id)
    if hud then hud.showSubtitle(string.format(L("wd.bought"), L("cl." .. r.id)), 2.5) end
  end
  refresh()
end

function update()
  if not lp then return end
  if tab ~= "" then
    if lp.getOwner() ~= "wardrobe" or not lp.isOpen() then if doll then doll:SetActive(false) end; tab = ""; return end
    local e = lp.consumeEvent()
    if string.sub(e, 1, 4) == "row:" then lp.setSelected(tonumber(string.sub(e, 5)) or 1)
    elseif e == "btn:1" then act()
    elseif e == "btn:2" then eq.hideEquip(not eq.isHidden()); refresh()
    elseif e == "btn:3" then tab = if tab == "wardrobe" then "equip" else "wardrobe"; lp.setSelected(1); refresh()
    elseif e == "btn:4" or e == "close" then close(); return end
    if Input.GetKeyDown("u") then close(); return end
    refreshT -= Time.unscaledDeltaTime
    if refreshT <= 0 then refreshT = 1; updateDoll() end
    return
  end
  if Input.GetKeyDown("u") and not lp.isOpen() then
    local scene = SceneManager.GetActiveScene().name
    if scene ~= "MainMenu" then open("wardrobe") end
  end
end
