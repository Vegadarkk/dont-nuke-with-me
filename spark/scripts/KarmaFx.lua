-- KarmaFx: a small HUD badge for about 1.5 s whenever karma changes: a yellow smiley with a
-- glowing halo for good deeds, a red angry face for bad ones. The value itself stays hidden.
-- ── PORT NOTES (generated; regenerate with the spec) ──
-- System: HUD, phone & status
-- Inputs (inspector properties): duration (float)
-- API (functions other scripts call): play
-- Events / hooks: none
-- Talks to: none
-- Config keys read: none
-- Session keys (SessionState): none
-- ──────────────────────────────────────────────────
properties = {
  duration = { type = float, default = 1.5 },
}

local cg, glow, halo, face, faceIcon, glowShape
local age = 99
local sign = 1

function start()
  cg = go:GetComponent("CanvasGroup")
  local function part(n) local t = go.transform:Find(n); return t and t.gameObject end
  glow, halo, face = part("Glow"), part("Halo"), part("Face")
  faceIcon = face and face:GetComponent("Icon")
  glowShape = glow and glow:GetComponent("Shape")
  if glow then glow.transform:SetAsFirstSibling() end
  if cg then cg.alpha = 0 end
end

function play(s)
  sign = s
  age = 0
  local good = s > 0
  if halo then halo:SetActive(good) end
  if faceIcon then
    faceIcon.icon = if good then "smiley" else "smiley-angry"
    faceIcon.color = if good then Color(1, 0.84, 0.3, 1) else Color(0.92, 0.2, 0.16, 1)
  end
  if glowShape then glowShape.color = if good then Color(1, 0.86, 0.4, 0.22) else Color(0.95, 0.2, 0.15, 0.2) end
end

function update()
  if age >= self.duration then return end
  age = age + Time.unscaledDeltaTime
  local d = self.duration
  local a = 1
  if age < 0.12 then a = age / 0.12 elseif age > d - 0.3 then a = math.max(0, (d - age) / 0.3) end
  if cg then cg.alpha = a end
  local p = math.min(1, age / 0.25)
  local s = 0.7 + 0.3 * (1 + 2.7 * (p - 1) ^ 3 + 1.7 * (p - 1) ^ 2)
  go.transform.localScale = Vector3(s, s, 1)
  if sign > 0 then
    if halo then halo.transform.localPosition = Vector3(0, 25 + 1.5 * math.sin(age * 6), 0) end
    if glow then local g = 1 + 0.08 * math.sin(age * 8); glow.transform.localScale = Vector3(g, g, 1) end
    go.transform.localEulerAngles = Vector3(0, 0, 0)
  else
    go.transform.localEulerAngles = Vector3(0, 0, 7 * math.sin(age * 30) * math.max(0, 1 - age * 2))
  end
  if age >= d and cg then cg.alpha = 0 end
end
