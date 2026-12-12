-- QuestLog: the optional quest journal. Entries stay hidden until discovered (SessionState
-- "quest.<id>" = "found" or "done", set by VaultPower, MikkoRoom and MikkoCall). J opens a card
-- listing the discovered entries with their status and what to do next.
-- System: Quests
-- Inputs (inspector properties): none
-- API (functions other scripts call): count, isOpen
-- Events / hooks: J key
-- Talks to: Hud, Localization, SessionState, GameConfig
-- Config keys read: tune("mikko").heliDay
-- Session keys (SessionState): quest.power, quest.safe, quest.signal, quest.heli, heli.refused, uiOpen
local IDS = { "power", "safe", "signal", "heli" }
local hud, loc, state, T
local shown = false
local function L(k) return if loc then loc.t(k) else k end
function start()
  local s = go.Find("GameSession_Live")
  if not s then return end
  loc = s:GetComponent("Localization"); state = s:GetComponent("SessionState")
  local c = s:GetComponent("GameConfig"); T = c and c.tune("mikko")
  local h = s.transform:Find("Session UI/HUD")
  hud = h and h.gameObject:GetComponent("Hud")
end
function count() local n = 0; for _, id in ipairs(IDS) do if state and state.get("quest." .. id) then n += 1 end end; return n end
function isOpen() return shown end
function update()
  if not hud or not state then return end
  if shown and not hud.isCardOpen() then shown = false end
  if not Input.GetKeyDown("J") then return end
  if shown then hud.hideCard(); shown = false; return end
  if state.get("uiOpen") == true then return end
  local out = {}
  for _, id in ipairs(IDS) do
    local st = state.get("quest." .. id)
    if st then
      local body = if id == "heli" and state.get("heli.refused") == "1" and st ~= "done" then L("quest.heli.refused") elseif id == "heli" then string.gsub(L("quest.heli.found"), "{1}", tostring((T and T.heliDay) or 15)) else L("quest." .. id .. ".found")
      table.insert(out, "• " .. L("quest." .. id) .. " (" .. L(if st == "done" then "quest.st.done" else "quest.st.open") .. ")" .. (if st == "done" then "" else "\n   " .. body))
    end
  end
  hud.showCard(L("quest.title"), if #out > 0 then table.concat(out, "\n") else L("quest.none"))
  shown = true
end
