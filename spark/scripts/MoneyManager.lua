-- MoneyManager: Aaron's cash. Shops and events later call spend() / add().
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Inventory & economy
-- Inputs (inspector properties): startingMoney (int)
-- API (functions other scripts call): getBalance, reset, canAfford, getChangeCount, getLastChange, add, spend
-- Events / hooks: none
-- Talks to: none
-- Config keys read: none
-- Session keys (SessionState): none
-- ──────────────────────────────────────────────────
properties = {
  startingMoney = { type = int, default = 5000 },
}

local balance = 0
local changeCount = 0
local lastChange = 0

function awake()
  balance = self.startingMoney
end

function getBalance() return balance end
function reset() balance = self.startingMoney; changeCount = changeCount + 1; lastChange = 0 end
function canAfford(amount) return balance >= amount end
function getChangeCount() return changeCount end
function getLastChange() return lastChange end

function add(amount, reason)
  balance = balance + amount
  lastChange = amount
  changeCount = changeCount + 1
  Debug.Log("Money +" .. tostring(amount) .. " (" .. tostring(reason or "") .. ") -> " .. tostring(balance))
end

function spend(amount, reason)
  if amount > balance then return false end
  balance = balance - amount
  lastChange = -amount
  changeCount = changeCount + 1
  Debug.Log("Money -" .. tostring(amount) .. " (" .. tostring(reason or "") .. ") -> " .. tostring(balance))
  return true
end
