-- SessionBootstrap: keeps ONE Game Session alive across scene loads.
-- Every scene holds a copy of the Game Session prefab so each map can be played on its own;
-- when a session already survives from an earlier scene, the new copy removes itself.
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Session, saving & scenes
-- Inputs (inspector properties): none
-- API (functions other scripts call): startKit, resetRun
-- Events / hooks: none
-- Talks to: ClueManager, GameConfig, Inventory, MoneyManager, SessionState, TimeManager
-- Config keys read: dianaStartDoses, rxRefills
-- Session keys (SessionState): none
-- ──────────────────────────────────────────────────
local LIVE = "GameSession_Live"

function awake()
  local live = go.Find(LIVE)
  if live then
    go:SetActive(false)
    go:Destroy()
    return
  end
  go.name = LIVE
  go.dontDestroyOnLoad = true
end

-- Hannah's plush backpack for Diana, given once per run: 14 days of asthma doses and the paper
-- prescription (two refills of 14 days at the pharmacy: about six weeks if both are collected)
function startKit()
  local st = go:GetComponent("SessionState"); local inv = go:GetComponent("Inventory"); local cfg = go:GetComponent("GameConfig")
  if not st or not inv or st.get("kit.given") then return end
  st.set("kit.given", true)
  inv.add("home", "inhaler", if cfg then cfg.num("dianaStartDoses") else 14)
  inv.add("home", "prescription", 1)
  st.set("rx.refills", if cfg then cfg.num("rxRefills") else 2)
end
function start() if go.name == LIVE then startKit() end end

-- Fresh run from the main menu: clock, money and clues back to their start values.
function resetRun()
  local tm = go:GetComponent("TimeManager")
  local mm = go:GetComponent("MoneyManager")
  local cm = go:GetComponent("ClueManager")
  if tm then tm.reset() end
  if mm then mm.reset() end
  if cm then cm.reset() end
  for _, n in ipairs({ "SessionState", "KarmaManager", "PhoneManager", "Inventory", "BankManager", "StoreManager", "PersuasionManager", "ShelterManager", "StrikeDirector", "BunkerPrep" }) do
    local c = go:GetComponent(n)
    if c then c.reset() end
  end
end
