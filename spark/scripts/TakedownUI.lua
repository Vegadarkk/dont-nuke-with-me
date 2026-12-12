-- TakedownUI: grab a guard from behind (F) and decide: knock out, tie up (sheeting + tape),
-- kill and hide the body, use him as a human shield (only with another threat close), or let
-- him go. Liars talk differently from honest men; a liar let go betrays Aaron half the time.
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Stealth
-- Inputs (inspector properties): none
-- API (functions other scripts call): isHolding
-- Events / hooks: none
-- Talks to: Hud, Inventory, KarmaManager, ListPanel, Localization, PersuasionManager, PlayerController,
--   StealthGuard, TimeManager
-- Config keys read: none
-- Session keys (SessionState): none
-- ──────────────────────────────────────────────────
local lp, loc, hud, karma, pers, inv, tm
local guard, gComp, player, pc
local timer = 0
local holding = false
local line = ""
local HONEST = { "grd.h1", "grd.h2", "grd.h3" }
local LIAR = { "grd.l1", "grd.l2", "grd.l3" }

local function L(k) return if loc then loc.t(k) else k end
local function threatNear()
  local o = go.Find("Police Officer") or go.Find("Checkpoint Soldier")
  if not o or not player then return false end
  local a, b = o.transform.position, player.transform.position
  return (a.x - b.x) ^ 2 + (a.z - b.z) ^ 2 < 225
end

function start()
  local s = go.Find("GameSession_Live")
  if s then loc = s:GetComponent("Localization"); karma = s:GetComponent("KarmaManager"); pers = s:GetComponent("PersuasionManager"); inv = s:GetComponent("Inventory"); tm = s:GetComponent("TimeManager") end
  lp = go:GetComponent("ListPanel")
  hud = go.transform.parent.gameObject:GetComponent("Hud")
end

local function refresh()
  lp.setSubtitle(L("grd.sub"))
  lp.setRow(1, L("grd.ko"), "")
  lp.setRow(2, L("grd.tie"), if inv.count("aaron", "plastic_tape") > 0 then "" else L("grd.noTape"))
  lp.setRow(3, L("grd.kill"), "")
  lp.setRow(4, L("grd.shield"), if threatNear() then "" else L("grd.noThreat"))
  lp.setRow(5, L("grd.release"), "")
  lp.hideRowsFrom(6)
  lp.setInfo(L(line))
  lp.setButton(1, L("grd.do")); lp.setButton(2, ""); lp.setButton(3, ""); lp.setButton(4, "")
end

local function finish(msg)
  holding = false
  lp.close()
  if pc then pc.setLocked(false) end
  if hud and msg then hud.showToast(L(msg)) end
end

function isHolding() return holding end

function update()
  if not lp then return end
  if holding then
    if lp.getOwner() ~= "takedown" then gComp.release(false); finish(nil); return end
    local e = lp.consumeEvent()
    while e ~= "" do
      local sel = lp.getSelected()
      if string.sub(e, 1, 4) == "row:" then sel = tonumber(string.sub(e, 5)) end
      if e == "up" then lp.setSelected(math.max(1, sel - 1)) elseif e == "down" then lp.setSelected(math.min(5, sel + 1)) end
      if e == "btn:1" then
        if sel == 1 then gComp.takedown("ko"); karma.AddKarma(-1, "knocked out a guard", false); finish("grd.done.ko"); return
        elseif sel == 2 and inv.remove("aaron", "plastic_tape", 1) then gComp.takedown("tie"); karma.AddKarma(-2, "tied up a guard", false); finish("grd.done.tie"); return
        elseif sel == 3 then gComp.takedown("kill"); karma.AddKarma(-25, "killed a guard", false); pers.addSuspicion(20); finish("grd.done.kill"); return
        elseif sel == 4 and threatNear() then gComp.takedown("ko"); karma.AddKarma(-4, "human shield", false); finish("grd.done.shield"); return
        elseif sel == 5 then
          local betray = not gComp.isHonest() and math.random() < 0.5
          gComp.release(betray)
          if betray then pers.addSuspicion(40) else karma.AddKarma(3, "let a guard go", false) end
          finish(if betray then "grd.done.betray" else "grd.done.release"); return
        end
      end
      if e == "close" then gComp.release(false); finish(nil); return end
      refresh()
      e = lp.consumeEvent()
    end
    return
  end
  timer = timer - Time.deltaTime
  if timer > 0 and not Input.GetKeyDown("f") then return end
  timer = 0.1
  if lp.isOpen() then return end
  if not go.IsAlive(guard) then guard = go.Find("Night Guard"); gComp = guard and guard:GetComponent("StealthGuard") end
  if not go.IsAlive(player) then player = go.Find("Player"); pc = player and player:GetComponent("PlayerController") end
  if not gComp or not player then return end
  local p = player.transform.position
  if gComp.canGrab(p.x, p.z) then
    if hud then hud.showSubtitle(L("grd.prompt"), 0.3) end
    if Input.GetKeyDown("f") then
      holding = true
      gComp.setHeld(true)
      if pc then pc.setLocked(true) end
      local list = if gComp.isHonest() then HONEST else LIAR
      line = list[math.random(1, #list)]
      lp.open("takedown", L("grd.title"))
      refresh()
    end
  end
end
