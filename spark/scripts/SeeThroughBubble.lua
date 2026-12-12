-- SeeThroughBubble: feeds Aaron's position to every see-through material (shader graph SeeThroughLit) so walls,
-- props and ceilings standing between the camera and Aaron turn into a soft dithered hole around him (radius
-- set on the materials, 3.5 m), above knee height only. Runs 30 times a second; switched off when play ends.
properties = {
  radius = { type = float, default = 3.5 },
}
local SHADER = "StudioGraph/SeeThroughLit_a62ee637"
local mats = {}
local player
local t = 0
local function collect()
  mats = {}
  local seen = {}
  for _, rootName in ipairs({ "Town", "Props", "Valve Vault 9 Interior", "Harbor", "Interior - Supermarket", "Interior - QuickStop 24", "Interior - Summit Fuel Kiosk", "Interior - Pharmacy", "Interior - Hardware Store", "Interior - Gun Shop", "Interior - Pawn Shop", "Interior - Keystone Lock & Key", "Interior - Tacoma Outfitters", "Interior - Hospital", "Interior - Hannah's House", "Interior - House 1", "Interior - House 3", "Interior - House 4", "Interior - House 5", "Interior - House 6", "Interior - House 7", "Interior - House 8", "Interior - Pine View Basement", "Station Building", "Station Yard", "Station Expansion", "Perimeter Fence", "Map", "Sewer Director", "Sewer UI" }) do
    local r0 = go.Find(rootName)
    if r0 then
      local stack = { r0.transform }
      while #stack > 0 do
        local tr = table.remove(stack)
        local mr = tr.gameObject:GetComponent("MeshRenderer")
        if mr then
          local m = mr.material
          if m and m.shaderName == SHADER and not seen[m.name] then seen[m.name] = true; table.insert(mats, m) end
        end
        for i = 0, tr.childCount - 1 do table.insert(stack, tr:GetChild(i)) end
      end
    end
  end
  for _, m in ipairs(mats) do m:SetFloat("_P_BubbleRadius", self.radius); m:SetFloat("_P_BubbleOn", 1) end
end
function start() collect() end
function getMaterialCount() return #mats end
local view   -- the bubble is switched off during close-ups (the camera is then away from Aaron)
function update()
  t -= Time.unscaledDeltaTime
  if t > 0 then return end
  t = 1 / 30
  if not go.IsAlive(player) then player = go.Find("Player"); if not player then return end end
  local p = player.transform.position
  if not view then local s0 = go.Find("GameSession_Live"); local pc0 = s0 and s0.transform:Find("Session UI/HUD/PanelController"); view = pc0 and pc0.gameObject:GetComponent("InspectionView") end
  local v = if view and view.isOpen() then Vector4(0, -9999, 0, 1) else Vector4(p.x, p.y + 1.0, p.z, 1)
  for _, m in ipairs(mats) do m:SetVector("_P_BubblePos", v) end
end
function destroy()
  for _, m in ipairs(mats) do m:SetFloat("_P_BubbleOn", 0); m:SetVector("_P_BubblePos", Vector4(0, -1000, 0, 0)) end
end
