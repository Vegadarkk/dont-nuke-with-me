-- BankManager: the bank's revolving credit ($5,000, repaid automatically 24 game-hours later)
-- and the pawn shop's offer on Aaron's pickup (cash now, but no more car trunk).
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Inventory & economy
-- Inputs (inspector properties): none
-- API (functions other scripts call): canTakeCredit, takeCredit, creditDueInHours, isCarPawned, pawnCar,
--   reset
-- Events / hooks: none
-- Talks to: GameConfig, Inventory, MoneyManager, TimeManager
-- Config keys read: carPawnValue, creditAmount, creditHours
-- Session keys (SessionState): none
-- ──────────────────────────────────────────────────
local cfg, money, tm, inv
local creditTaken = false
local dueAt = -1
local repaid = false
local carPawned = false

function awake()
  cfg = go:GetComponent("GameConfig"); money = go:GetComponent("MoneyManager")
  tm = go:GetComponent("TimeManager"); inv = go:GetComponent("Inventory")
end

function canTakeCredit() return not creditTaken end
function takeCredit()
  if creditTaken then return false end
  creditTaken = true
  money.add(cfg.num("creditAmount"))
  dueAt = tm.getElapsedMinutes() + cfg.num("creditHours") * 60
  Debug.Log("Bank: revolving credit taken")
  return true
end
function creditDueInHours()
  if not creditTaken or repaid then return -1 end
  return math.max(0, (dueAt - tm.getElapsedMinutes()) / 60)
end

function update()
  if creditTaken and not repaid and tm and tm.getElapsedMinutes() >= dueAt then
    repaid = true
    -- the bank takes what it is owed; the balance may go negative (overdraft)
    money.add(-cfg.num("creditAmount"))
    Debug.Log("Bank: credit repaid automatically")
  end
end

function isCarPawned() return carPawned end
function pawnCar()
  if carPawned then return false end
  carPawned = true
  money.add(cfg.num("carPawnValue"))
  -- what was in the trunk comes back to the apartment storage
  for entry in string.gmatch(inv.list("trunk"), "[^,]+") do
    local id, n = string.match(entry, "([^:]+):(%d+)")
    if id then inv.move("trunk", "home", id, tonumber(n)) end
  end
  inv.setCarAvailable(false)
  return true
end
function reset() creditTaken = false; repaid = false; dueAt = -1; carPawned = false end
