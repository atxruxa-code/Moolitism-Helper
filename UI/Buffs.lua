-- Moo UI: your buffs and debuffs
-- The game's own buff and debuff icons (top right), restyled to match: square, bordered, with
-- the time left in a clean font. They stay the game's frames, so right-click still cancels a buff.

local _, ns = ...
local M = ns.UI

local BF = M:NewModule("buffs", {
  label = "Buff icons",
  desc = "Square bordered buff and debuff icons with clean timers.",
  conflicts = { "ElvUI", "SBF", "Raven" },
  defaults = {},
})

local function Style(button)
  if not button or button.mooStyled or (button.IsForbidden and button:IsForbidden()) then return end
  local icon = M.Child(button, "Icon") or M.Child(button, "icon")
  if not icon then return end
  button.mooStyled = true
  M:CropIcon(icon)
  local bd = CreateFrame("Frame", nil, button)
  bd:SetAllPoints(icon)
  bd:SetFrameLevel(math.max(0, (button:GetFrameLevel() or 1) - 1))
  M:Backdrop(bd, 1, 1)
  button.mooBD = bd
  local duration = M.Child(button, "Duration") or M.Child(button, "duration")
  if duration then M:Font(duration, 11) duration:ClearAllPoints() duration:SetPoint("TOP", icon, "BOTTOM", 0, -2) end
  local count = M.Child(button, "Count") or M.Child(button, "count")
  if count then M:Font(count, 12) count:ClearAllPoints() count:SetPoint("BOTTOMRIGHT", icon, "BOTTOMRIGHT", -1, 1) end
  if M.Child(button, "DebuffBorder") then button.DebuffBorder:SetAlpha(0) end
end

-- a pooled button with no aura in it keeps no frame (these were the empty boxes by the minimap)
local function ShowFrame(b)
  if not b.mooBD then return end
  local icon = M.Child(b, "Icon") or M.Child(b, "icon")
  local tex = icon and icon.GetTexture and icon:GetTexture()
  b.mooBD:SetShown(tex ~= nil and tex ~= "" and tex ~= 0 and (not icon.IsShown or icon:IsShown()) and true or false)
end

local function StyleAll()
  for _, holder in ipairs({ BuffFrame, DebuffFrame }) do
    if holder then
      for _, b in ipairs(M.Child(holder, "auraFrames") or {}) do Style(b) ShowFrame(b) end
      local container = M.Child(holder, "AuraContainer")
      if container and container.GetChildren then
        for _, b in ipairs({ container:GetChildren() }) do Style(b) ShowFrame(b) end
      end
    end
  end
  -- debuff borders by type
  if DebuffFrame then
    for _, b in ipairs(M.Child(DebuffFrame, "auraFrames") or {}) do
      if b.mooBD and M.Child(b, "DebuffBorder") and b.DebuffBorder.GetVertexColor then
        local r, g, bl = b.DebuffBorder:GetVertexColor()
        if type(r) == "number" and not M.IsSecret(r) then M:SetBorderColor(b.mooBD, r, g, bl, 1) end
      end
    end
  end
end

function BF:Enable()
  StyleAll()
  for _, holder in ipairs({ BuffFrame, DebuffFrame }) do
    if holder and type(holder.UpdateAuraButtons) == "function" then hooksecurefunc(holder, "UpdateAuraButtons", M:Safe("buffs", StyleAll)) end
  end
  ns:On("UNIT_AURA", function(unit) if unit == "player" then StyleAll() end end)
end
