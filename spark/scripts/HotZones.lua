-- HotZones: dangerous areas after the strike, marked by objects tagged "HotZone" and named
-- "HotZone|<kind>|<radius>": dose (a fallout hot spot), fire (a burning building or wreck),
-- looters (their turf). NPCs route around them in character (Looter.navTarget): survivors avoid
-- all three, looters only fire. Aaron takes burns in fire and three times the dose in a hot spot.
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Combat & danger zones
-- Inputs (inspector properties): none
-- API (functions other scripts call): refresh, count, zoneAt, blocking, doseFactor
-- Events / hooks: none
-- Talks to: Hud, Localization, SessionState
-- Config keys read: none
-- Session keys (SessionState): health
-- ──────────────────────────────────────────────────
local zones = {}
local scene = ""
local state, hud, loc
local burnMsgT = 0
local inDose = false
local function L(k) return if loc then loc.t(k) else k end
function start() state = go:GetComponent("SessionState"); loc = go:GetComponent("Localization"); local h = go.transform:Find("Session UI/HUD"); hud = h and h.gameObject:GetComponent("Hud") end
function refresh()
  zones = {}
  local n = go.GetGameObjectWithTagCount("HotZone")
  for i = 0, n - 1 do
    local o = go.GetGameObjectWithTagAt("HotZone", i)
    local k, r = string.match(o.name, "HotZone|(%a+)|([%d%.]+)")
    if k then table.insert(zones, { kind = k, r = tonumber(r) or 5, p = o.transform.position }) end
  end
end
function count() return #zones end
-- the kind of zone a point is in ("" when none)
function zoneAt(x, z)
  for _, zn in ipairs(zones) do if (x - zn.p.x) ^ 2 + (z - zn.p.z) ^ 2 < zn.r * zn.r then return zn.kind end end
  return ""
end
-- the first zone a straight walk from a to b crosses: "x|z|r" ("" when clear); looter turf counts for survivors only
function blocking(ax, az, bx, bz, avoidTurf, avoidDose)
  local dx, dz = bx - ax, bz - az
  local len2 = dx * dx + dz * dz
  for _, zn in ipairs(zones) do
    if zn.kind == "fire" or (zn.kind == "looters" and avoidTurf) or (zn.kind == "dose" and avoidDose) then
      local t = if len2 > 0 then math.clamp(((zn.p.x - ax) * dx + (zn.p.z - az) * dz) / len2, 0, 1) else 0
      local cx, cz = ax + dx * t, az + dz * t
      if (cx - zn.p.x) ^ 2 + (cz - zn.p.z) ^ 2 < (zn.r + 0.8) ^ 2 then return string.format("%.2f|%.2f|%.2f", zn.p.x, zn.p.z, zn.r) end
    end
  end
  return ""
end
function doseFactor(x, z) if zoneAt(x, z) == "dose" then return 3 end; return 1 end
function update()
  local s = SceneManager.GetActiveScene().name
  if s ~= scene then scene = s; refresh() end
  if #zones == 0 or not state then return end
  local p = go.Find("Player")
  if not p then return end
  local q = p.transform.position
  burnMsgT -= Time.deltaTime
  local nowDose = zoneAt(q.x, q.z) == "dose"
  if nowDose and not inDose and hud then hud.showSubtitle(L("hz.dose"), 3) end
  inDose = nowDose
  for _, zn in ipairs(zones) do
    if zn.kind == "fire" and (q.x - zn.p.x) ^ 2 + (q.z - zn.p.z) ^ 2 < (zn.r * 0.7) ^ 2 then
      state.set("health", math.max(0, (tonumber(state.get("health") or 100) or 100) - 6 * Time.deltaTime))
      if hud and burnMsgT <= 0 then hud.showSubtitle(L("hz.burn"), 2); burnMsgT = 2.5 end
    end
  end
end
