-- AaronLook: draws Aaron's clothes and worn equipment on his test-mode stand-in, from
-- Equipment.visualSpec(). Parts are children of StandIn/Look, tinted per piece; a part not in the
-- spec is hidden. Real models replace this in the polish pass.
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: Character look & gear
-- Inputs (inspector properties): none
-- API (functions other scripts call): apply
-- Events / hooks: none
-- Talks to: Equipment
-- Config keys read: none
-- Session keys (SessionState): none
-- ──────────────────────────────────────────────────
local eq, parts = nil, {}
local seen = -1
local timer = 0
local HAIR = { short = { 0.42, 0.2, 0.42, 1.66 }, buzz = { 0.4, 0.1, 0.4, 1.7 }, long = { 0.47, 0.4, 0.47, 1.58 } }
local BEARD = { stubble = { 0.26, 0.07, 0.1, 1.38 }, full = { 0.3, 0.17, 0.14, 1.34 } }
local function col(s) local r, g, b = string.match(s, "([%d%.]+),([%d%.]+),([%d%.]+)"); return Color(tonumber(r) or 1, tonumber(g) or 1, tonumber(b) or 1, 1) end
function start()
  local look = go.transform:Find("StandIn/Look")
  if look then for i = 0, look.childCount - 1 do local c = look:GetChild(i); parts[c.name] = c end end
end
function apply()
  if not eq then local s = go.Find("GameSession_Live"); eq = s and s:GetComponent("Equipment"); if not eq then return end end
  local spec = {}
  for entry in string.gmatch(eq.visualSpec(), "[^;]+") do
    local name, variant, c = string.match(entry, "([^=]+)=([^:]+):(.*)")
    if name then spec[name] = { v = variant, c = c } end
  end
  for name, t in pairs(parts) do
    local e = spec[name]
    t.gameObject:SetActive(e ~= nil)
    if e then
      local mr = t.gameObject:GetComponent("MeshRenderer")
      if mr then mr:SetTint(col(e.c)) end
      local dims = if name == "Hair" then HAIR[e.v] elseif name == "Beard" then BEARD[e.v] else nil
      if dims then t.localScale = Vector3(dims[1], dims[2], dims[3]); t.localPosition = Vector3(0, dims[4], t.localPosition.z) end
    end
  end
end
function update()
  timer -= Time.unscaledDeltaTime
  if timer > 0 then return end
  timer = 0.25
  if not eq then local s = go.Find("GameSession_Live"); eq = s and s:GetComponent("Equipment"); if not eq then return end; seen = -1 end
  local v = eq.version()
  if v ~= seen then seen = v; apply() end
end
