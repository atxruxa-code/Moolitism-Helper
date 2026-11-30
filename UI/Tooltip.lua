-- Moo UI: tooltips
-- Dark flat tooltips with class-colored borders and names, a slim health bar, who the unit is
-- targeting, guild ranks, item and spell IDs, and an anchor you can move (or follow the cursor).

local _, ns = ...
local M = ns.UI
local Plain = function(v) if v == nil or M.IsSecret(v) then return nil end return v end
local function Call(fn, ...)
  if not fn then return nil end
  local ok, a, b, c, d = pcall(fn, ...)
  if ok then return a, b, c, d end
end

local TT = M:NewModule("tooltip", {
  label = "Tooltips",
  desc = "Flat class-colored tooltips with target, guild rank, item and spell IDs, and a movable anchor.",
  conflicts = { "TipTac", "TinyTooltip", "ElvUI" },
  defaults = { cursor = false, ids = true, target = true, hideInCombat = false },
})

local TIPS = { "GameTooltip", "ItemRefTooltip", "ShoppingTooltip1", "ShoppingTooltip2", "EmbeddedItemTooltip",
  "ItemRefShoppingTooltip1", "ItemRefShoppingTooltip2", "WorldMapTooltip", "FriendsTooltip" }

local function Style(tt, r, g, b)
  if not tt or (tt.IsForbidden and tt:IsForbidden()) then return end
  local c = M:Colors()
  local ns9 = M.Child(tt, "NineSlice")
  if ns9 then
    if ns9.SetCenterColor then ns9:SetCenterColor(c.bg[1], c.bg[2], c.bg[3], 0.94) end
    if ns9.SetBorderColor then ns9:SetBorderColor(r or 0.25, g or 0.25, b or 0.25, 1) end
  elseif tt.SetBackdropColor then
    tt:SetBackdropColor(c.bg[1], c.bg[2], c.bg[3], 0.94)
    if tt.SetBackdropBorderColor then tt:SetBackdropBorderColor(r or 0.25, g or 0.25, b or 0.25, 1) end
  end
end

local function AddLine(tt, left, right)
  if right then tt:AddDoubleLine(left, right, 0.6, 0.6, 0.6, 1, 1, 1) else tt:AddLine(left, 0.6, 0.6, 0.6) end
end

local function OnUnit(tt)
  if tt ~= GameTooltip or tt:IsForbidden() then return end
  local opt = M:Opt("tooltip")
  local _, unit = tt:GetUnit()
  if not unit or M.IsSecret(unit) then return end
  if opt.hideInCombat and InCombatLockdown() then tt:Hide() return end
  local r, g, b
  if Plain(Call(UnitIsPlayer, unit)) then
    local _, class = Call(UnitClass, unit)
    class = Plain(class)
    if class then r, g, b = M:ClassColor(class) end
    local line = _G.GameTooltipTextLeft1
    if r and line then line:SetTextColor(r, g, b) end
    -- guild rank
    local guild, rank = Call(GetGuildInfo, unit)
    if Plain(guild) and Plain(rank) then
      local gl = _G.GameTooltipTextLeft2
      if gl and gl:GetText() and not M.IsSecret(gl:GetText()) and gl:GetText():find(guild, 1, true) then
        gl:SetText(("|cff40ff40<%s>|r |cff999999%s|r"):format(guild, rank))
      end
    end
  else
    local reaction = Plain(Call(UnitReaction, unit, "player"))
    if reaction then
      if reaction <= 3 then r, g, b = 0.85, 0.25, 0.2 elseif reaction == 4 then r, g, b = 0.9, 0.8, 0.3 else r, g, b = 0.3, 0.75, 0.3 end
    end
  end
  Style(tt, r, g, b)
  local bar = GameTooltipStatusBar
  if bar then
    bar:SetStatusBarTexture(M.BAR)
    if r then bar:SetStatusBarColor(r, g, b) end
  end
  -- who it's targeting
  if opt.target and Plain(Call(UnitExists, unit .. "target")) then
    local name = Call(UnitName, unit .. "target")
    if name ~= nil and not M.IsSecret(name) then
      local tr, tg, tb = 1, 1, 1
      if Plain(Call(UnitIsUnit, unit .. "target", "player")) then name = ">> YOU <<" tr, tg, tb = 1, 0.3, 0.3
      elseif Plain(Call(UnitIsPlayer, unit .. "target")) then
        local _, class = Call(UnitClass, unit .. "target")
        if Plain(class) then tr, tg, tb = M:ClassColor(class) end
      end
      tt:AddDoubleLine("Target:", name, 0.6, 0.6, 0.6, tr, tg, tb)
    end
  end
end

local function OnItem(tt, data)
  if tt.IsForbidden and tt:IsForbidden() then return end
  local id = data and Plain(data.id)
  if not id then return end
  if M:Opt("tooltip").ids then AddLine(tt, "Item ID", tostring(id)) end
  local quality = C_Item and C_Item.GetItemQualityByID and Call(C_Item.GetItemQualityByID, id)
  local c = quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
  Style(tt, c and c.r, c and c.g, c and c.b)
end

local function OnSpell(tt, data)
  if tt.IsForbidden and tt:IsForbidden() then return end
  local id = data and Plain(data.id)
  if id and M:Opt("tooltip").ids then AddLine(tt, "Spell ID", tostring(id)) end
  Style(tt)
end

function TT:Enable()
  local opt = M:Opt("tooltip")
  for _, name in ipairs(TIPS) do
    local tt = _G[name]
    if tt and tt.HookScript then
      tt:HookScript("OnShow", function(self) Style(self) end)
      Style(tt)
    end
  end
  if SharedTooltip_SetBackdropStyle then
    hooksecurefunc("SharedTooltip_SetBackdropStyle", function(tt) Style(tt) end)
  end
  if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
    local T = Enum.TooltipDataType
    if T.Unit then TooltipDataProcessor.AddTooltipPostCall(T.Unit, M:Safe("tooltip unit", OnUnit)) end
    if T.Item then TooltipDataProcessor.AddTooltipPostCall(T.Item, M:Safe("tooltip item", OnItem)) end
    if T.Spell then TooltipDataProcessor.AddTooltipPostCall(T.Spell, M:Safe("tooltip spell", OnSpell)) end
  else
    GameTooltip:HookScript("OnTooltipSetUnit", M:Safe("tooltip unit", OnUnit))
  end
  -- where tooltips appear: a movable anchor bottom right, or at the cursor
  local anchor = CreateFrame("Frame", "MooUITooltipAnchor", UIParent)
  anchor:SetSize(180, 40)
  M:Mover(anchor, "tooltip", "Tooltip", { "BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -24, 220 })
  if GameTooltip_SetDefaultAnchor then
    hooksecurefunc("GameTooltip_SetDefaultAnchor", function(tt, parent)
      if tt:IsForbidden() then return end
      if opt.cursor and parent then
        tt:SetOwner(parent, "ANCHOR_CURSOR")
      else
        tt:ClearAllPoints()
        tt:SetPoint("BOTTOMRIGHT", anchor, "BOTTOMRIGHT", 0, 0)
      end
    end)
  end
  if GameTooltipStatusBar then
    GameTooltipStatusBar:SetStatusBarTexture(M.BAR)
    GameTooltipStatusBar:SetHeight(4)
  end
end
